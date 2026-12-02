import 'package:flutter/widgets.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_bridge.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_dom_web.dart';

TrustpilotBridge createTrustpilotBridge() => _WebTrustpilotBridge();

/// The browser side lives in [TrustpilotDom]; this class only hands the
/// widget element of the platform view to it.
class _WebTrustpilotBridge implements TrustpilotBridge {
  final TrustpilotDom _dom = TrustpilotDom();

  @override
  bool? get decision => _dom.decision;

  @override
  void grant() => _dom.grant();

  @override
  void deny() => _dom.deny();

  @override
  void reset() => _dom.reset();

  @override
  Widget buildBox({
    required String businessUnitId,
    required String templateId,
    required String profileUrl,
    required String locale,
    required bool dark,
  }) => HtmlElementView.fromTagName(
    tagName: 'div',
    onElementCreated: (Object element) => _dom.mount(
      element,
      businessUnitId: businessUnitId,
      templateId: templateId,
      profileUrl: profileUrl,
      locale: locale,
      dark: dark,
    ),
  );
}
