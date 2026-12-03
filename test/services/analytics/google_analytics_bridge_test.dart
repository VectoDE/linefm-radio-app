import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/analytics/google_analytics.dart';
import 'package:linefm_radio/services/analytics/google_analytics_bridge.dart';

void main() {
  test('outside the browser the factory hands out the no-op bridge', () {
    expect(createGoogleAnalyticsBridge(), isA<NoopGoogleAnalyticsBridge>());
  });

  test('the no-op bridge never has a decision and ignores every call', () {
    const bridge = NoopGoogleAnalyticsBridge();
    expect(bridge.decision, isNull);

    bridge
      ..configure(gtmId: 'GTM-TEST', ga4Id: 'G-TEST')
      ..grant();
    expect(bridge.decision, isNull);

    bridge
      ..deny()
      ..reset();
    expect(bridge.decision, isNull);
  });
}
