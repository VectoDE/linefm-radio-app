import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/platform/desktop/title_bar.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';

import 'title_bar_helpers.dart';

void main() {
  test('no own bar takes no height', () {
    expect(TitleBarMetrics.heightFor(CaptionStyle.none), 0);
  });

  testWidgets('a cancelled press resets the pressed colour', (tester) async {
    final caption = FakeCaption(CaptionStyle.buttons);
    await tester.pumpWidget(buildBar(caption));
    final idle = buttonBackground(tester, CaptionButtonKind.minimize);

    final gesture = await tester.startGesture(
      tester.getCenter(button(CaptionButtonKind.minimize)),
    );
    await tester.pump();
    expect(buttonBackground(tester, CaptionButtonKind.minimize), isNot(idle));

    await gesture.cancel();
    await tester.pump();
    await gesture.removePointer();
    await tester.pump();
    expect(buttonBackground(tester, CaptionButtonKind.minimize), idle);
    expect(caption.calls, isEmpty);
  });
}
