import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/theme.dart';
import 'package:linefm_setup/src/title_bar.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late List<String> calls;
  const colors = SetupColors.dark;

  Future<void> pumpBar(WidgetTester tester, {ThemeData? theme}) async {
    calls = [];
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? buildTheme(Brightness.dark),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SetupTitleBar(
              title: 'LINEFM Radio Setup',
              minimizeLabel: 'Minimise',
              closeLabel: 'Close',
              onDragStart: () => calls.add('drag'),
              onMinimize: () => calls.add('minimize'),
              onClose: () => calls.add('close'),
            ),
          ),
        ),
      ),
    );
  }

  Finder button(String label) => find.byWidgetPredicate(
    (w) => w is SetupCaptionButton && w.label == label,
  );

  /// Background color of a caption button.
  Color? backgroundOf(WidgetTester tester, String label) {
    final box = find.descendant(
      of: button(label),
      matching: find.byType(ColoredBox),
    );
    return tester.widget<ColoredBox>(box.last).color;
  }

  testWidgets('shows the title and sizes like Windows 11', (tester) async {
    await pumpBar(tester);
    expect(find.text('LINEFM Radio Setup'), findsOneWidget);
    expect(
      tester.getSize(find.byType(SetupTitleBar)).height,
      SetupTitleBarMetrics.height,
    );
    expect(
      tester.getSize(button('Close')).width,
      SetupTitleBarMetrics.buttonWidth,
    );
  });

  testWidgets('tapping the buttons reports minimize and close', (tester) async {
    await pumpBar(tester);
    await tester.tap(button('Minimise'));
    await tester.tap(button('Close'));
    expect(calls, ['minimize', 'close']);
  });

  testWidgets('the bar moves the window with the primary button only', (
    tester,
  ) async {
    await pumpBar(tester);
    final spot =
        tester.getTopLeft(find.text('LINEFM Radio Setup')) + const Offset(4, 4);
    final primary = await tester.startGesture(spot);
    await primary.up();
    expect(calls, ['drag']);
    final secondary = await tester.startGesture(
      spot,
      buttons: kSecondaryMouseButton,
    );
    await secondary.up();
    expect(calls, ['drag'], reason: 'right button does not drag');
  });

  testWidgets('screen readers get the title and tappable buttons', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpBar(tester);
    expect(find.bySemanticsLabel('LINEFM Radio Setup'), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel('Close'));
    expect(node.label, 'Close');
    tester.semantics.tap(find.semantics.byLabel('Close'));
    expect(calls, ['close']);
    handle.dispose();
  });

  group('states of a caption button', () {
    Future<TestGesture> mouse(WidgetTester tester) async {
      final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await g.addPointer(location: const Offset(700, 300));
      addTearDown(g.removePointer);
      return g;
    }

    testWidgets('normal, hover and pressed on the minimize button', (
      tester,
    ) async {
      await pumpBar(tester);
      final g = await mouse(tester);
      expect(backgroundOf(tester, 'Minimise'), const Color(0x00000000));
      await g.moveTo(tester.getCenter(button('Minimise')));
      await tester.pump();
      expect(
        backgroundOf(tester, 'Minimise'),
        colors.text.withValues(alpha: 0.08),
      );
      await g.down(tester.getCenter(button('Minimise')));
      await tester.pump();
      expect(
        backgroundOf(tester, 'Minimise'),
        colors.text.withValues(alpha: 0.12),
      );
      await g.up();
      await tester.pump();
      expect(
        backgroundOf(tester, 'Minimise'),
        colors.text.withValues(alpha: 0.08),
      );
      await g.moveTo(const Offset(700, 300));
      await tester.pump();
      expect(backgroundOf(tester, 'Minimise'), const Color(0x00000000));
    });

    testWidgets('close turns red on hover and darker when pressed', (
      tester,
    ) async {
      await pumpBar(tester);
      final g = await mouse(tester);
      await g.moveTo(tester.getCenter(button('Close')));
      await tester.pump();
      expect(backgroundOf(tester, 'Close'), SetupTitleBarMetrics.closeHover);
      await g.down(tester.getCenter(button('Close')));
      await tester.pump();
      expect(backgroundOf(tester, 'Close'), SetupTitleBarMetrics.closePressed);
      await g.up();
      await tester.pump();
      expect(backgroundOf(tester, 'Close'), SetupTitleBarMetrics.closeHover);
      expect(calls, ['close']);
    });

    testWidgets('a cancelled press leaves no press', (tester) async {
      await pumpBar(tester);
      final g = await mouse(tester);
      await g.moveTo(tester.getCenter(button('Minimise')));
      await g.down(tester.getCenter(button('Minimise')));
      await tester.pump();
      expect(
        backgroundOf(tester, 'Minimise'),
        colors.text.withValues(alpha: 0.12),
      );
      await g.cancel();
      await tester.pump();
      expect(
        backgroundOf(tester, 'Minimise'),
        colors.text.withValues(alpha: 0.08),
      );
    });

    testWidgets('a right click leaves no press', (tester) async {
      await pumpBar(tester);
      final right = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await right.addPointer(location: tester.getCenter(button('Minimise')));
      addTearDown(right.removePointer);
      await right.down(tester.getCenter(button('Minimise')));
      await tester.pump();
      expect(
        backgroundOf(tester, 'Minimise'),
        colors.text.withValues(alpha: 0.08),
      );
      await right.up();
    });

    testWidgets('keyboard focus shows a ring and Enter presses', (
      tester,
    ) async {
      await pumpBar(tester);
      DecoratedBox ring(String label) => tester.widget<DecoratedBox>(
        find
            .descendant(of: button(label), matching: find.byType(DecoratedBox))
            .first,
      );
      expect((ring('Minimise').decoration as BoxDecoration).border, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final border = (ring('Minimise').decoration as BoxDecoration).border;
      expect(border, isNotNull);
      expect((border! as Border).top.color, colors.accent);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(calls, ['minimize']);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(calls, ['minimize', 'close']);
    });
  });

  group('glyphs', () {
    RenderObject paintOf(WidgetTester tester, String label) =>
        tester.renderObject(
          find.descendant(
            of: button(label),
            matching: find.byType(CustomPaint),
          ),
        );

    testWidgets('close is a cross, minimize a single line', (tester) async {
      await pumpBar(tester);
      expect(paintOf(tester, 'Close'), paintsExactlyCountTimes(#drawLine, 2));
      expect(
        paintOf(tester, 'Minimise'),
        paintsExactlyCountTimes(#drawLine, 1),
      );
    });

    testWidgets('line width follows the pixel density', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpBar(tester);
      expect(paintOf(tester, 'Close'), paints..line(strokeWidth: 1));
      tester.view.devicePixelRatio = 2;
      await tester.pump();
      expect(
        paintOf(tester, 'Close'),
        paints..line(strokeWidth: 1),
        reason: '2 device pixels = 1 logical pixel',
      );
      tester.view.devicePixelRatio = 8;
      await tester.pump();
      expect(
        paintOf(tester, 'Close'),
        paints..line(strokeWidth: 0.5),
        reason: 'capped at 4 device pixels',
      );
    });

    testWidgets('the glyph repaints when the button changes', (tester) async {
      Widget bar({required bool close, Color color = Colors.black}) =>
          MaterialApp(
            theme: buildTheme(Brightness.dark)
                .copyWith(extensions: [colors.copyWith(text: color)]),
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SetupCaptionButton(
                  close: close,
                  label: 'x',
                  onPressed: () {},
                ),
              ),
            ),
          );
      await tester.pumpWidget(bar(close: false));
      expect(
        tester.renderObject(find.byType(CustomPaint).last),
        paintsExactlyCountTimes(#drawLine, 1),
      );
      await tester.pumpWidget(bar(close: false, color: Colors.red));
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.renderObject(find.byType(CustomPaint).last),
        paints..line(color: Colors.red),
      );
      await tester.pumpWidget(bar(close: true, color: Colors.red));
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.renderObject(find.byType(CustomPaint).last),
        paintsExactlyCountTimes(#drawLine, 2),
      );
    });
  });
}
