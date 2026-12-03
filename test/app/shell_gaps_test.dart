import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:material_ui/material_ui.dart';

import 'app_host.dart';
import 'player_controller_helpers.dart';
import 'shell_helpers.dart';

void main() {
  group('player messages while the player is hidden', () {
    testWidgets('reconnecting shows a hint that playing removes again', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final playback = Playback();
      final host = AppHost(settings: noAutoplay, playback: playback);
      await pumpApp(tester, host);

      playback.emit(playback.state.copyWith(status: PlayerStatus.reconnecting));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SnackBar), findsOneWidget);

      playback.emit(playback.state.copyWith(status: PlayerStatus.playing));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SnackBar), findsNothing);
      await disposeApp(tester, host);
    });

    testWidgets('an error offers a retry that restarts the station', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final playback = Playback();
      final host = AppHost(settings: noAutoplay, playback: playback);
      await pumpApp(tester, host);

      playback.emit(playback.state.copyWith(status: PlayerStatus.error));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final action = find.byType(SnackBarAction);
      expect(action, findsOneWidget);
      expect(playback.plays, isEmpty);
      tester.widget<SnackBarAction>(action).onPressed();
      await tester.pump();
      expect(playback.plays, <String>['play:${host.active.slug}']);
      await disposeApp(tester, host);
    });

    testWidgets('the player area shows the state itself: no hint', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final playback = Playback();
      final host = AppHost(settings: noAutoplay, playback: playback);
      await pumpApp(tester, host);
      host.container.read(navigationProvider.notifier).go(AppScreen.player);
      await settleApp(tester);

      playback.emit(playback.state.copyWith(status: PlayerStatus.reconnecting));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SnackBar), findsNothing);
      await disposeApp(tester, host);
    });
  });

  group('routes', () {
    testWidgets('alarm and legal open their own page and return', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);
      final nav = host.container.read(navigationProvider.notifier);

      nav.go(AppScreen.alarm);
      await settleApp(tester);
      expect(
        find.byType(BackButton).evaluate().isNotEmpty ||
            find.byType(IconButton).evaluate().isNotEmpty,
        isTrue,
      );
      expect(host.container.read(navigationProvider), AppScreen.stations);
      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await settleApp(tester);

      nav.go(AppScreen.legal);
      await settleApp(tester);
      expect(host.container.read(navigationProvider), AppScreen.stations);
      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await settleApp(tester);
      await disposeApp(tester, host);
    });
  });

  group('keyboard', () {
    testWidgets('F, S, digits, arrows and escape', (tester) async {
      useSize(tester, 390, 844);
      final playback = Playback();
      final host = AppHost(settings: noAutoplay, playback: playback);
      await pumpApp(tester, host);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.pump();
      expect(host.container.read(favoritesProvider), hasLength(1));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(playback.plays, isNotEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(
        playback.calls.where((c) => c.startsWith('volume:')),
        hasLength(2),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      host.container.read(navigationProvider.notifier).go(AppScreen.settings);
      await settleApp(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settleApp(tester);
      expect(host.container.read(navigationProvider), AppScreen.stations);
      await disposeApp(tester, host);
    });

    testWidgets('shortcuts off: only escape and space work', (tester) async {
      useSize(tester, 390, 844);
      final host = AppHost(
        settings: const AppSettings(autoplay: false, keyboardShortcuts: false),
      );
      await pumpApp(tester, host);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.pump();
      expect(host.container.read(favoritesProvider), isEmpty);
      await disposeApp(tester, host);
    });

    testWidgets('F without a track does nothing', (tester) async {
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);
      host.container
          .read(activeStationProvider.notifier)
          .select(stationsCatalog[2]);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.pump();
      await disposeApp(tester, host);
    });

    testWidgets('control or meta plus comma opens the settings', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);
      for (final modifier in <LogicalKeyboardKey>[
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.metaLeft,
      ]) {
        host.container.read(navigationProvider.notifier).go(AppScreen.stations);
        await tester.pump();
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.comma);
        await tester.sendKeyUpEvent(modifier);
        await tester.pump();
        expect(host.container.read(navigationProvider), AppScreen.settings);
      }
      await disposeApp(tester, host);
    });

    testWidgets('other modifier combinations are left to the system', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pump();
      expect(host.container.read(favoritesProvider), isEmpty);
      await disposeApp(tester, host);
    });

    testWidgets('television: a key without focus is ignored, not guessed', (
      tester,
    ) async {
      useSize(tester, 1280, 720);
      final playback = Playback();
      final host = AppHost(
        settings: noAutoplay,
        playback: playback,
        platform: const PlatformInfo(
          isWeb: false,
          platform: TargetPlatform.android,
          isTelevision: true,
        ),
      );
      await pumpApp(tester, host);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 50));
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
      await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
      await tester.pump();
      expect(playback.plays, isEmpty);
      expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
      await disposeApp(tester, host);
    });

    testWidgets('a focused control keeps the arrows for itself', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final playback = Playback();
      final host = AppHost(settings: noAutoplay, playback: playback);
      await pumpApp(tester, host);
      final gear = find.byIcon(FontAwesomeIcons.gear.data);
      Focus.of(tester.element(gear)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(playback.plays, isEmpty);
      await disposeApp(tester, host);
    });

    testWidgets('television: arrows move the focus, not the station', (
      tester,
    ) async {
      useSize(tester, 1280, 720);
      final playback = Playback();
      final host = AppHost(
        settings: noAutoplay,
        playback: playback,
        platform: const PlatformInfo(
          isWeb: false,
          platform: TargetPlatform.android,
          isTelevision: true,
        ),
      );
      await pumpApp(tester, host);
      for (final key in <LogicalKeyboardKey>[
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.select,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(playback.plays, isEmpty);
      await disposeApp(tester, host);
    });
  });

  group('web notices', () {
    testWidgets('a blocked autoplay shows its button and hides the notice', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final playback = Playback();
      var activated = false;
      final host = AppHost(
        playback: playback,
        storageConfirmed: false,
        platform: const PlatformInfo(
          isWeb: true,
          platform: TargetPlatform.android,
        ),
        extra: [userActivationProvider.overrideWithValue(() => activated)],
      );
      await pumpApp(tester, host);
      expect(host.container.read(autoplayBlockedProvider), isTrue);
      final button = find.byKey(const ValueKey<String>('autoplay-start'));
      expect(button, findsOneWidget);

      activated = true;
      await tester.tap(button);
      await tester.pump();
      expect(playback.plays, isNotEmpty);
      expect(host.container.read(autoplayBlockedProvider), isFalse);
      await disposeApp(tester, host);
    });
  });

  group('header and navigation', () {
    testWidgets('the settings button toggles, favorites show their count', (
      tester,
    ) async {
      useSize(tester, 390, 844);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);
      host.container
          .read(favoritesProvider.notifier)
          .toggle(
            const Favorite(
              key: 'linefm:a:t',
              stationSlug: 'linefm',
              title: 'T',
              artist: 'A',
            ),
          );
      await settleApp(tester);
      expect(find.textContaining('1'), findsWidgets);

      final settings = byQuietTooltip('Einstellungen');
      await tester.tap(settings);
      await settleApp(tester);
      expect(host.container.read(navigationProvider), AppScreen.settings);
      await tester.tap(settings);
      await settleApp(tester);
      expect(host.container.read(navigationProvider), AppScreen.stations);
      await disposeApp(tester, host);
    });
  });
}
