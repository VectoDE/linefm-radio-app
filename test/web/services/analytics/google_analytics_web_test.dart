@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:linefm_radio/services/analytics/google_analytics_bridge.dart';
import 'package:linefm_radio/services/analytics/google_analytics_web.dart';
import 'package:test/test.dart';

import '../../support/js_support.dart';

/// A stand-in for `window.linefmAnalytics` (web/analytics.js) that records
/// every call.
class _FakeAnalytics {
  _FakeAnalytics() {
    api['state'] = (() => stateValue.toJS).toJS;
    api['configure'] = ((JSString gtm, JSString ga4) {
      calls.add('configure:${gtm.toDart}:${ga4.toDart}');
      return true.toJS;
    }).toJS;
    api['grant'] = (() => calls.add('grant')).toJS;
    api['deny'] = (() => calls.add('deny')).toJS;
    api['reset'] = (() => calls.add('reset')).toJS;
  }

  final JSObject api = JSObject();
  final List<String> calls = <String>[];
  String stateValue = 'undecided';
}

void main() {
  final restores = <void Function()>[];

  _FakeAnalytics install() {
    final fake = _FakeAnalytics();
    restores.add(overrideProperty(globalObject, 'linefmAnalytics', fake.api));
    return fake;
  }

  tearDown(() {
    for (final restore in restores.reversed) {
      restore();
    }
    restores.clear();
  });

  test('page without analytics.js gets the no-op bridge', () {
    final bridge = createGoogleAnalyticsBridge();

    expect(bridge, isA<NoopGoogleAnalyticsBridge>());
    expect(bridge.decision, isNull);
  });

  test('page with analytics.js gets the web bridge', () {
    install();
    expect(
      createGoogleAnalyticsBridge(),
      isNot(isA<NoopGoogleAnalyticsBridge>()),
    );
  });

  test('decision maps the stored state', () {
    final fake = install();
    final bridge = createGoogleAnalyticsBridge();

    fake.stateValue = 'granted';
    expect(bridge.decision, isTrue);
    fake.stateValue = 'denied';
    expect(bridge.decision, isFalse);
    fake.stateValue = 'undecided';
    expect(bridge.decision, isNull);
    fake.stateValue = 'something else';
    expect(bridge.decision, isNull);
  });

  test('forwards configure, grant, deny and reset to the page', () {
    final fake = install();
    final bridge = createGoogleAnalyticsBridge();

    bridge
      ..configure(gtmId: 'GTM-TEST', ga4Id: 'G-TEST')
      ..grant()
      ..deny()
      ..reset();

    expect(fake.calls, ['configure:GTM-TEST:G-TEST', 'grant', 'deny', 'reset']);
  });

  test('stays quiet when analytics.js disappears after creation', () {
    install();
    final bridge = createGoogleAnalyticsBridge();
    restores.removeLast()();

    expect(bridge.decision, isNull);
    expect(
      () => bridge
        ..configure(gtmId: 'GTM-TEST', ga4Id: 'G-TEST')
        ..grant()
        ..deny()
        ..reset(),
      returnsNormally,
    );
  });
}
