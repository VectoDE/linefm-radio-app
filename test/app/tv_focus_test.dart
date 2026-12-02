// Android TV: the remote control (D-pad) must reach controls on every main
// screen, and the focus must be clearly visible. Runs with the TV platform
// flag and the Android target platform, without an emulator.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/alarm/alarm_screen.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:linefm_radio/ui/widgets/focus_ring.dart';
import 'package:material_ui/material_ui.dart';

import 'app_host.dart';
import 'shell_helpers.dart';

const PlatformInfo _tv = PlatformInfo(
  isWeb: false,
  platform: TargetPlatform.android,
  isTelevision: true,
);

final TargetPlatformVariant _android = TargetPlatformVariant.only(
  TargetPlatform.android,
);

/// Presses a D-pad key and lets the focus move.
Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump(const Duration(milliseconds: 50));
}

Future<AppHost> _open(
  WidgetTester tester, {
  PlatformInfo platform = _tv,
}) async {
  useSize(tester, 960, 540); // 1080p television at 2x density
  final host = AppHost(settings: noAutoplay, platform: platform);
  await pumpApp(tester, host);
  return host;
}

/// Focus rings drawn by [FocusRing] with the TV thickness.
Finder get _tvRing => find.byWidgetPredicate((w) {
  if (w is! DecoratedBox) return false;
  final d = w.decoration;
  if (d is! BoxDecoration) return false;
  final border = d.border;
  return border is Border &&
      border.top.width == LinefmFocusStyle.televisionRingWidth;
});

void main() {
  testWidgets('first D-pad press moves the focus instead of the station', (
    tester,
  ) async {
    final host = await _open(tester);
    final before = host.active;
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(host.active, before, reason: 'no station step on TV');
    final focus = FocusManager.instance.primaryFocus;
    expect(focus, isNotNull);
    expect(focus!.context, isNotNull);
    expect(focus.canRequestFocus, isTrue);
    await disposeApp(tester, host);
  }, variant: _android);

  testWidgets('without TV the arrow still steps the station', (tester) async {
    final host = await _open(
      tester,
      platform: const PlatformInfo(
        isWeb: false,
        platform: TargetPlatform.android,
      ),
    );
    final before = host.active;
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(host.active, isNot(before));
    await disposeApp(tester, host);
  }, variant: _android);

  for (final screen in <AppScreen>[
    AppScreen.stations,
    AppScreen.player,
    AppScreen.history,
    AppScreen.favorites,
    AppScreen.settings,
  ]) {
    testWidgets('${screen.name}: D-pad visits several controls', (
      tester,
    ) async {
      final host = await _open(tester);
      host.container.read(navigationProvider.notifier).go(screen);
      await settleApp(tester);

      final visited = <FocusNode>{};
      final keys = <LogicalKeyboardKey>[
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowUp,
      ];
      for (final key in keys) {
        await _press(tester, key);
        final focus = FocusManager.instance.primaryFocus;
        expect(focus?.context, isNotNull, reason: '${screen.name}: $key');
        visited.add(focus!);
      }
      expect(
        visited.length,
        greaterThanOrEqualTo(3),
        reason: '${screen.name}: the D-pad reaches several controls',
      );
      expect(tester.takeException(), isNull);
      await disposeApp(tester, host);
    }, variant: _android);
  }

  testWidgets('station card: thick focus ring, DPAD_CENTER starts playback', (
    tester,
  ) async {
    final host = await _open(tester);
    // Move down into the station list until a ring is drawn.
    for (var i = 0; i < 12 && _tvRing.evaluate().isEmpty; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(_tvRing, findsWidgets, reason: 'visible ring with TV thickness');
    await _press(tester, LogicalKeyboardKey.select);
    await settleApp(tester);
    expect(host.playback.state.isPlaying, isTrue);
    await disposeApp(tester, host);
  }, variant: _android);

  testWidgets('dialog: the focus moves into the dialog, not behind it', (
    tester,
  ) async {
    final host = await _open(tester);
    final context = tester.element(find.byType(Scaffold).first);
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(
          title: Text('Dialog'),
          actions: <Widget>[TextButton(onPressed: null, child: Text('Off'))],
          content: TextField(),
        ),
      ),
    );
    await settleApp(tester);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    final focus = FocusManager.instance.primaryFocus;
    expect(focus?.context, isNotNull);
    expect(
      find.ancestor(of: find.byType(TextField), matching: find.byType(Dialog)),
      findsOneWidget,
    );
    var inDialog = false;
    focus!.context!.visitAncestorElements((e) {
      if (e.widget is Dialog) inDialog = true;
      return !inDialog;
    });
    expect(inDialog, isTrue, reason: 'focus sits inside the dialog');
    await disposeApp(tester, host);
  }, variant: _android);

  testWidgets('lost focus: the first D-pad key brings it back', (tester) async {
    final host = await _open(tester);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
    await _press(tester, LogicalKeyboardKey.arrowDown);
    final focus = FocusManager.instance.primaryFocus;
    expect(focus, isNot(isA<FocusScopeNode>()));
    expect(focus?.context, isNotNull);
    await disposeApp(tester, host);
  }, variant: _android);

  for (final first in <LogicalKeyboardKey>[
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.arrowUp,
  ]) {
    testWidgets('header gear, ${first.keyLabel}: focus lands on a control', (
      tester,
    ) async {
      final host = await _open(tester);
      final gear = find.byIcon(FontAwesomeIcons.gear.data);
      Focus.of(tester.element(gear)).requestFocus();
      await tester.pump();
      final keys = <LogicalKeyboardKey>[
        first,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowUp,
      ];
      for (final key in keys) {
        await _press(tester, key);
        final focus = FocusManager.instance.primaryFocus!;
        // No invisible area node: every stop is a single control, far
        // smaller than the 380 x 540 player column.
        expect(
          focus.rect.height,
          lessThan(300),
          reason: '${key.keyLabel}: ${focus.toStringShort()} ${focus.rect}',
        );
      }
      await disposeApp(tester, host);
    }, variant: _android);
  }

  testWidgets('settings: the D-pad reaches the alarm row and its page', (
    tester,
  ) async {
    final host = await _open(tester);
    host.container.read(navigationProvider.notifier).go(AppScreen.settings);
    await settleApp(tester);
    final row = find.bySemanticsLabel('Wecker');
    bool onAlarmRow() {
      final focus = FocusManager.instance.primaryFocus?.context;
      if (focus == null) return false;
      var found = false;
      focus.visitAncestorElements((e) {
        found =
            e.widget is Semantics &&
            (e.widget as Semantics).properties.label == 'Wecker';
        return !found;
      });
      return found;
    }

    for (var i = 0; i < 40 && !onAlarmRow(); i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(onAlarmRow(), isTrue, reason: 'alarm row reachable');
    expect(row, findsWidgets);
    await _press(tester, LogicalKeyboardKey.select);
    await settleApp(tester);
    expect(find.byType(AlarmScreen), findsOneWidget);

    final visited = <FocusNode>{};
    for (var i = 0; i < 6; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
      final focus = FocusManager.instance.primaryFocus!;
      expect(focus, isNot(isA<FocusScopeNode>()), reason: 'step $i');
      visited.add(focus);
    }
    expect(visited.length, greaterThanOrEqualTo(2));
    await disposeApp(tester, host);
  }, variant: _android);

  testWidgets('TV: the focus ring shows without a key press', (tester) async {
    final host = await _open(tester);
    expect(FocusManager.instance.highlightMode, FocusHighlightMode.traditional);
    await disposeApp(tester, host);
    final phone = await _open(
      tester,
      platform: const PlatformInfo(
        isWeb: false,
        platform: TargetPlatform.android,
      ),
    );
    expect(
      FocusManager.instance.highlightStrategy,
      FocusHighlightStrategy.automatic,
    );
    await disposeApp(tester, phone);
  }, variant: _android);

  test('TV theme has a thicker ring and a stronger focus fill', () {
    final normal = buildLinefmTheme(Brightness.dark);
    final tv = buildLinefmTheme(Brightness.dark, television: true);
    expect(normal.extension<LinefmFocusStyle>()!.ringWidth, 2);
    expect(tv.extension<LinefmFocusStyle>()!.ringWidth, 4);
    expect(tv.focusColor.a, greaterThan(normal.focusColor.a));
  });
}
