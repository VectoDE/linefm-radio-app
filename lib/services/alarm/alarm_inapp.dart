import 'dart:async';

import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/alarm/alarm_schedule.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';

/// Desktop and web: in-app timer against the wall clock. The alarm rings only
/// while the app is running (desktop also minimized in the tray, web only with
/// an open tab). The check every [interval] (15 s) catches sleep mode and
/// clock jumps: every occurrence between the last check and
/// now is due.
class InAppAlarmPlatform implements AlarmPlatform {
  InAppAlarmPlatform({
    required this._clock,
    this.interval = const Duration(seconds: 15),
  });

  final Clock _clock;
  final Duration interval;

  final StreamController<AlarmRing> _rings =
      StreamController<AlarmRing>.broadcast();
  final Map<String, AlarmRule> _rules = <String, AlarmRule>{};

  /// Time of the last check per rule (initial value: scheduling time,
  /// so that a newly set alarm does not ring immediately for the
  /// past).
  final Map<String, DateTime> _since = <String, DateTime>{};
  Timer? _timer;

  @override
  Stream<AlarmRing> get rings => _rings.stream;

  @override
  bool get ringsItself => false;

  @override
  Future<void> init() async {}

  @override
  Future<void> schedule(AlarmRule rule) async {
    if (!rule.enabled) {
      await cancel(rule.id);
      return;
    }
    final changed = _rules[rule.id] != rule;
    _rules[rule.id] = rule;
    if (changed || !_since.containsKey(rule.id)) {
      _since[rule.id] = _clock.now();
    }
    _timer ??= Timer.periodic(interval, (_) => check());
  }

  @override
  Future<void> cancel(String ruleId) async {
    _rules.remove(ruleId);
    _since.remove(ruleId);
    _stopTimerIfIdle();
  }

  @override
  Future<void> silence(AlarmRing ring) async {}

  @override
  Future<AlarmRingState> ringState(AlarmRing ring) async =>
      AlarmRingState.ringing;

  @override
  Future<void> removeOrphans(Set<String> knownRuleIds) async {
    for (final id in _rules.keys.toList()) {
      if (!knownRuleIds.contains(baseRuleIdOf(id))) await cancel(id);
    }
  }

  /// A check against the wall clock. Public for tests.
  void check() {
    final now = _clock.now();
    for (final rule in _rules.values.toList()) {
      final previous = _since[rule.id] ?? now;
      _since[rule.id] = now;
      if (AlarmSchedule.isDue(rule, previousCheck: previous, now: now)) {
        _rings.add(AlarmRing(ruleId: rule.id, at: now));
        if (!rule.repeats) {
          _rules.remove(rule.id);
          _since.remove(rule.id);
        }
      }
    }
    _stopTimerIfIdle();
  }

  void _stopTimerIfIdle() {
    if (_rules.isNotEmpty) return;
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<void> dispose() async {
    _timer?.cancel();
    await _rings.close();
  }
}
