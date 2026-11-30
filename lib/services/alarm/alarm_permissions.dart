import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/features/alarm/alarm_hooks.dart';

/// System permissions of the Android alarm.
///
/// `SCHEDULE_EXACT_ALARM` (Android 12+, denied by default from 14) is
/// the only precision permission of the app; `USE_EXACT_ALARM` is not
/// used (Play allows it only for alarm/calendar apps as a core function,
/// spec 2.2). `USE_FULL_SCREEN_INTENT` (Android 14+) stands for
/// full-screen waking; if it is missing, the alarm falls back to a
/// high-priority notification.
abstract interface class AlarmPermissionGateway {
  /// May the app schedule exact alarms? (always yes before Android 12)
  Future<bool> canScheduleExactAlarms();

  /// Opens the system setting "Alarms & reminders".
  Future<void> openExactAlarmSettings();

  /// May the app show full-screen notifications? (yes before Android 14)
  Future<bool> canUseFullScreenIntent();

  /// Opens the system setting "Full-screen notifications".
  Future<void> openFullScreenIntentSettings();

  /// Allow notifications (Android 13+, for the alarm notification).
  Future<void> requestNotifications();

  /// Has the time zone or clock changed since the last call? Reads
  /// and clears the marker of the native `TimeChangeReceiver`.
  Future<bool> consumeRescheduleFlag();
}

/// Channel to `AlarmChannel.kt` (android/app/src/main/kotlin/de/linefm/app).
class SystemAlarmPermissionGateway implements AlarmPermissionGateway {
  const SystemAlarmPermissionGateway();

  static const MethodChannel _channel = MethodChannel(
    'de.linefm.app/alarm_android',
  );

  Future<bool> _bool(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException catch (e) {
      logInfo('Alarm permission $method: $e');
      return true;
    }
  }

  Future<void> _call(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on MissingPluginException {
      // No native side (test, desktop).
    } on PlatformException catch (e) {
      logInfo('Alarm permission $method: $e');
    }
  }

  @override
  Future<bool> canScheduleExactAlarms() => _bool('canScheduleExactAlarms');

  @override
  Future<void> openExactAlarmSettings() => _call('openExactAlarmSettings');

  @override
  Future<bool> canUseFullScreenIntent() => _bool('canUseFullScreenIntent');

  @override
  Future<void> openFullScreenIntentSettings() =>
      _call('openFullScreenIntentSettings');

  @override
  Future<void> requestNotifications() => _call('requestNotifications');

  @override
  Future<bool> consumeRescheduleFlag() async {
    try {
      return await _channel.invokeMethod<bool>('consumeRescheduleFlag') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      logInfo('Alarm marker: $e');
      return false;
    }
  }
}

bool get _isAndroid =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Is the alarm fully usable on this platform? Only Android knows
/// a missing permission; otherwise always `true`. Additionally asks for the
/// notification permission.
Future<bool> alarmPermissionCheck(
  AlarmPermissionGateway gateway, {
  bool? isAndroid,
}) async {
  if (!(isAndroid ?? _isAndroid)) return true;
  await gateway.requestNotifications();
  return gateway.canScheduleExactAlarms();
}

/// Opens the system setting for exact alarms (Android only).
Future<void> alarmOpenSystemSettings(
  AlarmPermissionGateway gateway, {
  bool? isAndroid,
}) async {
  if (!(isAndroid ?? _isAndroid)) return;
  await gateway.openExactAlarmSettings();
}

/// Silent state of both permissions (without asking), for the persistent
/// notice on the alarm screen.
Future<AlarmPermissionStatus> alarmPermissionStatus(
  AlarmPermissionGateway gateway, {
  bool? isAndroid,
}) async {
  if (!(isAndroid ?? _isAndroid)) return const AlarmPermissionStatus();
  return AlarmPermissionStatus(
    exactOk: await gateway.canScheduleExactAlarms(),
    fullScreenOk: await gateway.canUseFullScreenIntent(),
  );
}

/// Time zone/clock changed since the last time (Android only).
Future<bool> alarmConsumeRescheduleFlag(
  AlarmPermissionGateway gateway, {
  bool? isAndroid,
}) async {
  if (!(isAndroid ?? _isAndroid)) return false;
  return gateway.consumeRescheduleFlag();
}

/// Opens the system setting for full-screen notifications (Android).
Future<void> alarmOpenFullScreenSettings(
  AlarmPermissionGateway gateway, {
  bool? isAndroid,
}) async {
  if (!(isAndroid ?? _isAndroid)) return;
  await gateway.openFullScreenIntentSettings();
}
