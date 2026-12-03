import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_bridge.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_dom_port.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_view_bridge.dart';

class _FakeDom implements TrustpilotDomPort {
  final List<String> calls = <String>[];
  Map<String, Object?>? mounted;

  @override
  bool? decision = true;

  @override
  void grant() => calls.add('grant');

  @override
  void deny() => calls.add('deny');

  @override
  void reset() => calls.add('reset');

  @override
  void mount(
    Object element, {
    required String businessUnitId,
    required String templateId,
    required String profileUrl,
    required String locale,
    required bool dark,
  }) => mounted = <String, Object?>{
    'element': element,
    'unit': businessUnitId,
    'template': templateId,
    'profile': profileUrl,
    'locale': locale,
    'dark': dark,
  };
}

Widget _box(TrustpilotBridge b) => b.buildBox(
  businessUnitId: 'u1',
  templateId: 't1',
  profileUrl: 'https://example.org/p',
  locale: 'de-DE',
  dark: true,
);

void main() {
  test('without a browser the bridge has no effect', () {
    final bridge = createTrustpilotBridge();
    expect(bridge, isA<NoopTrustpilotBridge>());
    bridge
      ..grant()
      ..deny()
      ..reset();
    expect(bridge.decision, isNull);
    final box = _box(bridge);
    expect(box, isA<SizedBox>());
    expect((box as SizedBox).width, 0);
    expect(box.height, 0);
  });

  test('with a browser side the view bridge is used', () {
    expect(
      createTrustpilotBridge(dom: _FakeDom()),
      isA<TrustpilotViewBridge>(),
    );
  });

  test('decisions are handed to the browser side', () {
    final dom = _FakeDom();
    final bridge = TrustpilotViewBridge(dom);
    expect(bridge.decision, isTrue);
    dom.decision = null;
    expect(bridge.decision, isNull);
    bridge
      ..grant()
      ..deny()
      ..reset();
    expect(dom.calls, <String>['grant', 'deny', 'reset']);
  });

  test('the created element is mounted with the box settings', () {
    final dom = _FakeDom();
    ElementCreatedCallback? created;
    const placeholder = SizedBox(key: Key('view'));
    final bridge = TrustpilotViewBridge(dom, (onCreated) {
      created = onCreated;
      return placeholder;
    });
    expect(_box(bridge), same(placeholder));
    expect(dom.mounted, isNull);
    final element = Object();
    created!(element);
    expect(dom.mounted, <String, Object?>{
      'element': element,
      'unit': 'u1',
      'template': 't1',
      'profile': 'https://example.org/p',
      'locale': 'de-DE',
      'dark': true,
    });
  });

  test('the default view is an HTML element, which exists on the web only', () {
    expect(
      () => _box(TrustpilotViewBridge(_FakeDom())),
      throwsA(isA<UnimplementedError>()),
    );
  });
}
