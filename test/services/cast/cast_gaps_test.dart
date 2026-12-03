import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/data/api/laut_api.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/cast/browser_cast.dart';
import 'package:linefm_radio/services/cast/cast_backend.dart';
import 'package:linefm_radio/services/cast/cast_backend_stub.dart'
    as web_backend;
import 'package:linefm_radio/services/cast/cast_button.dart';
import 'package:linefm_radio/services/cast/cast_handoff.dart';
import 'package:linefm_radio/services/cast/cast_service.dart';
import 'package:linefm_radio/services/cast/chrome_cast_service.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/in_memory_prefs_store.dart';
import '../../support/service_doubles.dart';
import '../../support/test_doubles.dart';
import 'browser_cast_helpers.dart' as browser;
import 'cast_helpers.dart';

/// Backend whose calls fail on demand.
class _FlakyBackend extends FakeCastBackend {
  bool failDiscovery = false;
  bool failSession = false;
  int failLoads = 0;
  bool failStop = false;
  bool failVolume = false;
  bool failEnd = false;

  @override
  Future<void> startDiscovery({bool activeScan = false}) async {
    if (failDiscovery) throw StateError('discovery');
    await super.startDiscovery(activeScan: activeScan);
  }

  @override
  Future<void> stopDiscovery() async {
    if (failDiscovery) throw StateError('discovery');
  }

  @override
  Future<bool> startSession(CastDevice device) async {
    if (failSession) throw StateError('session');
    return super.startSession(device);
  }

  @override
  Future<void> endSession() async {
    if (failEnd) throw StateError('end');
    await super.endSession();
  }

  @override
  Future<void> load(CastMedia media) async {
    final gate = loadGate;
    if (gate != null) await gate.future;
    if (failLoads > 0) {
      failLoads--;
      throw StateError('load');
    }
    loads.add(media);
  }

  @override
  Future<void> stopMedia() async {
    if (failStop) throw StateError('stop');
    await super.stopMedia();
  }

  @override
  void setVolume(double volume) {
    if (failVolume) throw StateError('volume');
    super.setVolume(volume);
  }
}

class _StubApi implements LautApi {
  _StubApi(this._streamUrl);

  final Future<String?> Function() _streamUrl;

  @override
  Future<String?> streamUrl(String slug) => _streamUrl();

  @override
  Future<Track?> currentSong(String slug) async => null;

  @override
  Future<List<Track>> lastSongs(String slug) async => const <Track>[];

  @override
  Future<int?> listeners(String slug) async => null;

  @override
  Future<List<ScheduleSlot>> schedule(String slug) async =>
      const <ScheduleSlot>[];
}

/// Bridge whose media load fails.
class _FailingLoadBridge extends browser.FakeBrowserCastBridge {
  _FailingLoadBridge() : super(decision: true);

  @override
  Future<bool> loadMedia({
    required String url,
    required String contentType,
    required String title,
    required String artist,
    required String album,
    String? imageUrl,
  }) async => false;
}

void main() {
  final station = stationsCatalog.first;
  final other = stationsCatalog[1];

  group('value types', () {
    test('CastDevice compares by id', () {
      const a = CastDevice(id: 'x', name: 'A');
      const b = CastDevice(id: 'x', name: 'B');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const CastDevice(id: 'y', name: 'A')));
    });

    test('CastState compares all parts and hashes consistently', () {
      const one = CastState(
        available: true,
        devices: <CastDevice>[tv],
        connectedDevice: tv,
      );
      const same = CastState(
        available: true,
        devices: <CastDevice>[tv],
        connectedDevice: tv,
      );
      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(one.isPlayingMedia, isFalse);
      expect(
        one,
        isNot(
          const CastState(
            available: true,
            devices: <CastDevice>[tv, speaker],
            connectedDevice: tv,
          ),
        ),
      );
      expect(
        one,
        isNot(
          const CastState(
            available: true,
            devices: <CastDevice>[speaker],
            connectedDevice: tv,
          ),
        ),
      );
      expect(
        one,
        isNot(
          const CastState(
            available: true,
            devices: <CastDevice>[CastDevice(id: 'tv', name: 'Anders')],
            connectedDevice: tv,
          ),
        ),
      );
      expect(one, isNot(const CastState()));
    });

    test('CastLinkState and CastMedia compare and hash by value', () {
      const link = CastLinkState(CastLink.connected, tv);
      expect(link, const CastLinkState(CastLink.connected, tv));
      expect(
        link.hashCode,
        const CastLinkState(CastLink.connected, tv).hashCode,
      );
      expect(link, isNot(const CastLinkState(CastLink.connecting, tv)));

      final media = CastMedia(
        streamUrl: Uri.parse('https://s/x'),
        title: 'T',
        artist: 'A',
        stationName: 'S',
      );
      final copy = CastMedia(
        streamUrl: Uri.parse('https://s/x'),
        title: 'T',
        artist: 'A',
        stationName: 'S',
      );
      expect(media, copy);
      expect(media.hashCode, copy.hashCode);
      expect(media.toString(), 'CastMedia(A - T @ S)');
    });
  });

  group('NoopCastService', () {
    test('answers without effect', () async {
      const service = NoopCastService();
      expect(service.state, const CastState());
      expect(await service.states.first, const CastState());
      await service.startDiscovery();
      await service.stopDiscovery();
      await service.connect(tv);
      await service.disconnect();
      await service.cast(station, null);
      await service.updateTrack(station, null);
      await service.stopMedia();
      await service.setVolume(0.5);
      await service.dispose();
    });
  });

  group('web backend factory', () {
    test('without the browser bridge there is no backend', () async {
      expect(await web_backend.createPluginBackend(), isNull);
    });
  });

  group('browser bridge', () {
    test('no-op bridge does nothing and says so', () async {
      const bridge = NoopBrowserCastBridge();
      expect(bridge.supported, isFalse);
      expect(bridge.decision, isNull);
      bridge
        ..grant()
        ..deny()
        ..reset()
        ..onChange(() {})
        ..endSession()
        ..setVolume(1);
      expect(await bridge.loadSdk(), isFalse);
      expect(bridge.castState, '');
      expect(bridge.deviceId, '');
      expect(bridge.deviceName, '');
      expect(await bridge.requestSession(), isFalse);
      expect(
        await bridge.loadMedia(
          url: 'u',
          contentType: 'c',
          title: 't',
          artist: 'a',
          album: 'b',
        ),
        isFalse,
      );
      await bridge.stopMedia();
    });

    test('discovery calls of the web backend are no-ops', () async {
      final bridge = browser.FakeBrowserCastBridge(decision: true);
      final backend = BrowserCastBackend(bridge);
      await backend.startDiscovery(activeScan: true);
      await backend.stopDiscovery();
      await backend.dispose();
    });

    test('changes after dispose are ignored', () async {
      final bridge = browser.FakeBrowserCastBridge(decision: true);
      final backend = BrowserCastBackend(bridge);
      final seen = <List<CastDevice>>[];
      final sub = backend.devicesStream.listen(seen.add);
      await backend.dispose();
      bridge.emit('CONNECTED');
      await browser.settle();
      expect(seen, isEmpty);
      expect(backend.devices, isEmpty);
      await sub.cancel();
    });

    test('a failed media load is an error', () async {
      final backend = BrowserCastBackend(_FailingLoadBridge());
      addTearDown(backend.dispose);
      await expectLater(
        backend.load(
          CastMedia(
            streamUrl: Uri.parse('https://s/x'),
            title: 'T',
            artist: 'A',
            stationName: 'S',
          ),
        ),
        throwsStateError,
      );
    });
  });

  group('ChromeCastService failures', () {
    late _FlakyBackend backend;
    late ChromeCastService service;

    setUp(() {
      backend = _FlakyBackend();
      service = ChromeCastService(backend: backend, resolveStreamUrl: url);
    });
    tearDown(() => service.dispose());

    test('discovery errors are logged, not thrown', () async {
      backend.failDiscovery = true;
      await service.startDiscovery(activeScan: true);
      await service.stopDiscovery();
    });

    test('a failing session start is swallowed', () async {
      backend.failSession = true;
      await service.connect(tv);
      expect(service.state.isCasting, isFalse);
    });

    test('a failing session end still resets the state', () async {
      await service.connect(tv);
      backend.failEnd = true;
      await service.disconnect();
      expect(service.state.station, isNull);
    });

    test('stopMedia and setVolume swallow backend errors', () async {
      await service.connect(tv);
      backend
        ..failStop = true
        ..failVolume = true;
      await service.stopMedia();
      await service.setVolume(0.4);
      expect(backend.volumes, isEmpty);
    });

    test('stopMedia without a connected session does not call the backend', () {
      return service.stopMedia().then((_) => expect(backend.stopMediaCalls, 0));
    });

    test(
      'a title change during the lookup is loaded once with the new title',
      () async {
        final gate = Completer<void>();
        final resolving = ChromeCastService(
          backend: backend,
          resolveStreamUrl: (s) async {
            await gate.future;
            return url(s);
          },
        );
        addTearDown(resolving.dispose);
        backend.setLink(const CastLinkState(CastLink.connected, tv));
        final first = resolving.cast(station, a);
        final second = resolving.updateTrack(station, b);
        gate.complete();
        await Future.wait(<Future<void>>[first, second]);
        expect(backend.loads, hasLength(1));
        expect(backend.loads.single.title, b.title);
      },
    );

    test('a failed load is retried when a newer request is waiting', () async {
      await service.connect(tv);
      final gate = Completer<void>();
      backend
        ..failLoads = 1
        ..loadGate = gate;
      final first = service.cast(station, a);
      await settle();
      final second = service.updateTrack(station, b);
      gate.complete();
      await Future.wait(<Future<void>>[first, second]);
      expect(backend.loads.single.title, b.title);
    });

    test('a failed load without a newer request ends quietly', () async {
      await service.connect(tv);
      backend.failLoads = 1;
      await service.cast(station, a);
      expect(backend.loads, isEmpty);
    });

    test('a session lost during the lookup loads nothing', () async {
      final gate = Completer<void>();
      final slow = ChromeCastService(
        backend: backend,
        resolveStreamUrl: (s) async {
          await gate.future;
          return url(s);
        },
      );
      addTearDown(slow.dispose);
      backend.setLink(const CastLinkState(CastLink.connected, tv));
      final cast = slow.cast(station, a);
      backend.setLink(CastLinkState.none);
      gate.complete();
      await cast;
      expect(backend.loads, isEmpty);
    });

    test('disposing during the lookup loads nothing', () async {
      final gate = Completer<void>();
      final slow = ChromeCastService(
        backend: backend,
        resolveStreamUrl: (s) async {
          await gate.future;
          return url(s);
        },
      );
      backend.setLink(const CastLinkState(CastLink.connected, tv));
      final cast = slow.cast(station, a);
      await slow.dispose();
      gate.complete();
      await cast;
      expect(backend.loads, isEmpty);
    });

    test('commands after dispose do not touch the closed stream', () async {
      final closed = ChromeCastService(backend: backend, resolveStreamUrl: url);
      await closed.dispose();
      await closed.cast(other, null);
      expect(closed.state.station, isNull);
    });
  });

  group('CastHandoff and stream URL', () {
    test('a failing local stop is logged and the handover goes on', () async {
      final backend = FakeCastBackend();
      final service = ChromeCastService(
        backend: backend,
        resolveStreamUrl: url,
      );
      addTearDown(service.dispose);
      final handoff = CastHandoff(
        service: service,
        stopLocal: () async => throw StateError('stop'),
        activeStation: () => station,
        currentTrack: () => a,
      );
      handoff.onCastState(
        const CastState(available: true, connectedDevice: tv),
      );
      backend.setLink(const CastLinkState(CastLink.connected, tv));
      await settle();
      handoff.onLocalState(const PlayerUiState(status: PlayerStatus.playing));
      await settle();
    });

    test('https stream_url of the API is used', () async {
      final api = _StubApi(() async => 'https://stream.laut.fm/live');
      expect(
        await resolveCastStreamUrl(api, station),
        Uri.parse('https://stream.laut.fm/live'),
      );
    });

    test('missing, plain http or failing stream_url falls back', () async {
      final fallback = Uri.parse(station.fallbackStreamUrl);
      expect(
        await resolveCastStreamUrl(_StubApi(() async => null), station),
        fallback,
      );
      expect(
        await resolveCastStreamUrl(
          _StubApi(() async => 'http://stream.laut.fm/live'),
          station,
        ),
        fallback,
      );
      expect(
        await resolveCastStreamUrl(
          _StubApi(() async => throw StateError('offline')),
          station,
        ),
        fallback,
      );
    });
  });

  group('CastButton sheet', () {
    Future<void> pump(WidgetTester tester, CastService service) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ...noopServiceOverrides(cast: false),
            prefsProvider.overrideWithValue(InMemoryPrefsStore()),
            ...offlineDataOverrides(),
            castServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            theme: buildLinefmTheme(Brightness.dark),
            locale: const Locale('de'),
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: Center(child: CastButton())),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('browser picker: the button itself starts the session', (
      tester,
    ) async {
      final backend = FakeCastBackend();
      final service = ChromeCastService(
        backend: backend,
        resolveStreamUrl: url,
      );
      addTearDown(service.dispose);
      await pump(tester, service);
      backend.setDevices(const <CastDevice>[browserPickerDevice]);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byIcon(Icons.cast));
      await tester.pump();
      await tester.pump();
      expect(service.state.connectedDevice, browserPickerDevice);
    });

    testWidgets('sheet while casting disconnects', (tester) async {
      final backend = FakeCastBackend();
      final service = ChromeCastService(
        backend: backend,
        resolveStreamUrl: url,
      );
      addTearDown(service.dispose);
      await pump(tester, service);
      backend.setDevices(<CastDevice>[tv]);
      await service.connect(tv);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byIcon(Icons.cast_connected));
      await tester.pumpAndSettle();
      expect(find.text('Verbunden mit Wohnzimmer'), findsWidgets);
      await tester.tap(find.text('Übertragung beenden'));
      await tester.pumpAndSettle();
      expect(backend.endCalls, 1);
      expect(service.state.isCasting, isFalse);
    });

    testWidgets('sheet shows the empty and the searching state', (
      tester,
    ) async {
      final backend = FakeCastBackend();
      final service = ChromeCastService(
        backend: backend,
        resolveStreamUrl: url,
      );
      addTearDown(service.dispose);
      await pump(tester, service);
      backend.setDevices(<CastDevice>[tv]);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byIcon(Icons.cast));
      await tester.pumpAndSettle();
      backend.setDevices(const <CastDevice>[]);
      await tester.pumpAndSettle();
      expect(find.text('Keine Geräte gefunden.'), findsOneWidget);
      backend.setLink(const CastLinkState(CastLink.connecting, tv));
      await tester.pumpAndSettle();
      expect(find.text('Suche nach Geräten …'), findsOneWidget);
    });
  });
}
