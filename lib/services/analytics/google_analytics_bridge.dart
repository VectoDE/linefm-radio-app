/// Interface to `window.linefmAnalytics` (web/analytics.js).
///
/// The decision lives in the browser's web storage (localStorage, key
/// `linefm.googleAnalytics`), not in the app settings: it applies only to
/// the web version and must be settled before Google is loaded.
abstract interface class GoogleAnalyticsBridge {
  /// `true` = agreed, `false` = declined, `null` = not decided yet.
  bool? get decision;

  /// Passes the IDs; loads immediately if already agreed.
  void configure({required String gtmId, required String ga4Id});

  void grant();
  void deny();

  /// Forget the decision (clear storage), remove cookies.
  void reset();
}

/// No effect (tests, other platforms, page without analytics.js).
class NoopGoogleAnalyticsBridge implements GoogleAnalyticsBridge {
  const NoopGoogleAnalyticsBridge();

  @override
  bool? get decision => null;

  @override
  void configure({required String gtmId, required String ga4Id}) {}

  @override
  void deny() {}

  @override
  void grant() {}

  @override
  void reset() {}
}
