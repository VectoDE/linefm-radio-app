import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/services/telemetry/telemetry.dart';

/// Default: no Firebase sinks. tool/enable_firebase.dart replaces
/// this file with the real variant from packages/linefm_firebase.
({AnalyticsSink? analytics, CrashSink? crash}) registerFirebase(
  AppConfig config,
) => (analytics: null, crash: null);
