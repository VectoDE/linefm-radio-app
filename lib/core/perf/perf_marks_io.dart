import 'dart:io';

/// Appends `<name>\t<microseconds since 1970, UTC>` to the file named by
/// `LINEFM_PERF_FILE`. Synchronous, so the order is right and nothing is
/// lost if the measurement run kills the process. Errors are swallowed: the
/// measurement must never disturb the app.
///
/// [environment], [android] and [log] replace the real system in tests.
void writeMark(
  String name, {
  Map<String, String>? environment,
  bool? android,
  void Function(String name, int micros) log = logMark,
}) {
  final path = (environment ?? Platform.environment)['LINEFM_PERF_FILE'];
  if (path == null || path.isEmpty) {
    // Android has no way to set environment variables for a launched app:
    // the measurement run reads the marks from logcat instead
    // (tool/perf/android_start.sh).
    if (android ?? Platform.isAndroid) log(name, _nowMicros());
    return;
  }
  writeMarkTo(path, name);
}

int _nowMicros() => DateTime.now().toUtc().microsecondsSinceEpoch;

/// Prints one measurement line to logcat (`I/flutter`):
/// `LINEFM_PERF <name> <microseconds since 1970, UTC>`.
void logMark(String name, int micros) {
  // ignore: avoid_print
  print('LINEFM_PERF $name $micros');
}

/// Writes a measurement line to [path] (separate for tests).
void writeMarkTo(String path, String name) {
  final micros = DateTime.now().toUtc().microsecondsSinceEpoch;
  try {
    File(
      path,
    ).writeAsStringSync('$name\t$micros\n', mode: FileMode.append, flush: true);
  } on Object {
    // Measurement file not writable: carry on without measuring.
  }
}
