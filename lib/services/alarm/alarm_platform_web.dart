import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_inapp.dart';

/// Web: in-app timer (only with an open tab).
AlarmPlatform createAlarmPlatform({required Clock clock}) =>
    InAppAlarmPlatform(clock: clock);

Future<void> initAlarmPlatform() async {}
