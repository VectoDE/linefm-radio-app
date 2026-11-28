import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:material_ui/material_ui.dart';

import 'app_host.dart';

final _rail = find.byKey(const ValueKey<String>('shell-rail'));
final _ring = find.descendant(
  of: _rail,
  matching: find.byKey(const ValueKey<String>('rail-focus-ring')),
);

void main() {
  testWidgets('rail: keyboard focus draws a ring apart from the selection', (
    tester,
  ) async {
    useSize(tester, 1280, 800);
    final host = AppHost(settings: const AppSettings(autoplay: false));
    await pumpApp(tester, host);
    expect(_ring, findsNothing);

    // Tab 1 lands on the already selected destination: the ring must show.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_ring, findsOneWidget);
    final first = tester.getCenter(_ring);

    // Tab 2 moves the ring; the selection pill stays where it was.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_ring, findsOneWidget);
    expect(tester.getCenter(_ring).dy, greaterThan(first.dy));

    expect(tester.takeException(), isNull);
    await disposeApp(tester, host);
  });
}
