import 'dart:async';
import 'dart:ui' show Locale;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/domain/favorites/favorite_stations_logic.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';
import 'package:linefm_radio/services/audio/browse_tree.dart';
import 'package:linefm_radio/services/audio/playback_service.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';
import 'package:linefm_radio/services/audio/reconnect_policy.dart';
import 'package:rxdart/rxdart.dart' show BehaviorSubject, ValueStream;

part 'audio_handler_browse.dart';
part 'audio_handler_playback.dart';
part 'audio_handler_session.dart';

/// Returns the stream URL of a station (spec 3.3: `stream_url` from the
/// API, fallback `https://stream.laut.fm/{slug}`).
typedef StreamUrlResolver = Future<Uri> Function(Station station);

Future<Uri> _fallbackStreamUrl(Station station) async =>
    Uri.parse(station.fallbackStreamUrl);

/// Audio handler based on audio_service + just_audio (spec 2.2, 3.3).
///
/// Live radio: stop instead of pause, play reconnects. As soon as the stream
/// plays, the status switches to `playing` immediately; [minConnectDuration]
/// is null by default and does not delay the sound artificially.
/// After network loss up to 5 reconnects ([ReconnectPolicy]).
class LinefmAudioHandler extends BaseAudioHandler implements PlaybackService {
  LinefmAudioHandler({
    RadioPlayer? player,
    this.reconnectPolicy = const ReconnectPolicy(),
    this.minConnectDuration = Duration.zero,
    this.connectTimeout = const Duration(seconds: 20),
    this.stallTimeout = const Duration(seconds: 15),
    StreamUrlResolver? streamUrlResolver,
  }) : _player = player ?? JustAudioRadioPlayer(),
       streamUrlResolver = streamUrlResolver ?? _fallbackStreamUrl {
    _signalSub = _player.signals.listen(_onSignal);
    _progressSub = _player.progress.listen((_) => _onProgress());
    stationsCatalogListenable.addListener(stationsChanged);
    _publishPlaybackState();
  }

  final RadioPlayer _player;
  final ReconnectPolicy reconnectPolicy;
  final Duration minConnectDuration;
  final Duration connectTimeout;

  /// Silence while "playing" (stuck buffering or no new data) before the
  /// watchdog reconnects via [reconnectPolicy].
  final Duration stallTimeout;

  /// Can be set by the app layer to use `stream_url` from the
  /// laut.fm API.
  StreamUrlResolver streamUrlResolver;

  late final StreamSubscription<RadioSignal> _signalSub;
  late final StreamSubscription<void> _progressSub;
  final StreamController<PlayerUiState> _controller =
      StreamController<PlayerUiState>.broadcast();
  final List<StreamSubscription<Object?>> _sessionSubs =
      <StreamSubscription<Object?>>[];

  PlayerUiState _state = const PlayerUiState();
  String? _errorMessage;

  /// Station that should be playing (null = stopped).
  Station? _desired;

  /// Last played or app-reported station (Android Auto
  /// "recent", play without selection).
  Station? _recent;

  /// Favorite stations for the car menu.
  List<Station> _favoriteStations = const <Station>[];

  /// Last known title per station (slug).
  final Map<String, Track?> _tracks = <String, Track?>{};

  /// Increases with every new connect request; old requests
  /// recognise by it that they have been discarded.
  int _generation = 0;
  int _reconnectAttempt = 0;
  DateTime? _connectStartedAt;
  Timer? _reconnectTimer;
  Timer? _timeoutTimer;
  Timer? _minDurationTimer;
  Timer? _stallTimer;
  bool _progressSeen = false; // Backend reports data for this connection.

  bool _ducked = false;
  bool _resumeAfterInterruption = false;

  // ------------------------------------------------------- PlaybackService

  @override
  PlayerUiState get state => _state;

  @override
  Stream<PlayerUiState> get stateStream => _controller.stream;

  /// Last played station (for Android Auto "recent").
  Station? get recentStation => _recent;

  /// The app reports the saved last station so that Android Auto and
  /// the play button know a station without a prior selection.
  set recentStation(Station? station) {
    if (station == null) return;
    _setRecent(station);
    if (mediaItem.value == null) {
      mediaItem.add(
        BrowseTree.stationItem(station, track: _tracks[station.slug]),
      );
    }
  }

  /// Favorite stations for the car menu (order of the station list).
  List<Station> get favoriteStations => _favoriteStations;

  /// Last reported favorite slugs (also for stations that are currently not
  /// listed).
  Set<String> _favoriteSlugs = const <String>{};

  /// The station list has changed (reloaded version):
  /// reload the car menu (Android Auto, CarPlay), reassign favorites.
  /// A running playback stays untouched, even if its station
  /// was removed.
  void stationsChanged() {
    final next = FavoriteStationsLogic.stations(_favoriteSlugs);
    if (!_sameStations(next, _favoriteStations)) {
      _favoriteStations = List<Station>.unmodifiable(next);
      _notifyBrowseChanged(BrowseTree.favoriteStationsId);
    }
    _notifyBrowseChanged(BrowseTree.stationsId);
    _notifyBrowseChanged(BrowseTree.rootId);
  }

  /// The app reports the remembered stations (slugs); Android Auto shows them in the
  /// folder "Favorite stations". The menu is reloaded.
  set favoriteStationSlugs(Set<String> slugs) {
    _favoriteSlugs = slugs;
    final next = FavoriteStationsLogic.stations(slugs);
    if (_sameStations(next, _favoriteStations)) return;
    _favoriteStations = List<Station>.unmodifiable(next);
    _notifyBrowseChanged(BrowseTree.favoriteStationsId);
  }

  /// Last error message (technical, not meant for the UI).
  String? get lastError => _errorMessage;

  @override
  Future<void> playStation(Station station) async {
    final gen = ++_generation;
    _cancelTimers();
    _desired = station;
    _setRecent(station);
    _reconnectAttempt = 0;
    _progressSeen = false;
    _resumeAfterInterruption = false;
    _errorMessage = null;
    mediaItem.add(BrowseTree.stationItem(station, track: _knownTrack(station)));
    _connectStartedAt = DateTime.now();
    final wasStreaming = _state.status != PlayerStatus.idle;
    _emit(_state.copyWith(status: PlayerStatus.connecting, station: station));
    // Silence the previous station right away instead of letting
    // it run until the new stream is loaded (URL lookup can take seconds,
    // and a failing load would leave the old stream playing for good).
    if (wasStreaming) {
      try {
        await _player.stop();
      } on Object catch (e) {
        _errorMessage = '$e';
      }
      if (gen != _generation) return;
    }
    await _connect(station, gen);
  }

  @override
  Future<void> stopPlayback() async {
    _generation++;
    _cancelTimers();
    _desired = null;
    _resumeAfterInterruption = false;
    _emit(_state.copyWith(status: PlayerStatus.idle));
    try {
      await _player.stop();
    } on Object catch (e) {
      _errorMessage = '$e';
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    final v = volume.clamp(0.0, 1.0);
    _emit(_state.copyWith(volume: v));
    await _applyVolume();
  }

  @override
  Future<void> updateNowPlaying(Station station, Track? track) async {
    _tracks[station.slug] = track;
    // If nothing is playing, the notification shows the station chosen in the
    // app (_recent), not the last played one
    // (_state.station); otherwise the title of the old station would stay there.
    final current = _desired ?? _recent ?? _state.station;
    if (current == null || current == station) {
      mediaItem.add(BrowseTree.stationItem(station, track: track));
    }
  }

  @override
  Future<void> dispose() async {
    _generation++;
    _cancelTimers();
    for (final s in _sessionSubs) {
      await s.cancel();
    }
    stationsCatalogListenable.removeListener(stationsChanged);
    await _signalSub.cancel();
    await _progressSub.cancel();
    await _controller.close();
    for (final subject in _childrenSubjects.values) {
      await subject.close();
    }
    await _player.dispose();
  }

  // --------------------------------------------------------- audio_service

  @override
  Future<void> play() async {
    final station =
        _desired ?? _recent ?? _state.station ?? stationsCatalog.first;
    await playStation(station);
  }

  /// There is no pause with live radio: notification, headphone and
  /// media buttons stop.
  @override
  Future<void> pause() => stopPlayback();

  @override
  Future<void> stop() => stopPlayback();

  @override
  Future<void> skipToNext() => _skip(1);

  @override
  Future<void> skipToPrevious() => _skip(-1);

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    final station = stationBySlug(mediaId) ?? _recent ?? stationsCatalog.first;
    await playStation(station);
  }

  @override
  Future<void> playFromSearch(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final hits = BrowseTree.searchStations(query);
    final station = query.trim().isEmpty
        ? (_recent ?? stationsCatalog.first)
        : (hits.isEmpty ? (_recent ?? stationsCatalog.first) : hits.first);
    await playStation(station);
  }

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    return BrowseTree.children(
      parentMediaId,
      favorites: _favoriteStations,
      recent: _recent,
      titles: autoMenuTitles(),
      art: _browseArt,
    );
  }

  /// Folder names in the system language (fallback English).
  static AutoMenuTitles autoMenuTitles([Locale? locale]) {
    final l10n = lookupAppLocalizations(
      _supportedLocale(locale ?? effectiveSystemLocale()),
    );
    return AutoMenuTitles.fromLocalizations(l10n);
  }

  static Locale _supportedLocale(Locale locale) =>
      AppLocalizations.supportedLocales.any(
        (l) => l.languageCode == locale.languageCode,
      )
      ? Locale(locale.languageCode)
      : const Locale('en');

  /// Android Auto shows only local images, there the bundled logos.
  static Uri _browseArt(Station station) => _isAndroid
      ? BrowseTree.androidResourceArt(station)
      : BrowseTree.defaultArt(station);

  final Map<String, BehaviorSubject<Map<String, dynamic>>> _childrenSubjects =
      <String, BehaviorSubject<Map<String, dynamic>>>{};

  @override
  ValueStream<Map<String, dynamic>> subscribeToChildren(String parentMediaId) =>
      _childrenSubjects.putIfAbsent(
        parentMediaId,
        BehaviorSubject<Map<String, dynamic>>.new,
      );

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<MediaItem?> getMediaItem(String mediaId) async {
    final station = stationBySlug(mediaId);
    return station == null
        ? null
        : BrowseTree.stationItem(station, track: _tracks[station.slug]);
  }

  @override
  Future<List<MediaItem>> search(
    String query, [
    Map<String, dynamic>? extras,
  ]) async => BrowseTree.search(query, art: _browseArt);

  @override
  Future<void> onTaskRemoved() => stopPlayback();

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    // MPRIS (Linux) reports volume changes as "dbusVolume".
    if (name == 'dbusVolume') {
      final value = extras?['value'];
      if (value is num) await setVolume(value.toDouble());
    }
    return null;
  }

  // ------------------------------------------------------- audio_session

  /// Configures the audio session (music, interruptions, headphones
  /// unplugged). Call once after creation.
  Future<void> initSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    _sessionSubs
      ..add(session.interruptionEventStream.listen(_onInterruption))
      ..add(session.becomingNoisyEventStream.listen(_onBecomingNoisy));
  }

  /// For tests: simulates an interruption event.
  void debugInterrupt({
    required bool begin,
    bool duck = false,
    AudioInterruptionType? type,
  }) => _onInterruption(
    AudioInterruptionEvent(
      begin,
      type ?? (duck ? AudioInterruptionType.duck : AudioInterruptionType.pause),
    ),
  );

  void debugBecomingNoisy() => _onBecomingNoisy(null);

  /// Error text for the media session. Android Auto shows it on the car
  /// display, so it is a short localized sentence, never the technical
  /// exception text ([lastError]).
  static String userErrorMessage([String? languageCode]) =>
      systemLocalizations(languageCode).playerStreamError;

  /// Mapping onto the audio_service state (notification,
  /// lock screen, Android Auto, media session, MPRIS).
  static PlaybackState playbackStateFor(
    PlayerStatus status, {
    String? errorMessage,
    bool? android,
  }) => _playbackStateFor(status, errorMessage: errorMessage, android: android);
}
