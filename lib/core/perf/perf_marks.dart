// Measurement points for performance measurement in CI.
//
// OFF by default: `kPerfMarks` is a compile-time constant; without
// `--dart-define=LINEFM_PERF_MARKS=true` the compiler removes every call
// including its body (tree shaking). Release builds for users therefore
// contain no measurement code and write nothing.
//
// With the switch:
// - Web: `performance.mark('linefm:<name>')`, readable via
//   `performance.getEntriesByType('mark')` (Playwright, Lighthouse
//   "User Timing").
// - Windows, Linux, macOS, Android, iOS: one line `<name>\t<microseconds
//   since 1970, UTC>` to the file named by the environment variable
//   `LINEFM_PERF_FILE`. Without the variable nothing happens.
//
// Evaluated by tool/perf/ (workflow .github/workflows/performance.yml).
import 'package:linefm_radio/core/perf/perf_marks_stub.dart'
    if (dart.library.js_interop) 'package:linefm_radio/core/perf/perf_marks_web.dart'
    if (dart.library.io) 'package:linefm_radio/core/perf/perf_marks_io.dart'
    as impl;

/// Measurement points enabled (CI measurement builds only).
const bool kPerfMarks = bool.fromEnvironment('LINEFM_PERF_MARKS');

/// Sets the measurement point [name] (e.g. `first-frame`). Without the
/// switch it has no effect. [enabled] and [write] are only replaced in tests.
void perfMark(
  String name, {
  bool enabled = kPerfMarks,
  void Function(String name) write = impl.writeMark,
}) {
  if (!enabled) return;
  write(name);
}
