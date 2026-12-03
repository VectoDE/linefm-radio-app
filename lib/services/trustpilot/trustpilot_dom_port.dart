/// What the Trustpilot bridge needs from the browser (storage, script,
/// widget element). Plain Dart, so the bridge can be tested on the VM and the
/// browser side without Flutter.
abstract interface class TrustpilotDomPort {
  /// `true` = agreed, `false` = declined, `null` = not decided yet.
  bool? get decision;

  void grant();
  void deny();
  void reset();

  /// Turns the platform view element into a TrustBox and renders it.
  void mount(
    Object element, {
    required String businessUnitId,
    required String templateId,
    required String profileUrl,
    required String locale,
    required bool dark,
  });
}
