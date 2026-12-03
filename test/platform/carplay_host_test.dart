import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/platform/carplay_bridge.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/services/audio/browse_tree.dart';

import '../services/audio/audio_handler_helpers.dart';
import '../support/service_doubles.dart';

class _ThrowingBridge implements CarPlayBridge {
  int inits = 0;

  @override
  Future<void> init() async {
    inits++;
    throw StateError('scene gone');
  }

  @override
  Future<void> updateNowPlaying(Station station, Track? track) async {}
}

class _FailingHost implements CarPlayHost {
  @override
  List<AutoMenuFolder> menu() => BrowseTree.menu();

  @override
  Stream<void> get menuChanges => const Stream<void>.empty();

  @override
  Stream<CarPlayNowPlaying> get nowPlaying =>
      const Stream<CarPlayNowPlaying>.empty();

  @override
  Future<void> play(Station station) async => throw StateError('no audio');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(CarPlayBridge.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> sent;

  setUp(() {
    sent = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent.add(call);
      return null;
    });
  });

  tearDown(() {
    resetCarPlayForTest();
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  final linefm = stationBySlug('linefm')!;

  test('the no-op bridge accepts everything', () async {
    const bridge = NoopCarPlayBridge();
    await bridge.init();
    await bridge.updateNowPlaying(linefm, null);
  });

  test('equal values have equal hash codes', () {
    const a = CarPlayNowPlaying(slug: 'linefm', station: 'LINEFM');
    const b = CarPlayNowPlaying(slug: 'linefm', station: 'LINEFM');
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a == const CarPlayNowPlaying(slug: 'x'), isFalse);
  });

  group('AudioHandlerCarPlayHost', () {
    late FakeRadioPlayer player;
    late LinefmAudioHandler audio;
    late AudioHandlerCarPlayHost host;

    setUp(() {
      player = FakeRadioPlayer();
      audio = handler(player);
      host = AudioHandlerCarPlayHost(audio);
    });

    tearDown(() => audio.dispose());

    test('menu has the three car folders', () {
      final folders = host.menu();
      expect(folders.map((f) => f.section), AutoMenuSection.values);
    });

    test('menu changes follow favorites, then stop on cancel', () async {
      var changes = 0;
      final sub = host.menuChanges.listen((_) => changes++);
      audio.favoriteStationSlugs = <String>{'linefm'};
      await settle();
      expect(changes, greaterThanOrEqualTo(1));
      await sub.cancel();
      final before = changes;
      audio.favoriteStationSlugs = <String>{'fobfm'};
      await settle();
      expect(changes, before);
    });

    test('now playing reports station and playing state', () async {
      final values = <CarPlayNowPlaying>[];
      final sub = host.nowPlaying.listen(values.add);
      await host.play(linefm);
      await settle();
      expect(player.opened, isNotEmpty);
      expect(values.last.slug, linefm.slug);
      expect(values.last.playing, isTrue);
      await sub.cancel();
    });
  });

  group('MethodChannelCarPlayBridge errors', () {
    test('a failing start is only logged, play still answers true', () async {
      final bridge = MethodChannelCarPlayBridge(host: _FailingHost());
      await bridge.init();
      final reply = Completer<Object?>();
      const codec = StandardMethodCodec();
      await messenger.handlePlatformMessage(
        CarPlayBridge.channelName,
        codec.encodeMethodCall(
          const MethodCall('play', <String, Object?>{'slug': 'linefm'}),
        ),
        (data) => reply.complete(codec.decodeEnvelope(data!)),
      );
      expect(await reply.future, isTrue);
      await settle();
      await bridge.dispose();
    });

    test('a second init does nothing', () async {
      final bridge = MethodChannelCarPlayBridge(host: _FailingHost());
      await bridge.init();
      final count = sent.length;
      await bridge.init();
      expect(sent, hasLength(count));
      await bridge.dispose();
    });

    test('a native error is logged, not thrown', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'scene'),
      );
      final bridge = MethodChannelCarPlayBridge(host: _FailingHost());
      await bridge.init();
      await bridge.updateNowPlaying(linefm, null);
      await bridge.dispose();
    });
  });

  group('initCarPlay', () {
    test('outside iOS: no-op', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final audio = handler(FakeRadioPlayer());
      addTearDown(audio.dispose);
      expect(await initCarPlay(audio), isA<NoopCarPlayBridge>());
    });

    test('iOS without the audio handler: no-op', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(
        await initCarPlay(NoopPlaybackService()),
        isA<NoopCarPlayBridge>(),
      );
    });

    test('iOS: starts the channel bridge once and sends the menu', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final audio = handler(FakeRadioPlayer());
      addTearDown(audio.dispose);
      final bridge = await initCarPlay(audio);
      expect(bridge, isA<MethodChannelCarPlayBridge>());
      expect(sent.map((c) => c.method), contains('setMenu'));
      expect(await initCarPlay(audio), same(bridge));
      await (bridge as MethodChannelCarPlayBridge).dispose();
    });

    test('a bridge that fails to start is kept and logged', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final audio = handler(FakeRadioPlayer());
      addTearDown(audio.dispose);
      final failing = _ThrowingBridge();
      CarPlayHost? usedHost;
      final bridge = await initCarPlay(
        audio,
        create: (host) {
          usedHost = host;
          return failing;
        },
      );
      expect(bridge, same(failing));
      expect(failing.inits, 1);
      expect(usedHost, isA<AudioHandlerCarPlayHost>());
    });
  });
}
