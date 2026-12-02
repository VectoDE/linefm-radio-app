// Android TV: every control that the remote can focus must draw a visible
// ring. The test walks all focus stops of the main pages and the alarm page
// and checks for a ring: a button side or a ring decoration around the
// focused control.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/alarm/alarm_screen.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/ui/widgets/focus_ring.dart';
import 'package:material_ui/material_ui.dart';

import 'app_host.dart';
import 'shell_helpers.dart';

const PlatformInfo _tv = PlatformInfo(
  isWeb: false,
  platform: TargetPlatform.android,
  isTelevision: true,
);

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

/// Side of the Material button that owns the focused [element], or null.
BorderSide? _buttonSide(Element element) {
  ButtonStyleButton? button;
  Element? owner;
  if (element.widget is ButtonStyleButton) {
    button = element.widget as ButtonStyleButton;
    owner = element;
  } else {
    var steps = 0;
    element.visitAncestorElements((e) {
      if (e.widget is ButtonStyleButton) {
        button = e.widget as ButtonStyleButton;
        owner = e;
        return false;
      }
      return ++steps < 40;
    });
  }
  final b = button;
  final ctx = owner;
  if (b == null || ctx == null) return null;
  const states = <WidgetState>{WidgetState.focused};
  final theme = Theme.of(ctx);
  final themed = switch (b) {
    FilledButton() => theme.filledButtonTheme.style,
    OutlinedButton() => theme.outlinedButtonTheme.style,
    TextButton() => theme.textButtonTheme.style,
    ElevatedButton() => theme.elevatedButtonTheme.style,
    _ => theme.iconButtonTheme.style,
  };
  return b.style?.side?.resolve(states) ?? themed?.side?.resolve(states);
}

/// A ring decoration (focus ring with TV width, rail marker) around [rect].
bool _decorationRingAround(Rect rect) {
  final rings = find.byWidgetPredicate((w) {
    if (w.key == const ValueKey<String>('rail-focus-ring')) return true;
    if (w is! DecoratedBox) return false;
    final d = w.decoration;
    if (d is! BoxDecoration) return false;
    final border = d.border;
    return border is Border &&
        border.top.width >= LinefmFocusStyle.televisionRingWidth;
  });
  for (final e in rings.evaluate()) {
    final box = e.renderObject;
    if (box is! RenderBox || !box.hasSize || !box.attached) continue;
    final r = box.localToGlobal(Offset.zero) & box.size;
    if (r.inflate(8).overlaps(rect)) return true;
  }
  return false;
}

Future<List<String>> _walk(WidgetTester tester, String page) async {
  final missing = <String>[];
  final seen = <FocusNode>{};
  final background = Theme.of(tester.element(find.byType(Scaffold).last))
      .scaffoldBackgroundColor;
  for (var i = 0; i < 80; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump(const Duration(milliseconds: 50));
    final focus = FocusManager.instance.primaryFocus;
    final context = focus?.context;
    if (focus == null || context == null || focus is FocusScopeNode) continue;
    if (!seen.add(focus)) break;
    final side = _buttonSide(context as Element);
    final ok = side != null && side.style != BorderStyle.none
        ? side.width >= LinefmFocusStyle.televisionRingWidth &&
              _contrast(side.color, background) >= 3
        : _decorationRingAround(focus.rect);
    if (!ok) {
      final what = side == null
          ? 'no ring'
          : 'ring ${side.width} ${side.color}';
      missing.add('$page: ${context.widget.runtimeType} ${focus.rect} $what');
    }
  }
  return missing;
}

void main() {
  final android = TargetPlatformVariant.only(TargetPlatform.android);

  testWidgets('every focus stop of the main pages draws a TV ring', (
    tester,
  ) async {
    useSize(tester, 960, 540);
    final host = AppHost(settings: noAutoplay, platform: _tv);
    await pumpApp(tester, host);
    final missing = <String>[];
    for (final screen in <AppScreen>[
      AppScreen.stations,
      AppScreen.history,
      AppScreen.favorites,
      AppScreen.settings,
    ]) {
      host.container.read(navigationProvider.notifier).go(screen);
      await settleApp(tester);
      missing.addAll(await _walk(tester, screen.name));
    }
    expect(missing, isEmpty, reason: missing.join('\n'));
    await disposeApp(tester, host);
  }, variant: android);

  testWidgets('every focus stop of the alarm page draws a TV ring', (
    tester,
  ) async {
    useSize(tester, 960, 540);
    final host = AppHost(settings: noAutoplay, platform: _tv);
    await pumpApp(tester, host);
    unawaited(openAlarm(tester.element(find.byType(Scaffold).first)));
    await settleApp(tester);
    expect(find.byType(AlarmScreen), findsOneWidget);
    final missing = await _walk(tester, 'alarm');
    expect(missing, isEmpty, reason: missing.join('\n'));
    await disposeApp(tester, host);
  }, variant: android);
}
