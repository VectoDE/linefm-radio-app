/// Interfaces for statistics and crash reports (spec 2.3).
abstract interface class AnalyticsSink {
  Future<void> init();
  Future<void> screen(String name);
  Future<void> event(String name, [Map<String, Object> props = const {}]);
  Future<void> setEnabled({required bool enabled});
}

abstract interface class CrashSink {
  /// Call only after consent.
  Future<void> init();
  Future<void> record(Object error, StackTrace stack, {bool fatal = false});
  Future<void> setEnabled({required bool enabled});
}
