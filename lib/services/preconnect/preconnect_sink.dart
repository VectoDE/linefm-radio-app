/// Adds and removes `<link rel="preconnect">` elements (web only).
abstract interface class PreconnectSink {
  void preconnect(List<String> origins);

  void remove(List<String> origins);
}
