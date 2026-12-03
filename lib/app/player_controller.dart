import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/core/perf/perf_marks.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/stations/favorite_stations.dart';
import 'package:linefm_radio/platform/deep_links.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/services/audio/playback_service.dart';

/// Coarse bucket for the listening duration on the `stop` event (no exact
/// values, data minimisation).
String secondsBucket(int seconds) {
  if (seconds < 10) return '<10';
  if (seconds < 60) return '10-59';
  if (seconds < 300) return '60-299';
  if (seconds < 900) return '300-899';
  if (seconds < 1800) return '900-1799';
  if (seconds < 3600) return '1800-3599';
  return '3600+';
}

/// Playback logic of the app (web app: togglePlayback, selectStation,
/// startStation, shuffleStation) plus everything tied to playback:
///
/// - Telemetry `play`, `stop` {station, seconds_bucket} and `error_stream` in
///   exactly ONE place. It is based on the audio service state, so starts via
///   notification, media keys, Android Auto, alarm and autoplay count too;
///   reconnects do not count twice.
/// - If the system (Android Auto, media keys) starts a different station, the
///   selected station follows.
/// - Title and station go to the notification/lock screen and the home screen
///   widget.
/// - Stream URL from the laut.fm API (`stream_url`), fallback
///   `https://stream.laut.fm/{slug}`.
/// - Startup: remembered volume, `?station=` in the link, autoplay
///   (switchable; on the web only after the first user action, browser
///   autoplay block).
class PlayerController {
  PlayerController(this._ref) {
    final service = _ref.read(playbackServiceProvider);
    _perfMarks = _ref.read(buildFlagsProvider).perfMarks;
    _last = service.state;
    _stateSub = service.stateStream.listen(_onState);
    if (service is LinefmAudioHandler) {
      service
        ..streamUrlResolver = _resolveStreamUrl
        ..recentStation = _ref.read(activeStationProvider);
    }
    // Load favorite stations; the notifier reports them to the audio service
    // when it is built (Android Auto folder), even without the stations
    // screen.
    _ref.read(favoriteStationsProvider);
    _ref
      ..listen<Station>(activeStationProvider, (_, next) {
        final s = _ref.read(playbackServiceProvider);
        if (s is LinefmAudioHandler) s.recentStation = next;
        _pushNowPlaying();
      })
      ..listen<AsyncValue<Track?>>(
        currentTrackProvider,
        (_, _) => _pushNowPlaying(),
      )
      ..onDispose(() {
        unawaited(_stateSub.cancel());
        unawaited(_deepLinkSub?.cancel());
        _autoplayTimer?.cancel();
      });
    _pushNowPlaying();
  }

  final Ref _ref;
  late final StreamSubscription<PlayerUiState> _stateSub;
  StreamSubscription<Uri>? _deepLinkSub;
  Timer? _autoplayTimer;

  late PlayerUiState _last;
  DateTime? _playStartedAt;
  bool _startedUp = false;
  late final bool _perfMarks;
  bool _autoplayPending = false;
  bool _userStarted = false;
  (Station, Track?, bool)? _pushed;
  final Map<String, Uri> _streamUrls = <String, Uri>{};

  PlaybackService get _service => _ref.read(playbackServiceProvider);

  // ------------------------------------------------------------ Control

  /// Selects the station without playing it.
  Future<void> selectStation(Station station) async {
    _ref.read(activeStationProvider.notifier).select(station);
  }

  /// Selects the station and plays it.
  ///
  /// Web without a prior user action (alarm, link, autoplay): the browser
  /// would block the audio. The selection then stays as is, and the shell
  /// shows "Radio starten" ([autoplayBlockedProvider]).
  Future<void> startStation(Station station) async {
    perfMark('play-request:${station.slug}');
    _userStarted = true;
    _autoplayPending = false;
    await selectStation(station);
    if (!_ref.read(userActivationProvider)()) {
      _setAutoplayBlocked(value: true);
      return;
    }
    _setAutoplayBlocked(value: false);
    await _service.playStation(station);
  }

  /// Play/stop for the selected station (live radio: stop instead of pause).
  Future<void> togglePlayback() async {
    final state = _service.state;
    final active = _ref.read(activeStationProvider);
    final playingActive =
        (state.isPlaying || state.isBusy) &&
        (state.station == null || state.station == active);
    if (playingActive) {
      _userStarted = true;
      await _service.stopPlayback();
    } else if (_ref.read(castServiceProvider).state.isPlayingMedia) {
      // Silent locally, the station plays on the cast device: stop ends it there.
      _userStarted = true;
      await _ref.read(castServiceProvider).stopMedia();
    } else {
      await startStation(active);
    }
  }

  Future<void> stop() => _service.stopPlayback();

  /// Plays a random OTHER station (web app behavior).
  Future<void> shuffleStation([Random? random]) async {
    final current = _ref.read(activeStationProvider);
    final others = stationsCatalog.where((s) => s != current).toList();
    // Only one station in the list: nothing to shuffle.
    if (others.isEmpty) return;
    final next = others[(random ?? Random()).nextInt(others.length)];
    await startStation(next);
  }

  /// Volume 0.1 to 1.0; remembered if "remember volume" is on.
  Future<void> setVolume(double volume) async {
    await _service.setVolume(volume);
    if (_ref.read(settingsProvider).rememberVolume) {
      await _ref.read(prefsProvider).writeVolume(volume);
    }
  }

  // ---------------------------------------------------------------- Startup

  /// Whether startup may start playback on its own: only with the autoplay
  /// setting, and never in screenshot builds.
  @visibleForTesting
  static bool autoplayAllowed(
    AppSettings settings, {
    bool screenshotMode = kScreenshotMode,
  }) => !screenshotMode && settings.autoplay;

  /// Once when the shell starts. [launchUri]: launch link (web `Uri.base`),
  /// [web]: autoplay only after the first user action.
  ///
  /// [untilForeground] completes once the app UI is in the foreground.
  /// Android Auto can start the app without its activity (media browser
  /// service); autoplay must then wait until the user opens the app, because
  /// car media apps must not start playback on their own (Android for Cars
  /// app quality, MA-1).
  Future<void> startup({
    Uri? launchUri,
    required bool web,
    Future<void>? untilForeground,
  }) async {
    if (_startedUp) return;
    _startedUp = true;
    final settings = _ref.read(settingsProvider);
    if (settings.rememberVolume) {
      final volume = _ref.read(prefsProvider).readVolume();
      if (volume != null) await _service.setVolume(volume);
    }

    final linked = launchUri == null
        ? null
        : DeepLinks.stationFromUri(launchUri);
    if (linked != null) await selectStation(linked);

    _deepLinkSub = DeepLinks.stream.listen((uri) {
      final station = DeepLinks.stationFromUri(uri);
      if (station != null) unawaited(startStation(station));
    });

    if (!autoplayAllowed(settings)) return;
    if (untilForeground != null) {
      await untilForeground;
      if (_userStarted || !_ref.read(settingsProvider).autoplay) return;
    }
    final state = _service.state;
    if (state.isPlaying || state.isBusy) return;
    if (web) {
      _autoplayPending = true;
      // Without a prior user action the browser blocks audio: big
      // "Radio starten" button; any other action starts playback too.
      if (!_ref.read(userActivationProvider)()) {
        _setAutoplayBlocked(value: true);
      }
      return;
    }
    await _service.playStation(_ref.read(activeStationProvider));
  }

  /// First user action on the web: catch up on autoplay unless the user has
  /// just started or stopped something themselves. Short delay so the tap can
  /// trigger its own action first; the browser's user activation lasts a few
  /// seconds.
  void onUserInteraction() {
    if (!_autoplayPending) return;
    _autoplayPending = false;
    _autoplayTimer = Timer(const Duration(milliseconds: 350), () {
      final state = _service.state;
      if (_userStarted || state.isPlaying || state.isBusy) return;
      _setAutoplayBlocked(value: false);
      unawaited(_service.playStation(_ref.read(activeStationProvider)));
    });
  }

  /// Waiting for a user action for web autoplay (tests/diagnostics).
  bool get autoplayPending => _autoplayPending;

  // ------------------------------------------------------------- internal

  void _setAutoplayBlocked({required bool value}) {
    if (_ref.read(autoplayBlockedProvider) == value) return;
    _ref.read(autoplayBlockedProvider.notifier).set(value: value);
  }

  void _onState(PlayerUiState next) {
    final prev = _last;
    _last = next;
    if (_perfMarks && prev.status != next.status) {
      perfMark(
        'player-${next.status.name}:${next.station?.slug ?? '-'}',
        enabled: true,
      );
    }
    final wasActive = prev.isPlaying || prev.isBusy;
    final isActive = next.isPlaying || next.isBusy;
    if (isActive) _setAutoplayBlocked(value: false);
    final Station? before = prev.station;
    final Station after =
        next.station ?? before ?? _ref.read(activeStationProvider);
    final switched = before != null && before != after;

    if (wasActive && isActive && switched) {
      _stopEvent(before);
      _playEvent(after);
    } else if (!wasActive && isActive) {
      _playEvent(after);
    } else if (wasActive && !isActive) {
      if (next.status == PlayerStatus.error) {
        _playStartedAt = null;
      } else {
        _stopEvent(before ?? after);
      }
    }
    if (next.status == PlayerStatus.error &&
        prev.status != PlayerStatus.error) {
      _event('error_stream', <String, Object>{'station': after.slug});
    }

    // Station started by the system (Android Auto, media keys, alarm): the
    // selection follows playback.
    if (isActive &&
        (switched || !wasActive) &&
        _ref.read(activeStationProvider) != after) {
      _ref.read(activeStationProvider.notifier).select(after);
    }
    if (prev.isPlaying != next.isPlaying) _pushNowPlaying();
  }

  void _playEvent(Station station) {
    _playStartedAt = _ref.read(clockProvider).now();
    _event('play', <String, Object>{'station': station.slug});
  }

  void _stopEvent(Station station) {
    final started = _playStartedAt;
    _playStartedAt = null;
    _event('stop', <String, Object>{
      'station': station.slug,
      if (started != null)
        'seconds_bucket': secondsBucket(
          _ref.read(clockProvider).now().difference(started).inSeconds,
        ),
    });
  }

  void _event(String name, Map<String, Object> props) {
    _ref.read(telemetryProvider).event(name, props).ignore();
  }

  void _pushNowPlaying() {
    final station = _ref.read(activeStationProvider);
    final track = _ref.read(currentTrackProvider).value;
    final playing = _last.isPlaying;
    final key = (station, track, playing);
    if (_pushed == key) return;
    _pushed = key;
    _service.updateNowPlaying(station, track).ignore();
    _ref
        .read(homeWidgetSyncProvider)
        .update(station: station, track: track, playing: playing)
        .ignore();
  }

  /// laut.fm itself or a subdomain of it.
  @visibleForTesting
  static bool isLautFmHost(String host) {
    final h = host.toLowerCase();
    return h == 'laut.fm' || h.endsWith('.laut.fm');
  }

  Future<Uri> _resolveStreamUrl(Station station) async {
    final known = _streamUrls[station.slug];
    if (known != null) {
      perfMark('stream-url:cache:${station.slug}');
      return known;
    }
    perfMark('stream-url-start:${station.slug}');
    final fallback = Uri.parse(station.fallbackStreamUrl);
    try {
      final url = await _ref
          .read(lautApiProvider)
          .streamUrl(station.slug)
          .timeout(const Duration(seconds: 4));
      final uri = url == null ? null : Uri.tryParse(url);
      // Only streams from laut.fm (no foreign stream hosts, not even via a
      // tampered API response).
      if (uri != null && uri.scheme == 'https' && isLautFmHost(uri.host)) {
        _streamUrls[station.slug] = uri;
        perfMark('stream-url:api:${station.slug}');
        return uri;
      }
    } on Object catch (e) {
      logError('stream_url not resolved, falling back', e);
    }
    perfMark('stream-url:fallback:${station.slug}');
    return fallback;
  }
}
