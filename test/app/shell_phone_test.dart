import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/app.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/features/mini_player/mini_player.dart';
import 'package:linefm_radio/features/player/player_screen.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/features/settings/settings_screen.dart';
import 'package:linefm_radio/features/storage_notice/storage_notice.dart';
import 'package:material_ui/material_ui.dart';

import 'app_host.dart';
import 'shell_helpers.dart';

void main() {
  group('language', () {
    test('?lang= sets the language, otherwise system', () {
      expect(localeFromQuery(Uri.parse('/?lang=en')), const Locale('en'));
      expect(localeFromQuery(Uri.parse('/?lang=de')), const Locale('de'));
      expect(localeFromQuery(Uri.parse('/?lang=fr')), isNull);
      expect(localeFromQuery(Uri.parse('/')), isNull);
    });

    test('German stays German, everything else English', () {
      expect(resolveAppLocale(const Locale('de', 'AT')), const Locale('de'));
      expect(resolveAppLocale(const Locale('fr')), const Locale('en'));
      expect(resolveAppLocale(null), const Locale('en'));
    });

    testWidgets('?lang=en switches the UI to English', (tester) async {
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host, uri: Uri.parse('https://x/?lang=en'));
      expect(find.text('All stations'.toUpperCase()), findsOneWidget);
      expect(find.text('STATIONS'), findsOneWidget);
      await disposeApp(tester, host);
    });
  });

  group('phone', () {
    testWidgets('header, navigation, mini player and storage notice', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final host = AppHost(
        settings: noAutoplay,
        platform: const PlatformInfo(
          isWeb: true,
          platform: TargetPlatform.android,
        ),
        storageConfirmed: false,
      );
      await pumpApp(tester, host);

      expect(find.text('LINEFM'), findsOneWidget);
      expect(byQuietTooltip('Einstellungen'), findsOneWidget);
      for (final label in <String>['SENDER', 'PLAYER', 'VERLAUF']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.byType(MiniPlayer), findsOneWidget);
      expect(find.byType(StorageNotice), findsOneWidget);
      expect(find.text('ALLE SENDER'), findsOneWidget);
      expect(host.sink.events, contains('screen:stations'));
      await disposeApp(tester, host);
    });

    testWidgets('choose station: player shows title from the fake API', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);

      await tester.tap(find.text('LINEFM +RAP'));
      await settleApp(tester);

      expect(host.container.read(navigationProvider), AppScreen.player);
      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(find.text('ERFOLG IST KEIN GLÜCK'), findsWidgets);
      expect(find.byType(MiniPlayer), findsNothing);
      expect(host.playback.state.isPlaying, isTrue);
      expect(host.active.slug, 'linefmrap');
      // Exactly one play event (no double report from list + controller).
      expect(host.sink.names.where((n) => n == 'play'), hasLength(1));
      expect(host.sink.events, contains('screen:player'));
      await disposeApp(tester, host);
    });

    testWidgets('navigation and back lead to the stations', (tester) async {
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);

      await tester.tap(find.text('VERLAUF'));
      await settleApp(tester);
      expect(find.text('ZULETZT GESPIELT'), findsOneWidget);
      // History reports itself, the shell does not report twice.
      expect(
        host.sink.events.where((e) => e == 'screen:history'),
        hasLength(1),
      );

      await tester.tap(byQuietTooltip('Einstellungen'));
      await settleApp(tester);
      expect(find.byType(SettingsScreen), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Favoriten').first);
      await settleApp(tester);
      expect(host.container.read(navigationProvider), AppScreen.favorites);

      final handled = await tester.binding.handlePopRoute();
      await settleApp(tester);
      expect(handled, isTrue);
      expect(host.container.read(navigationProvider), AppScreen.stations);
      await disposeApp(tester, host);
    });

    testWidgets('settings button: role, label once, semantics tap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);

      // Exactly one node with the label (bubble without its own node).
      expect(find.semantics.byLabel('Einstellungen'), findsOneWidget);
      final data = tester
          .getSemantics(find.bySemanticsLabel('Einstellungen'))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);

      tester.semantics.tap(find.semantics.byLabel('Einstellungen'));
      await settleApp(tester);
      expect(host.container.read(navigationProvider), AppScreen.settings);
      await disposeApp(tester, host);
      handle.dispose();
    });

    testWidgets('bottom bar: semantics tap switches the view', (tester) async {
      final handle = tester.ensureSemantics();
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);

      for (final (label, screen) in <(String, AppScreen)>[
        ('Verlauf', AppScreen.history),
        ('Player', AppScreen.player),
        ('Sender', AppScreen.stations),
      ]) {
        final finder = find.semantics.byPredicate(
          (node) => node.label == label && node.flagsCollection.isButton,
        );
        expect(finder, findsOneWidget, reason: label);
        tester.semantics.tap(finder);
        await settleApp(tester);
        expect(host.container.read(navigationProvider), screen, reason: label);
      }
      await disposeApp(tester, host);
      handle.dispose();
    });

    testWidgets('predictive back (Android) behaves like back', (tester) async {
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);

      Future<void> gesture(String method, [Object? args]) async {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.backGesture.name,
          SystemChannels.backGesture.codec.encodeMethodCall(
            MethodCall(method, args),
          ),
          (_) {},
        );
        await settleApp(tester);
      }

      await tester.tap(find.text('VERLAUF'));
      await settleApp(tester);
      expect(host.container.read(navigationProvider), AppScreen.history);

      // Like OnBackInvokedCallback with enableOnBackInvokedCallback="true".
      await gesture('startBackGesture', <String, Object?>{
        'touchOffset': <double>[5, 400],
        'progress': 0.0,
        'swipeEdge': 0,
      });
      await gesture('updateBackGestureProgress', <String, Object?>{
        'touchOffset': <double>[120, 400],
        'progress': 0.6,
        'swipeEdge': 0,
      });
      await gesture('commitBackGesture');
      expect(host.container.read(navigationProvider), AppScreen.stations);

      // A cancelled gesture changes nothing.
      await tester.tap(find.text('VERLAUF'));
      await settleApp(tester);
      await gesture('startBackGesture', <String, Object?>{
        'touchOffset': <double>[5, 400],
        'progress': 0.0,
        'swipeEdge': 0,
      });
      await gesture('cancelBackGesture');
      expect(host.container.read(navigationProvider), AppScreen.history);
      await disposeApp(tester, host);
    });

    testWidgets('offline bar when laut.fm is not reachable', (tester) async {
      useSize(tester, 390, 844);
      final host = AppHost(
        settings: noAutoplay,
        repository: TestRepository(online: false),
      );
      await pumpApp(tester, host);
      expect(
        find.text('Keine Verbindung. LINEFM versucht es weiter.'),
        findsOneWidget,
      );
      await disposeApp(tester, host);
    });

    testWidgets('autoplay starts the last station', (tester) async {
      useSize(tester, 390, 844);
      final host = AppHost();
      await host.prefs.writeLastStation('linefmlofi');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpApp(tester, host);
      expect(host.playback.state.isPlaying, isTrue);
      expect(host.playback.state.station?.slug, 'linefmlofi');
      await disposeApp(tester, host);
    });

    testWidgets('Autoplay waits while Android Auto runs the app headless', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final host = AppHost();
      await host.prefs.writeLastStation('linefmlofi');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
      await pumpApp(tester, host);
      expect(host.playback.state.isPlaying, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settleApp(tester);
      expect(host.playback.state.station?.slug, 'linefmlofi');
      expect(host.playback.state.isPlaying, isTrue);
      await disposeApp(tester, host);
    });

    testWidgets('keyboard shortcuts: digit starts station, space stops', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);

      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await settleApp(tester);
      expect(host.active, stationsCatalog[2]);
      expect(host.playback.state.isPlaying, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await settleApp(tester);
      expect(host.playback.state.isPlaying, isFalse);
      await disposeApp(tester, host);
    });
  });
}
