import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/alarm/alarm_hooks.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/window.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_permissions.dart';
import 'package:linefm_radio/services/alarm/alarm_platform_factory.dart';
import 'package:linefm_radio/services/sleep_timer/sleep_timer_service.dart';

/// Provider overrides for alarm and sleep timer (hooked into
/// `productionOverrides`).
///
/// The alarm coordinator is read once by `AlarmBootstrap` at app start so that
/// it schedules occurrences and reacts to ringing alarms, even
/// if the user never opens the alarm screen.
///
/// [window]: window that comes to the front when ringing (default: the
/// desktop window from `DesktopController`). [platformFactory]: tests
/// only. [isAndroid]: forces the platform for the permission check (tests).
List<Override> alarmAndSleepOverrides({
  AlarmPermissionGateway permissions = const SystemAlarmPermissionGateway(),
  DesktopWindow? window,
  bool? isAndroid,
  AlarmPlatform Function(Clock clock) platformFactory = _defaultPlatform,
  Duration retryDelay = const Duration(seconds: 30),
}) => <Override>[
  alarmPermissionCheckProvider.overrideWith(
    (ref) =>
        () => alarmPermissionCheck(permissions, isAndroid: isAndroid),
  ),
  alarmOpenSystemSettingsProvider.overrideWith(
    (ref) =>
        () => alarmOpenSystemSettings(permissions, isAndroid: isAndroid),
  ),
  alarmStatusCheckProvider.overrideWith(
    (ref) =>
        () => alarmPermissionStatus(permissions, isAndroid: isAndroid),
  ),
  alarmRescheduleFlagProvider.overrideWith(
    (ref) =>
        () => alarmConsumeRescheduleFlag(permissions, isAndroid: isAndroid),
  ),
  alarmOpenFullScreenSettingsProvider.overrideWith(
    (ref) =>
        () => alarmOpenFullScreenSettings(permissions, isAndroid: isAndroid),
  ),
  alarmCoordinatorProvider.overrideWith((ref) {
    final clock = ref.watch(clockProvider);
    final coordinator = DefaultAlarmCoordinator(
      platform: platformFactory(clock),
      clock: clock,
      playback: ref.watch(playbackServiceProvider),
      startStation: (station) =>
          ref.read(playerControllerProvider).startStation(station),
      rules: () => ref.read(alarmProvider),
      onRuleFired: (updated) =>
          ref.read(alarmProvider.notifier).setRules(<AlarmRule>[
            for (final r in ref.read(alarmProvider))
              r.id == updated.id ? updated : r,
          ]),
      bringToFront: () => (window ?? DesktopController.instance.window).show(),
    );
    ref.onDispose(() => unawaited(coordinator.dispose()));
    unawaited(
      initAndReschedule(
        coordinator,
        () => ref.read(alarmProvider),
        retryDelay: retryDelay,
      ),
    );
    return coordinator;
  }),
  sleepTimerServiceProvider.overrideWith((ref) {
    final tracks = StreamController<Track?>.broadcast();
    final service = DefaultSleepTimerService(
      clock: ref.watch(clockProvider),
      playback: ref.watch(playbackServiceProvider),
      tracks: tracks.stream,
    );
    ref
      ..listen(currentTrackProvider, (_, next) {
        if (!next.hasValue) return;
        tracks.add(next.value);
      })
      ..onDispose(() {
        unawaited(tracks.close());
        unawaited(service.dispose());
      });
    return service;
  }),
];

/// Starts the alarm platform and schedules all rules. If this
/// fails (plugin, permission), the error is logged instead of ending as an
/// unhandled zone error, and there is exactly one second attempt after
/// [retryDelay]. Returns `true` if the alarms are scheduled.
Future<bool> initAndReschedule(
  DefaultAlarmCoordinator coordinator,
  List<AlarmRule> Function() rules, {
  Duration retryDelay = const Duration(seconds: 30),
  Future<void> Function(Duration) sleep = Future<void>.delayed,
}) async {
  for (var attempt = 1; attempt <= 2; attempt++) {
    try {
      await coordinator.platform.init();
      await coordinator.rescheduleAll(rules());
      return true;
    } on Object catch (e, stack) {
      logError('Alarm not scheduled (attempt $attempt)', e, stack);
      if (attempt == 1) await sleep(retryDelay);
    }
  }
  return false;
}

AlarmPlatform _defaultPlatform(Clock clock) =>
    createAlarmPlatform(clock: clock);
