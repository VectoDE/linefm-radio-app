import 'package:alarm/alarm.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/services/alarm/alarm_android.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_inapp.dart';
import 'package:linefm_radio/services/alarm/alarm_ios.dart';

/// Android: `alarm` package; iOS: local notification; desktop: in-app timer.
AlarmPlatform createAlarmPlatform({required Clock clock}) =>
    switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidAlarmPlatform(clock: clock),
      TargetPlatform.iOS => IosAlarmPlatform(),
      _ => InAppAlarmPlatform(clock: clock),
    };

/// Android: start the `alarm` package (reschedules saved alarms and reports
/// already ringing ones). Otherwise nothing.
Future<void> initAlarmPlatform() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await Alarm.init();
  } on Object catch (e) {
    logInfo('Alarm: Alarm.init failed: $e');
  }
}
