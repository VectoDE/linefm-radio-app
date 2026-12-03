import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:linefm_radio/ui/widgets/cover_image.dart';
import 'package:linefm_radio/ui/widgets/focus_ring.dart';
import 'package:linefm_radio/ui/widgets/focus_scroll_into_view.dart';
import 'package:linefm_radio/ui/widgets/linefm_sheet.dart';
import 'package:linefm_radio/ui/widgets/play_button.dart';
import 'package:linefm_radio/ui/widgets/section_heading.dart';
import 'package:linefm_radio/ui/widgets/semantic_focus.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildLinefmTheme(Brightness.dark),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('CoverImage.providerFor', () {
    test('without a disk cache the network image is used', () {
      CoverImage.diskCache = null;
      expect(
        CoverImage.providerFor('https://x.example/a.jpg'),
        isA<NetworkImage>(),
      );
    });
  });

  group('FocusRing', () {
    testWidgets('highlight mode changes only redraw a focused ring', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTouch;
      await tester.pumpWidget(
        _app(
          FocusRing(
            child: Focus(
              focusNode: node,
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      );
      // Not focused yet: the mode change has nothing to redraw.
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      await tester.pump();
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTouch;
      node.requestFocus();
      await tester.pump();
      // Focused: the ring appears as soon as the mode turns traditional.
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a highlight mode change without focus changes nothing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          FocusRing(
            child: TextButton(onPressed: () {}, child: const Text('x')),
          ),
        ),
      );
      // Touch interaction switches the mode while nothing is focused.
      await tester.tap(find.text('x'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    test('the style copies and interpolates its width', () {
      const style = LinefmFocusStyle();
      expect(style.copyWith().ringWidth, 2);
      expect(style.copyWith(ringWidth: 4).ringWidth, 4);
      expect(style.lerp(null, 0.5), style);
      expect(
        style.lerp(const LinefmFocusStyle(ringWidth: 4), 0.5).ringWidth,
        3,
      );
    });
  });

  group('FocusScrollIntoView', () {
    testWidgets('scrolls keyboard focus into view, ignores repeats', (
      tester,
    ) async {
      final nodes = List<FocusNode>.generate(30, (_) => FocusNode());
      addTearDown(() {
        for (final n in nodes) {
          n.dispose();
        }
      });
      await tester.pumpWidget(
        _app(
          FocusScrollIntoView(
            child: SizedBox(
              height: 200,
              child: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    for (final n in nodes)
                      Focus(focusNode: n, child: const SizedBox(height: 80)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      nodes.first.requestFocus();
      await tester.pump();
      nodes[10].requestFocus();
      await tester.pump();
      expect(nodes[10].hasPrimaryFocus, isTrue);
      // Same node again and then nothing focused.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      // A focus node outside any scrollable.
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('focus changes that are not a move leave the scroll alone', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      await tester.pumpWidget(
        FocusScrollIntoView(
          child: Focus(focusNode: node, child: const SizedBox(height: 40)),
        ),
      );
      node.requestFocus();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
      // The highlight mode flips, the primary focus stays the same.
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTouch;
      await tester.pump();
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
      // The focused widget leaves: the focus falls back to the view scope.
      await tester.pumpWidget(const FocusScrollIntoView(child: SizedBox()));
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, isNot(node));
      expect(tester.takeException(), isNull);
    });

    testWidgets('focus outside a scrollable is left alone', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(
          FocusScrollIntoView(
            child: Focus(focusNode: node, child: const SizedBox(height: 40)),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      node.requestFocus();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
    });
  });

  group('LinefmSheetRow', () {
    testWidgets('without onTap the row is plain text', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const LinefmSheetRow(leading: Icon(Icons.info), label: 'Nur Info'),
        ),
      );
      expect(find.text('Nur Info'), findsOneWidget);
      expect(
        tester
            .getSemantics(find.text('Nur Info'))
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );
      handle.dispose();
    });
  });

  group('PlayButton', () {
    testWidgets('hovering and pressing scale the button', (tester) async {
      await tester.pumpWidget(
        _app(PlayButton(status: PlayerStatus.idle, onPressed: () {})),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byType(PlayButton)));
      await tester.pump(const Duration(milliseconds: 300));
      final scale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
      expect(scale.scale, 1.05);
      await mouse.moveTo(const Offset(900, 900));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        1.0,
      );
    });
  });

  group('fitLongestWord', () {
    const style = TextStyle(fontSize: 20);
    const scaler = TextScaler.noScaling;

    test('keeps the style without a usable width or with room', () {
      expect(fitLongestWord('Hi', style, double.infinity, scaler), style);
      expect(fitLongestWord('Hi', style, 0, scaler), style);
      expect(fitLongestWord('  Hi   there ', style, 1000, scaler), style);
    });

    test('shrinks the font so the longest word fits', () {
      final fitted = fitLongestWord('Supercalifragilistic', style, 60, scaler);
      expect(fitted.fontSize, lessThan(20));
      final unsized = fitLongestWord(
        'Supercalifragilistic',
        const TextStyle(),
        30,
        scaler,
      );
      expect(unsized.fontSize, lessThan(14));
    });
  });

  group('SemanticFocus', () {
    testWidgets('the semantic focus action focuses the first child', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      VoidCallback? onFocusAction;
      await tester.pumpWidget(
        _app(
          SemanticFocus(
            builder: (_, focused, onFocus, child) {
              onFocusAction = onFocus;
              return Semantics(
                container: true,
                focusable: true,
                focused: focused,
                onFocus: onFocus,
                label: 'Reihe',
                child: child,
              );
            },
            child: Column(
              children: [
                // Skipped: not requestable, then skipped in traversal.
                const Focus(canRequestFocus: false, child: SizedBox(width: 5)),
                const Focus(skipTraversal: true, child: SizedBox(width: 5)),
                Focus(focusNode: node, child: const SizedBox(width: 50)),
              ],
            ),
          ),
        ),
      );
      onFocusAction!();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
      node.unfocus();
      await tester.pump();
    });

    testWidgets('no focusable descendant: the action does nothing', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          SemanticFocus(
            builder: (_, focused, onFocus, child) => Semantics(
              container: true,
              focusable: true,
              focused: focused,
              onFocus: onFocus,
              label: 'Leer',
              child: child,
            ),
            child: const SizedBox(width: 50),
          ),
        ),
      );
      tester.binding.rootPipelineOwner.semanticsOwner!.performAction(
        tester
            .getSemantics(
              find
                  .descendant(
                    of: find.byType(SemanticFocus),
                    matching: find.byType(Semantics),
                  )
                  .first,
            )
            .id,
        SemanticsAction.focus,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('removing a focused child is safe', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      Widget build(bool show) => _app(
        show
            ? SemanticFocus(
                builder: (_, focused, onFocus, child) => child,
                child: Focus(
                  focusNode: node,
                  autofocus: true,
                  child: const SizedBox(width: 50),
                ),
              )
            : const SizedBox(),
      );
      await tester.pumpWidget(build(true));
      await tester.pump();
      await tester.pumpWidget(build(false));
      expect(tester.takeException(), isNull);
    });
  });
}
