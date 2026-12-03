// Bridge to the Trustpilot TrustBox widget (web only). Has no effect on all
// other platforms.
import 'package:linefm_radio/services/trustpilot/trustpilot_bridge.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_dom.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_dom_port.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_view_bridge.dart';

/// The bridge for this platform. [dom] replaces the browser side in tests.
TrustpilotBridge createTrustpilotBridge({TrustpilotDomPort? dom}) {
  final browser = dom ?? createTrustpilotDom();
  return browser == null
      ? const NoopTrustpilotBridge()
      : TrustpilotViewBridge(browser);
}
