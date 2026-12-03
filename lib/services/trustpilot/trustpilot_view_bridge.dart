import 'package:flutter/widgets.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_bridge.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_dom_port.dart';

/// Builds the element that hosts the TrustBox.
typedef TrustpilotViewBuilder = Widget Function(
  ElementCreatedCallback onElementCreated,
);

Widget _htmlView(ElementCreatedCallback onElementCreated) =>
    HtmlElementView.fromTagName(
      tagName: 'div',
      onElementCreated: onElementCreated,
    );

/// The web bridge: hands decisions to the browser side and the element of
/// the platform view to [TrustpilotDomPort.mount].
class TrustpilotViewBridge implements TrustpilotBridge {
  /// [_view] replaces the HTML element in tests.
  TrustpilotViewBridge(this._dom, [this._view = _htmlView]);

  final TrustpilotDomPort _dom;
  final TrustpilotViewBuilder _view;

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
  }) => _view(
    (Object element) => _dom.mount(
      element,
      businessUnitId: businessUnitId,
      templateId: templateId,
      profileUrl: profileUrl,
      locale: locale,
      dark: dark,
    ),
  );
}
