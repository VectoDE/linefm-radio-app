import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/cast/browser_cast.dart';
import 'package:linefm_radio/services/cast/cast_backend.dart';
import 'package:linefm_radio/services/cast/cast_backend_stub.dart'
    as web_backend;
import 'package:linefm_radio/services/cast/cast_button.dart';
import 'package:linefm_radio/services/cast/cast_service.dart';
import 'package:linefm_radio/services/cast/chrome_cast_service.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/in_memory_prefs_store.dart';
import '../../support/service_doubles.dart';
import '../../support/test_doubles.dart';
import 'browser_cast_helpers.dart' as browser;
import 'cast_helpers.dart';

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
