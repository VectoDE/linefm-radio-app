part of 'alarm_coordinator.dart';

/// A ringing alarm. [ruleId] can carry the suffix [snoozeSuffix]
/// (snooze repeat).
class AlarmRing {
  const AlarmRing({required this.ruleId, this.handle, this.at});

  final String ruleId;

  /// Platform identifier (Android: alarm ID), only for [AlarmPlatform.silence].
  final int? handle;

  /// Ring time; distinguishes repeats (snoozing) of the same
  /// alarm from events reported again.
  final DateTime? at;

  /// Key against duplicate processing.
  String get key =>
      '$ruleId@${handle ?? ''}@${at?.millisecondsSinceEpoch ?? ''}';

  bool get isSnoozeRing => ruleId.endsWith(snoozeSuffix);

  /// Rule ID without snooze suffix.
  String get baseRuleId => baseRuleIdOf(ruleId);
}

/// Suffix appended to the rule ID for the snooze repeat.
const String snoozeSuffix = '~snooze';

String baseRuleIdOf(String ruleId) => ruleId.endsWith(snoozeSuffix)
    ? ruleId.substring(0, ruleId.length - snoozeSuffix.length)
    : ruleId;

/// State of a ringing alarm from the platform's point of view.
enum AlarmRingState {
  /// The alarm tone is still playing.
  ringing,

  /// The user snoozed via the system notification.
  snoozed,

  /// Ended (stopped or removed).
  ended,
}

/// Platform-dependent alarm implementation (alarm_android, alarm_ios,
/// alarm_inapp).
abstract interface class AlarmPlatform {
  /// Reports every ringing alarm as long as the app is running (Android,
  /// desktop, web). iOS reports nothing; there tapping the
  /// notification starts the station via the deep link `linefm://play?station=`.
  Stream<AlarmRing> get rings;

  /// Does the platform itself play an alarm tone (Android: system tone)? Otherwise
  /// the coordinator needs a fallback tone if there is no stream.
  bool get ringsItself;

  Future<void> init();

  /// Replaces all scheduled occurrences of the rule with the upcoming ones. For a
  /// disabled rule all future occurrences are dropped; a ringing
  /// or natively snoozed alarm stays untouched (no silent
  /// oversleeping).
  Future<void> schedule(AlarmRule rule);

  /// Removes all occurrences of the rule (also snooze, also a running
  /// tone). Only for deleted rules.
  Future<void> cancel(String ruleId);

  /// Removes all occurrences whose rule is not in [knownRuleIds]
  /// (snooze IDs count towards the base rule). Cleans up leftovers after deleting and
  /// "Clear storage", also after a cold start.
  Future<void> removeOrphans(Set<String> knownRuleIds);

  /// Current state of a reported ring.
  Future<AlarmRingState> ringState(AlarmRing ring);

  /// Ends the alarm tone as soon as the station is running (Android: system tone;
  /// otherwise nothing to do). Stops only while the alarm is really ringing.
  Future<void> silence(AlarmRing ring);

  Future<void> dispose();
}

/// What the UI shows when ringing (banner with snooze/off).
class AlarmRinging {
  const AlarmRinging({required this.ruleId, required this.station});

  /// Base rule ID.
  final String ruleId;
  final Station station;
}

/// Coordinates rules, platform and station start.
abstract interface class AlarmCoordinator {
  /// Ringing alarm as long as the user has not snoozed or
  /// switched off; `null` otherwise.
  ValueListenable<AlarmRinging?> get ringing;

  Future<void> rescheduleAll(List<AlarmRule> rules);

  Future<void> snooze(String ruleId);

  Future<void> dismiss(String ruleId);
}
