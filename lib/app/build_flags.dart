import 'package:flutter/widgets.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/perf/perf_marks.dart';

/// Compile-time switches (`--dart-define`) as values, so tests can run both
/// sides of every switch in one build.
@immutable
class BuildFlags {
  const BuildFlags({
    this.screenshotMode = kScreenshotMode,
    this.perfMarks = kPerfMarks,
    this.updaterEnabled = kUpdaterEnabled,
  });

  /// Store screenshot build with demo data.
  final bool screenshotMode;

  /// Startup measurement points are written.
  final bool perfMarks;

  /// Desktop build with the in-app updater.
  final bool updaterEnabled;
}

final buildFlagsProvider = Provider<BuildFlags>((ref) => const BuildFlags());
