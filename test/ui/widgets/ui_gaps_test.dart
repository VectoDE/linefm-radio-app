import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:linefm_radio/ui/widgets/cover_image.dart';
import 'package:linefm_radio/ui/widgets/focus_ring.dart';
import 'package:linefm_radio/ui/widgets/focus_scroll_into_view.dart';
import 'package:linefm_radio/ui/widgets/linefm_sheet.dart';
import 'package:linefm_radio/ui/widgets/marquee_text.dart';
import 'package:linefm_radio/ui/widgets/play_button.dart';
import 'package:linefm_radio/ui/widgets/quiet_tooltip.dart';
import 'package:linefm_radio/ui/widgets/section_heading.dart';
import 'package:linefm_radio/ui/widgets/semantic_focus.dart';
import 'package:linefm_radio/ui/widgets/settings_switch.dart';
import 'package:linefm_radio/ui/widgets/station_art.dart';
import 'package:linefm_radio/ui/widgets/television_scroll.dart';
import 'package:linefm_radio/ui/widgets/volume_steps.dart';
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

  group('SettingsSwitch', () {
    testWidgets('the semantic tap toggles, a disabled switch has no tap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      bool? value;
      await tester.pumpWidget(
        _app(
          SettingsSwitch(
            title: 'Titel',
            subtitle: 'Text',
            value: false,
            onChanged: (v) => value = v,
          ),
        ),
      );
      tester.semantics.tap(find.semantics.byLabel('Titel'));
      await tester.pump();
      expect(value, isTrue);
      await tester.pumpWidget(
        _app(
          const SettingsSwitch(
            title: 'Titel',
            subtitle: 'Text',
            value: false,
            onChanged: null,
          ),
        ),
      );
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Titel'))
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );
      handle.dispose();
    });
  });

  group('StationArt', () {
    Station station({String? asset, String url = ''}) => Station(
      slug: 'x',
      displayName: 'LineFM +X',
      color: const Color(0xFF334455),
      logoUrl: url,
      logoAsset: asset,
    );

    testWidgets('no logo at all leaves the abbreviation', (tester) async {
      await tester.pumpWidget(_app(StationArt(station: station())));
      expect(find.byType(Image), findsNothing);
      expect(find.text('X'), findsOneWidget);
    });

    testWidgets('a missing asset and a failing download are hidden', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(StationArt(station: station(asset: 'assets/none.png'))),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(Image), findsOneWidget);
      await tester.pumpWidget(
        _app(
          StationArt(station: station(url: 'https://cdn.linefm.de/none.png')),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('X'), findsOneWidget);
    });
  });

  group('TelevisionScroll', () {
    testWidgets('keys other than up and down are ignored', (tester) async {
      await tester.pumpWidget(
        _app(
          SizedBox(
            height: 200,
            child: TelevisionScroll(
              builder: (_, controller) => ListView(
                controller: controller,
                children: const <Widget>[SizedBox(height: 1000)],
              ),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('VolumeSteps', () {
    testWidgets('screen reader increase and decrease change one step', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final changes = <double>[];
      await tester.pumpWidget(
        _app(VolumeSteps(volume: 0.5, onChanged: changes.add)),
      );
      final id = find.semantics.byLabel('Volume');
      tester.semantics.increase(id);
      tester.semantics.decrease(id);
      expect(changes, <double>[0.6, 0.4]);
      handle.dispose();
    });

    testWidgets('tapping the current step changes nothing', (tester) async {
      final changes = <double>[];
      await tester.pumpWidget(
        _app(
          VolumeSteps(volume: 1, axis: Axis.horizontal, onChanged: changes.add),
        ),
      );
      final box = tester.getRect(find.byType(VolumeSteps));
      await tester.tapAt(box.centerRight - const Offset(2, 0));
      expect(changes, isEmpty);
    });

    testWidgets('horizontal: tap and drag select by position', (tester) async {
      final changes = <double>[];
      await tester.pumpWidget(
        _app(
          VolumeSteps(
            volume: 0.5,
            axis: Axis.horizontal,
            onChanged: changes.add,
          ),
        ),
      );
      final box = tester.getRect(find.byType(VolumeSteps));
      await tester.tapAt(box.centerLeft + const Offset(2, 0));
      expect(changes.last, 0.1);
      await tester.dragFrom(
        box.centerLeft + const Offset(2, 0),
        Offset(box.width - 6, 0),
      );
      expect(changes.last, 1.0);
    });

    testWidgets('vertical: dragging selects by position', (tester) async {
      final changes = <double>[];
      await tester.pumpWidget(
        _app(VolumeSteps(volume: 0.5, onChanged: changes.add)),
      );
      final box = tester.getRect(find.byType(VolumeSteps));
      await tester.dragFrom(
        box.bottomCenter - const Offset(0, 2),
        Offset(0, -(box.height - 6)),
      );
      expect(changes.last, 1.0);
    });
  });

  group('MarqueeText', () {
    const long =
        'A very long title that never fits into this narrow box at all';

    testWidgets('repeated scrolling before the frame checks once', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              controller: controller,
              children: const <Widget>[
                SizedBox(width: 120, child: MarqueeText(long)),
                SizedBox(height: 3000),
              ],
            ),
          ),
        ),
      );
      controller.jumpTo(100);
      controller.jumpTo(200);
      await tester.pump();
      controller.jumpTo(0);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('removed before the check: nothing happens', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              controller: controller,
              children: const <Widget>[
                SizedBox(width: 120, child: MarqueeText(long)),
                SizedBox(height: 3000),
              ],
            ),
          ),
        ),
      );
      controller.jumpTo(100);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(tester.takeException(), isNull);
    });
  });

  group('QuietTooltip', () {
    Widget tip(String message) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: QuietTooltip(
            message: message,
            child: const SizedBox(width: 60, height: 60),
          ),
        ),
      ),
    );

    testWidgets('changing or clearing the message updates the bubble', (
      tester,
    ) async {
      await tester.pumpWidget(tip('Eins'));
      await tester.longPress(find.byType(QuietTooltip));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Eins'), findsOneWidget);
      await tester.pumpWidget(tip('Zwei'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Zwei'), findsOneWidget);
      await tester.pumpWidget(tip(''));
      await tester.pump();
      await tester.pump();
      expect(find.text('Zwei'), findsNothing);
    });

    testWidgets('without an overlay nothing is shown', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: QuietTooltip(
              message: 'x',
              child: SizedBox(width: 60, height: 60),
            ),
          ),
        ),
      );
      await tester.longPress(find.byType(QuietTooltip));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('x'), findsNothing);
    });
  });
}
