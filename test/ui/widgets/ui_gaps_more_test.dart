import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:linefm_radio/ui/widgets/marquee_text.dart';
import 'package:linefm_radio/ui/widgets/quiet_tooltip.dart';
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
