import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/tv_focus.dart';
import 'package:linefm_radio/platform/television_focus.dart';
import 'package:material_ui/material_ui.dart';

KeyDownEvent _down(LogicalKeyboardKey key) => KeyDownEvent(
  physicalKey: PhysicalKeyboardKey.keyA,
  logicalKey: key,
  timeStamp: Duration.zero,
);

/// Two traversal groups with two buttons each, stacked vertically.
Widget _groups(List<FocusNode> nodes, {bool grouped = true}) {
  Widget column(int from) => Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (var i = from; i < from + 2; i++)
        Focus(
          focusNode: nodes[i],
          child: const SizedBox(width: 40, height: 40),
        ),
    ],
  );
  final children = <Widget>[column(0), column(2)];
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Column(
      children: <Widget>[
        for (final c in children)
          grouped
              ? FocusTraversalGroup(
                  policy: WidgetOrderTraversalPolicy(),
                  child: c,
                )
              : c,
      ],
    ),
  );
}

void main() {
  group('recoverTvFocus', () {
    testWidgets('ignores key ups and other keys', (tester) async {
      final shell = FocusNode();
      addTearDown(shell.dispose);
      await tester.pumpWidget(Focus(focusNode: shell, child: const SizedBox()));
      expect(
        recoverTvFocus(
          const KeyUpEvent(
            physicalKey: PhysicalKeyboardKey.arrowUp,
            logicalKey: LogicalKeyboardKey.arrowUp,
            timeStamp: Duration.zero,
          ),
          shell,
        ),
        isFalse,
      );
      expect(recoverTvFocus(_down(LogicalKeyboardKey.keyQ), shell), isFalse);
      await tester.pump();
      expect(shell.hasFocus, isFalse);
    });

    testWidgets('lost focus goes back to the shell on D-pad or select', (
      tester,
    ) async {
      final shell = FocusNode();
      addTearDown(shell.dispose);
      await tester.pumpWidget(Focus(focusNode: shell, child: const SizedBox()));
      expect(recoverTvFocus(_down(LogicalKeyboardKey.select), shell), isFalse);
      await tester.pump();
      expect(shell.hasFocus, isTrue);
    });

    testWidgets('an existing focus stays where it is', (tester) async {
      final shell = FocusNode();
      final other = FocusNode();
      addTearDown(shell.dispose);
      addTearDown(other.dispose);
      await tester.pumpWidget(
        Column(
          children: <Widget>[
            Focus(focusNode: shell, child: const SizedBox()),
            Focus(focusNode: other, child: const SizedBox()),
          ],
        ),
      );
      other.requestFocus();
      await tester.pump();
      recoverTvFocus(_down(LogicalKeyboardKey.arrowDown), shell);
      await tester.pump();
      expect(other.hasFocus, isTrue);
      expect(shell.hasFocus, isFalse);
    });
  });

  group('moveFocusWithinArea', () {
    late List<FocusNode> nodes;

    setUp(() => nodes = List<FocusNode>.generate(4, (i) => FocusNode()));
    tearDown(() {
      for (final n in nodes) {
        n.dispose();
      }
    });

    testWidgets('nothing focused: false', (tester) async {
      await tester.pumpWidget(_groups(nodes));
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(moveFocusWithinArea(down: true), isFalse);
    });

    testWidgets('inside the area the geometry decides', (tester) async {
      await tester.pumpWidget(_groups(nodes));
      nodes[0].requestFocus();
      await tester.pump();
      expect(moveFocusWithinArea(down: true), isTrue);
      await tester.pump();
      expect(nodes[1].hasFocus, isTrue);
    });

    testWidgets('leaving the area continues in Tab order', (tester) async {
      await tester.pumpWidget(_groups(nodes));
      nodes[1].requestFocus();
      await tester.pump();
      final d = moveFocusWithinArea(down: true);
      await tester.pump();
      final f1 = nodes.indexWhere((n) => n.hasPrimaryFocus);
      final u = moveFocusWithinArea(down: false);
      await tester.pump();
      final f2 = nodes.indexWhere((n) => n.hasPrimaryFocus);
      expect((d, f1, u, f2), (true, 2, true, 1));
    });

    testWidgets('no target in that direction: false', (tester) async {
      await tester.pumpWidget(_groups(nodes));
      nodes[0].requestFocus();
      await tester.pump();
      expect(moveFocusWithinArea(down: false), isFalse);
      expect(nodes[0].hasFocus, isTrue);
    });
  });

  group('TelevisionModalFocus', () {
    Future<GlobalKey<NavigatorState>> pump(WidgetTester tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          navigatorObservers: <NavigatorObserver>[TelevisionModalFocus()],
          home: const Scaffold(body: Text('home')),
        ),
      );
      return key;
    }

    testWidgets('a dialog gets the focus on its first control', (tester) async {
      final nav = await pump(tester);
      final button = FocusNode();
      addTearDown(button.dispose);
      showDialog<void>(
        context: nav.currentContext!,
        builder: (_) => Dialog(
          child: TextButton(
            focusNode: button,
            onPressed: () {},
            child: const Text('ok'),
          ),
        ),
      ).ignore();
      await tester.pumpAndSettle();
      expect(button.hasFocus, isTrue);
    });

    testWidgets('full pages are left alone', (tester) async {
      final nav = await pump(tester);
      final button = FocusNode();
      addTearDown(button.dispose);
      nav.currentState!
          .push(
            MaterialPageRoute<void>(
              builder: (_) => TextButton(
                focusNode: button,
                onPressed: () {},
                child: const Text('page'),
              ),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      expect(button.hasFocus, isFalse);
    });

    testWidgets('a dialog closed in the same frame is skipped', (tester) async {
      final nav = await pump(tester);
      showDialog<void>(
        context: nav.currentContext!,
        builder: (_) => const Dialog(child: Text('gone')),
      ).ignore();
      // Replaced before the post-frame callback: no longer current.
      showDialog<void>(
        context: nav.currentContext!,
        builder: (_) => const Dialog(child: Text('top')),
      ).ignore();
      await tester.pumpAndSettle();
      expect(find.text('top'), findsOneWidget);
    });

    test('the first route (no previous route) is skipped', () {
      final route = RawDialogRoute<void>(
        pageBuilder: (_, _, _) => const SizedBox(),
      );
      // No previous route: returns before scheduling anything.
      TelevisionModalFocus().didPush(route, null);
    });
  });
}
