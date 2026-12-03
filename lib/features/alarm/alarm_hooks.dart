import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/services/alarm/alarm_ios.dart';

/// Checks whether the platform can allow the alarm (Android: exact alarms).
/// Returns `false` if the permission is missing. The alarm service
/// overrides the provider; default: always allowed.
typedef AlarmPermissionCheck = Future<bool> Function();

final alarmPermissionCheckProvider = Provider<AlarmPermissionCheck>(
  (ref) =>
      () async => true,
);

/// Opens the system setting for the alarm permission (Android). The
/// alarm service overrides the provider; default: no action.
final alarmOpenSystemSettingsProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);

/// State of the alarm permissions (Android). Default: all fine.
class AlarmPermissionStatus {
  const AlarmPermissionStatus({this.exactOk = true, this.fullScreenOk = true});

  /// Exact alarms allowed (`SCHEDULE_EXACT_ALARM`).
  final bool exactOk;

  /// Full-screen waking allowed (`USE_FULL_SCREEN_INTENT`, Android 14+).
  final bool fullScreenOk;

  @override
  bool operator ==(Object other) =>
      other is AlarmPermissionStatus &&
      other.exactOk == exactOk &&
      other.fullScreenOk == fullScreenOk;

  @override
  int get hashCode => Object.hash(exactOk, fullScreenOk);
}

/// Silent check of both permissions (without asking the user).
final alarmStatusCheckProvider =
    Provider<Future<AlarmPermissionStatus> Function()>(
      (ref) =>
          () async => const AlarmPermissionStatus(),
    );

/// Opens the system setting for full-screen notifications (Android).
final alarmOpenFullScreenSettingsProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);

/// Reads and clears the "time zone/clock changed" marker (Android).
final alarmRescheduleFlagProvider = Provider<Future<bool> Function()>(
  (ref) =>
      () async => false,
);

class AlarmPermissionStatusNotifier extends Notifier<AlarmPermissionStatus> {
  @override
  AlarmPermissionStatus build() => const AlarmPermissionStatus();

  /// Re-reads the current state (app start, return from the
  /// system settings).
  Future<AlarmPermissionStatus> refresh() async {
    final next = await ref.read(alarmStatusCheckProvider)();
    state = next;
    return next;
  }
}

final alarmPermissionStatusProvider =
    NotifierProvider<AlarmPermissionStatusNotifier, AlarmPermissionStatus>(
      AlarmPermissionStatusNotifier.new,
    );

/// iOS only: whether the alarm rings through AlarmKit (iOS 26 and later)
/// instead of the notification fallback. Decides the hint on the alarm page.
final iosAlarmKitProvider = FutureProvider<bool>(
  (ref) => IosAlarmPlatform().usesAlarmKit(),
);
