import 'dart:async';
import 'dart:io' show Platform;

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/services/audio/native_audio_init_io.dart';
import 'package:smtc_windows/smtc_windows.dart';

import 'audio_handler_helpers.dart';

/// Stand-in for the Windows SMTC, which needs the Rust library.
class _FakeSmtc extends Fake implements SMTCWindows {
  _FakeSmtc({this.failUpdates = false});

  final bool failUpdates;
  final StreamController<PressedButton> buttons =
      StreamController<PressedButton>.broadcast(sync: true);
  final List<PlaybackStatus> statuses = <PlaybackStatus>[];
  final List<MusicMetadata> shown = <MusicMetadata>[];
  bool disposed = false;

  @override
  Stream<PressedButton> get buttonPressStream => buttons.stream;

  @override
  Future<void> setPlaybackStatus(PlaybackStatus status) async {
    if (failUpdates) throw StateError('status refused');
    statuses.add(status);
  }

  @override
  Future<void> updateMetadata(MusicMetadata metadata) async {
    if (failUpdates) throw StateError('metadata refused');
    shown.add(metadata);
  }

  @override
  Future<void> dispose() async => disposed = true;
}

PlaybackState _state(AudioProcessingState processing, {bool playing = false}) =>
    PlaybackState(processingState: processing, playing: playing);

void main() {
  group('initNativeAudioBackend', () {
    late String titleBefore;

    setUp(() => titleBefore = JustAudioMediaKit.title);
    tearDown(() => JustAudioMediaKit.title = titleBefore);

    test('Windows starts media_kit and sets the title', () {
      var started = 0;
      initNativeAudioBackend(
        windows: true,
        linux: false,
        ensureMediaKit: () => started++,
      );
      expect(started, 1);
      expect(JustAudioMediaKit.title, 'LINEFM Radio');
    });

    test('Linux starts media_kit and sets the title', () {
      var started = 0;
      initNativeAudioBackend(
        windows: false,
        linux: true,
        ensureMediaKit: () => started++,
      );
      expect(started, 1);
      expect(JustAudioMediaKit.title, 'LINEFM Radio');
    });

    test('other platforms keep the native backend', () {
      var started = 0;
      initNativeAudioBackend(
        windows: false,
        linux: false,
        ensureMediaKit: () => started++,
      );
      expect(started, 0);
      expect(JustAudioMediaKit.title, titleBefore);
    });

    test('without overrides the running platform decides', () {
      var started = 0;
      initNativeAudioBackend(ensureMediaKit: () => started++);
      expect(started, Platform.isWindows || Platform.isLinux ? 1 : 0);
    });
  });

  group('attachDesktopMediaControls', () {
    late LinefmAudioHandler h;

    setUp(() => h = handler(FakeRadioPlayer()));
    tearDown(() => h.dispose());

    test('does nothing outside Windows', () async {
      var initialized = false;
      final result = await attachDesktopMediaControls(
        h,
        windows: false,
        initialize: () async => initialized = true,
      );
      expect(result, isNull);
      expect(initialized, isFalse);
    });

    test('the running platform decides without an override', () async {
      final result = await attachDesktopMediaControls(
        h,
        initialize: () async {},
        create: ({config, status}) => _FakeSmtc(),
      );
      if (Platform.isWindows) {
        expect(result, isA<WindowsSmtcBridge>());
        await (result! as WindowsSmtcBridge).dispose();
      } else {
        expect(result, isNull);
      }
    });

    test('a missing native library keeps the app running', () async {
      final result = await attachDesktopMediaControls(
        h,
        windows: true,
        initialize: () async => throw StateError('no rust library'),
      );
      expect(result, isNull);
    });

    test('hands back the started bridge', () async {
      SMTCConfig? seenConfig;
      PlaybackStatus? seenStatus;
      final smtc = _FakeSmtc();
      final result = await attachDesktopMediaControls(
        h,
        windows: true,
        initialize: () async {},
        create: ({config, status}) {
          seenConfig = config;
          seenStatus = status;
          return smtc;
        },
      );
      expect(result, isA<WindowsSmtcBridge>());
      expect(seenStatus, PlaybackStatus.stopped);
      expect(seenConfig?.stopEnabled, isTrue);
      expect(seenConfig?.fastForwardEnabled, isFalse);
      await (result! as WindowsSmtcBridge).dispose();
      expect(smtc.disposed, isTrue);
    });
  });

  group('WindowsSmtcBridge', () {
    late FakeRadioPlayer player;
    late LinefmAudioHandler h;
    late _FakeSmtc smtc;
    late WindowsSmtcBridge bridge;

    Future<void> startBridge({bool failUpdates = false}) async {
      player = FakeRadioPlayer();
      h = handler(player);
      smtc = _FakeSmtc(failUpdates: failUpdates);
      bridge = WindowsSmtcBridge(h, create: ({config, status}) => smtc);
      await bridge.start();
    }

    tearDown(() async {
      await bridge.dispose();
      await h.dispose();
    });

    test('mirrors playback states into the transport controls', () async {
      await startBridge();
      await h.playStation(stationsCatalog.first);
      await settle();
      expect(smtc.statuses, contains(PlaybackStatus.changing));
      expect(smtc.statuses.last, PlaybackStatus.playing);

      await h.stop();
      await settle();
      expect(smtc.statuses.last, PlaybackStatus.stopped);
    });

    test('maps every processing state', () async {
      await startBridge();
      smtc.statuses.clear();
      h.playbackState
        ..add(_state(AudioProcessingState.loading))
        ..add(_state(AudioProcessingState.buffering))
        ..add(_state(AudioProcessingState.ready))
        ..add(_state(AudioProcessingState.ready, playing: true))
        ..add(_state(AudioProcessingState.idle))
        ..add(_state(AudioProcessingState.completed))
        ..add(_state(AudioProcessingState.error));
      await settle();
      expect(smtc.statuses, <PlaybackStatus>[
        PlaybackStatus.changing,
        PlaybackStatus.changing,
        PlaybackStatus.paused,
        PlaybackStatus.playing,
        PlaybackStatus.stopped,
        PlaybackStatus.stopped,
        PlaybackStatus.stopped,
      ]);
    });

    test('forwards the media keys to the handler', () async {
      await startBridge();
      await h.playStation(stationsCatalog[1]);
      await settle();

      smtc.buttons.add(PressedButton.next);
      await settle();
      expect(h.state.station, stationsCatalog[2]);

      smtc.buttons.add(PressedButton.previous);
      await settle();
      expect(h.state.station, stationsCatalog[1]);

      smtc.buttons.add(PressedButton.channelUp);
      await settle();
      expect(h.state.station, stationsCatalog[2]);

      smtc.buttons.add(PressedButton.channelDown);
      await settle();
      expect(h.state.station, stationsCatalog[1]);

      smtc.buttons.add(PressedButton.pause);
      await settle();
      expect(h.state.status, PlayerStatus.idle);

      smtc.buttons.add(PressedButton.play);
      await settle();
      expect(h.state.status, PlayerStatus.playing);

      smtc.buttons.add(PressedButton.stop);
      await settle();
      expect(h.state.status, PlayerStatus.idle);
    });

    test('ignores keys a live stream cannot honour', () async {
      await startBridge();
      smtc.buttons
        ..add(PressedButton.fastForward)
        ..add(PressedButton.rewind)
        ..add(PressedButton.record);
      await settle();
      expect(player.opened, isEmpty);
      expect(player.stops, 0);
    });

    test('shows station and track metadata with a web cover', () async {
      await startBridge();
      h.mediaItem.add(
        MediaItem(
          id: 'a',
          title: 'Title',
          artist: 'Artist',
          album: 'Album',
          artUri: Uri.parse('https://cover.example/a.jpg'),
        ),
      );
      await settle();
      final m = smtc.shown.single;
      expect(m.title, 'Title');
      expect(m.artist, 'Artist');
      expect(m.album, 'Album');
      expect(m.albumArtist, 'Album');
      expect(m.thumbnail, 'https://cover.example/a.jpg');
    });

    test('falls back to the album and drops non-web covers', () async {
      await startBridge();
      h.mediaItem
        ..add(null)
        ..add(
          MediaItem(
            id: 'b',
            title: 'Station',
            album: 'Album',
            artUri: Uri.parse('asset:///logo.png'),
          ),
        )
        ..add(const MediaItem(id: 'c', title: 'No art', album: 'Album'));
      await settle();
      expect(smtc.shown, hasLength(2));
      expect(smtc.shown.first.artist, 'Album');
      expect(smtc.shown.first.thumbnail, isNull);
      expect(smtc.shown.last.thumbnail, isNull);
    });

    test('a refusing system never breaks playback', () async {
      await startBridge(failUpdates: true);
      h.mediaItem.add(const MediaItem(id: 'd', title: 'T'));
      h.playbackState.add(_state(AudioProcessingState.ready, playing: true));
      await settle();
      expect(smtc.statuses, isEmpty);
      expect(smtc.shown, isEmpty);
    });

    test('dispose releases the controls', () async {
      await startBridge();
      await bridge.dispose();
      expect(smtc.disposed, isTrue);
      expect(smtc.buttons.hasListener, isFalse);
    });
  });
}
