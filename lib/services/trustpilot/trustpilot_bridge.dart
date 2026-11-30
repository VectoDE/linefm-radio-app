import 'package:flutter/widgets.dart';

/// Interface to the Trustpilot TrustBox in the web version.
///
/// The decision lives in the browser's web storage (localStorage, key
/// `linefm.trustpilot`), not in the app settings: it applies only to the
/// web version and must be settled before anything is loaded from Trustpilot.
abstract interface class TrustpilotBridge {
  /// `true` = agreed, `false` = declined, `null` = not decided yet.
  bool? get decision;

  void grant();
  void deny();

  /// Forget the decision (clear storage).
  void reset();

  /// The TrustBox for the given IDs. Loads the widget script from
  /// Trustpilot when it is built, so build it only after consent.
  Widget buildBox({
    required String businessUnitId,
    required String templateId,
    required String profileUrl,
    required String locale,
    required bool dark,
  });
}

/// No effect (tests, other platforms): nothing is stored or loaded.
class NoopTrustpilotBridge implements TrustpilotBridge {
  const NoopTrustpilotBridge();

  @override
  bool? get decision => null;

  @override
  void grant() {}

  @override
  void deny() {}

  @override
  void reset() {}

  @override
  Widget buildBox({
    required String businessUnitId,
    required String templateId,
    required String profileUrl,
    required String locale,
    required bool dark,
  }) => const SizedBox.shrink();
}
