import 'dart:async';

import 'package:audio_service/audio_service.dart' show MediaItem, PlaybackState;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:flutter/services.dart'
    show MethodCall, MethodChannel, MissingPluginException, PlatformException;
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/services/audio/browse_tree.dart';
import 'package:linefm_radio/services/audio/playback_service.dart';

/// Bridge to the native CarPlay code (iOS, `ios/Runner/CarPlay*.swift`).
///
/// Contract of the `de.linefm.app/carplay` channel:
///
/// Dart -> native
/// * `setMenu` with `{folders: [AutoMenuFolder.toJson(), ...]}`: the three
///   folders of the car menu (favourite stations, stations, recently played)
///   in a fixed order. The native side turns each folder into a tab with a
///   list.
/// * `nowPlaying` with `{slug, station, title, artist, playing}`: current
///   station and track for the detail text and the playing marker of the
///   list. `slug` is `null` while no station has been chosen yet.
///
/// native -> Dart
/// * `getMenu` -> `{folders: [...]}` (same as `setMenu`; the CarPlay scene
///   asks on connect in case Dart was already running).
/// * `play` with `{slug}` -> `bool` (true if the station is known and the
///   start was triggered).
///
/// Playback control on the CarPlay Now Playing screen runs through
/// `MPRemoteCommandCenter`/`MPNowPlayingInfoCenter`, which audio_service
/// handles; no channel call of its own is needed for it.
abstract interface class CarPlayBridge {
  static const String channelName = 'de.linefm.app/carplay';

  Future<void> init();

  Future<void> updateNowPlaying(Station station, Track? track);
}

class NoopCarPlayBridge implements CarPlayBridge {
  const NoopCarPlayBridge();

  @override
  Future<void> init() async {}

  @override
  Future<void> updateNowPlaying(Station station, Track? track) async {}
}

/// What is currently playing, in the channel's format (`nowPlaying`).
class CarPlayNowPlaying {
  const CarPlayNowPlaying({
    this.slug,
    this.station,
    this.title,
    this.artist,
    this.playing = false,
  });

  final String? slug;
  final String? station;
  final String? title;
  final String? artist;
  final bool playing;

  Map<String, Object?> toJson() => <String, Object?>{
    'slug': slug,
    'station': station,
    'title': title,
    'artist': artist,
    'playing': playing,
  };

  @override
  bool operator ==(Object other) =>
      other is CarPlayNowPlaying &&
      other.slug == slug &&
      other.station == station &&
      other.title == title &&
      other.artist == artist &&
      other.playing == playing;

  @override
  int get hashCode => Object.hash(slug, station, title, artist, playing);
}

/// Data source of the CarPlay bridge. In the app this is the audio handler
/// ([AudioHandlerCarPlayHost]), in tests a fake.
abstract interface class CarPlayHost {
  /// The three car menu folders in their current state.
  List<AutoMenuFolder> menu();

  /// Signals that the favourite stations or the most recently played
  /// station changed.
  Stream<void> get menuChanges;

  /// Current station and track.
  Stream<CarPlayNowPlaying> get nowPlaying;

  /// Starts the given station.
  Future<void> play(Station station);
}

/// [CarPlayHost] based on [LinefmAudioHandler]: the same folders as Android
/// Auto (`BrowseTree.menu`), started via `playFromMediaId`.
class AudioHandlerCarPlayHost implements CarPlayHost {
  AudioHandlerCarPlayHost(this._handler);

  final LinefmAudioHandler _handler;

  @override
  List<AutoMenuFolder> menu() => BrowseTree.menu(
    favorites: _handler.favoriteStations,
    recent: _handler.recentStation,
    titles: LinefmAudioHandler.autoMenuTitles(),
  );

  @override
  Stream<void> get menuChanges {
    late final StreamController<void> controller;
    final subs = <StreamSubscription<Object?>>[];
    controller = StreamController<void>.broadcast(
      onListen: () {
        for (final id in <String>[
          BrowseTree.favoriteStationsId,
          BrowseTree.stationsId,
          BrowseTree.recentId,
        ]) {
          subs.add(
            _handler
                .subscribeToChildren(id)
                .listen((_) => controller.add(null)),
          );
        }
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
        subs.clear();
      },
    );
    return controller.stream;
  }

  @override
  Stream<CarPlayNowPlaying> get nowPlaying {
    late final StreamController<CarPlayNowPlaying> controller;
    final subs = <StreamSubscription<Object?>>[];
    MediaItem? item = _handler.mediaItem.valueOrNull;
    var playing = _handler.playbackState.valueOrNull?.playing ?? false;
    void emit() => controller.add(nowPlayingFrom(item, playing: playing));
    controller = StreamController<CarPlayNowPlaying>.broadcast(
      onListen: () {
        subs
          ..add(
            _handler.mediaItem.listen((MediaItem? next) {
              item = next;
              emit();
            }),
          )
          ..add(
            _handler.playbackState.listen((PlaybackState next) {
              playing = next.playing;
              emit();
            }),
          );
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
        subs.clear();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> play(Station station) => _handler.playStation(station);

  /// Translates the handler's MediaItem (id = slug) into the channel value.
  @visibleForTesting
  static CarPlayNowPlaying nowPlayingFrom(
    MediaItem? item, {
    required bool playing,
  }) {
    final station = item == null ? null : stationBySlug(item.id);
    if (station == null) return CarPlayNowPlaying(playing: playing);
    final hasTrack = item!.title != station.displayName;
    return CarPlayNowPlaying(
      slug: station.slug,
      station: station.displayName,
      title: hasTrack ? item.title : null,
      artist: hasTrack ? item.artist : null,
      playing: playing,
    );
  }
}

/// Implementation over the MethodChannel [CarPlayBridge.channelName].
///
/// If the native side is missing (other platform, tests without a mock),
/// calls are silently dropped: without CarPlay there is nothing to do.
class MethodChannelCarPlayBridge implements CarPlayBridge {
  MethodChannelCarPlayBridge({
    required this._host,
    this._channel = const MethodChannel(CarPlayBridge.channelName),
  });

  final CarPlayHost _host;
  final MethodChannel _channel;
  final List<StreamSubscription<Object?>> _subs =
      <StreamSubscription<Object?>>[];
  CarPlayNowPlaying _lastNowPlaying = const CarPlayNowPlaying();
  bool _initialized = false;

  @override
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    _channel.setMethodCallHandler(_handle);
    _subs
      ..add(_host.menuChanges.listen((_) => unawaited(pushMenu())))
      ..add(_host.nowPlaying.listen((n) => unawaited(_sendNowPlaying(n))));
    await pushMenu();
  }

  /// Sends the current menu to the native side.
  Future<void> pushMenu() => _invoke('setMenu', menuPayload(_host.menu()));

  @override
  Future<void> updateNowPlaying(Station station, Track? track) {
    final hasTrack =
        track != null && (track.title.isNotEmpty || track.artist.isNotEmpty);
    return _sendNowPlaying(
      CarPlayNowPlaying(
        slug: station.slug,
        station: station.displayName,
        title: hasTrack ? track.title : null,
        artist: hasTrack ? track.artist : null,
        playing:
            _lastNowPlaying.slug == station.slug && _lastNowPlaying.playing,
      ),
    );
  }

  Future<void> _sendNowPlaying(CarPlayNowPlaying value) async {
    if (value == _lastNowPlaying) return;
    _lastNowPlaying = value;
    await _invoke('nowPlaying', value.toJson());
  }

  Future<void> dispose() async {
    _channel.setMethodCallHandler(null);
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    _initialized = false;
  }

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'getMenu':
        return menuPayload(_host.menu());
      case 'play':
        final args = call.arguments;
        final slug = args is Map ? args['slug'] : null;
        final station = slug is String ? stationBySlug(slug) : null;
        if (station == null) return false;
        unawaited(
          _host.play(station).catchError((Object e, StackTrace st) {
            logError('CarPlay: start failed', e, st);
          }),
        );
        return true;
      default:
        throw MissingPluginException('CarPlay: unknown method');
    }
  }

  Future<void> _invoke(String method, Object? arguments) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on MissingPluginException {
      // No native side (not iOS): nothing to do.
    } on PlatformException catch (e) {
      logError('CarPlay: $method failed', e);
    }
  }

  /// Payload for `setMenu`/`getMenu`.
  static Map<String, Object> menuPayload(List<AutoMenuFolder> folders) =>
      <String, Object>{
        'folders': <Map<String, Object>>[for (final f in folders) f.toJson()],
      };
}

CarPlayBridge? _active;

/// Starts the CarPlay bridge on iOS (no-op elsewhere). Called in `main()`
/// right after `initAudio()` with the returned service, so a launch through
/// CarPlay alone (app not opened) has menu and playback immediately.
///
/// [create] replaces the channel bridge in tests.
Future<CarPlayBridge> initCarPlay(
  PlaybackService playback, {
  @visibleForTesting CarPlayBridge Function(CarPlayHost host)? create,
}) async {
  final existing = _active;
  if (existing != null) return existing;
  final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  if (!isIos || playback is! LinefmAudioHandler) {
    return const NoopCarPlayBridge();
  }
  final host = AudioHandlerCarPlayHost(playback);
  final bridge = create == null
      ? MethodChannelCarPlayBridge(host: host)
      : create(host);
  try {
    await bridge.init();
  } on Object catch (e, st) {
    logError('CarPlay bridge not started', e, st);
  }
  return _active = bridge;
}

/// Tests only: forget the started bridge.
@visibleForTesting
void resetCarPlayForTest() => _active = null;
