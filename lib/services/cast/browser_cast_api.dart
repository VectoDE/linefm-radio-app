/// Interface to `window.linefmCast` (web/cast.js): consent and the Google Cast
/// web sender. The decision lives in the browser's localStorage (key
/// `linefm.googleCast`), like the Google Analytics consent: it applies to the
/// web version only and must be known before anything loads from Google.
abstract interface class BrowserCastBridge {
  /// Browser can cast at all (Chromium on desktop or Android).
  bool get supported;

  /// `true` = allowed, `false` = declined, `null` = not decided yet.
  bool? get decision;

  void grant();

  /// Declines. If the Cast script was already loaded, the page reloads.
  void deny();

  /// Forgets the decision (clear storage). Reloads like [deny].
  void reset();

  /// Loads the Google Cast sender script, only after [grant]. `false` if not
  /// allowed, not supported or the script failed.
  Future<bool> loadSdk();

  /// Called on every cast or session state change of the SDK.
  void onChange(void Function() listener);

  /// `NO_DEVICES_AVAILABLE`, `NOT_CONNECTED`, `CONNECTING`, `CONNECTED`, or
  /// empty before [loadSdk].
  String get castState;

  String get deviceId;

  String get deviceName;

  /// Opens the browser's device picker; `true` once a session started.
  Future<bool> requestSession();

  void endSession();

  Future<bool> loadMedia({
    required String url,
    required String contentType,
    required String title,
    required String artist,
    required String album,
    String? imageUrl,
  });

  Future<void> stopMedia();

  void setVolume(double volume);
}

/// No effect (tests, other platforms, page without cast.js).
class NoopBrowserCastBridge implements BrowserCastBridge {
  const NoopBrowserCastBridge();

  @override
  bool get supported => false;

  @override
  bool? get decision => null;

  @override
  void grant() {}

  @override
  void deny() {}

  @override
  void reset() {}

  @override
  Future<bool> loadSdk() async => false;

  @override
  void onChange(void Function() listener) {}

  @override
  String get castState => '';

  @override
  String get deviceId => '';

  @override
  String get deviceName => '';

  @override
  Future<bool> requestSession() async => false;

  @override
  void endSession() {}

  @override
  Future<bool> loadMedia({
    required String url,
    required String contentType,
    required String title,
    required String artist,
    required String album,
    String? imageUrl,
  }) async => false;

  @override
  Future<void> stopMedia() async {}

  @override
  void setVolume(double volume) {}
}
