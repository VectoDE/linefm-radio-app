import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/ui/widgets/television_scroll.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('up and down scroll the page, the edges pass the key on', (
    tester,
  ) async {
    ScrollController? controller;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TelevisionScroll(
            builder: (_, c) {
              controller = c;
              return ListView(
                controller: c,
                children: List<Widget>.generate(
                  40,
                  (i) => SizedBox(height: 100, child: Text('row $i')),
                ),
              );
            },
          ),
        ),
      ),
    );
    FocusManager.instance.rootScope.descendants.first.requestFocus();
    await tester.pump();
    // The page node takes the focus when the D-pad reaches it.
    final node = Focus.of(tester.element(find.byType(ListView)));
    node.requestFocus();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(controller!.offset, TelevisionScroll.step);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(controller!.offset, 0);

    // At the top edge the key is not consumed.
    final handled = node.onKeyEvent!(
      node,
      const KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.arrowUp,
        logicalKey: LogicalKeyboardKey.arrowUp,
        timeStamp: Duration.zero,
      ),
    );
    expect(handled, KeyEventResult.ignored);
  });
}
