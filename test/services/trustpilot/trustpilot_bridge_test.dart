import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_bridge.dart';

void main() {
  test('outside the browser the factory hands out the no-op bridge', () {
    expect(createTrustpilotBridge(), isA<NoopTrustpilotBridge>());
  });

  test('the no-op bridge never has a decision and ignores every call', () {
    const bridge = NoopTrustpilotBridge();
    expect(bridge.decision, isNull);

    bridge.grant();
    expect(bridge.decision, isNull);

    bridge
      ..deny()
      ..reset();
    expect(bridge.decision, isNull);
  });

  testWidgets('the no-op bridge builds an empty box', (tester) async {
    const bridge = NoopTrustpilotBridge();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: bridge.buildBox(
          businessUnitId: 'unit',
          templateId: 'template',
          profileUrl: 'https://example.invalid/profile',
          locale: 'de-DE',
          dark: false,
        ),
      ),
    );

    final box = tester.widget<SizedBox>(find.byType(SizedBox));
    expect(box.width, 0);
    expect(box.height, 0);
  });
}
