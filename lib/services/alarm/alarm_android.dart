import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/alarm/alarm_schedule.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_texts.dart';

/// Narrow view of the `alarm` package (replaceable for tests).
abstract interface class AndroidAlarmApi {
  Future<bool> set(AlarmSettings settings);

  Future<bool> stop(int id);

  Future<List<AlarmSettings>> getAlarms();

  Future<bool> isRinging(int id);

  /// Currently ringing alarms (delivers the current state immediately on subscribe).
  Stream<List<AlarmSettings>> get ringing;

  /// Alarms snoozed natively (button in the notification) with the
  /// new time.
  Stream<(int, DateTime)> get snoozed;
}

class PackageAlarmApi implements AndroidAlarmApi {
  const PackageAlarmApi();

  @override
  Future<bool> set(AlarmSettings settings) =>
      Alarm.set(alarmSettings: settings);

  @override
  Future<bool> stop(int id) => Alarm.stop(id);

  @override
  Future<List<AlarmSettings>> getAlarms() => Alarm.getAlarms();

  @override
  Future<bool> isRinging(int id) => Alarm.isRinging(id);

  @override
  Stream<List<AlarmSettings>> get ringing =>
      Alarm.ringing.map((set) => set.alarms.toList());

  @override
  Stream<(int, DateTime)> get snoozed => snoozesOf(Alarm.events);

  /// The native snoozes among [events].
  @visibleForTesting
  static Stream<(int, DateTime)> snoozesOf(Stream<AlarmEvent> events) => events
      .map(snoozeOf)
      .where((snooze) => snooze != null)
      .cast<(int, DateTime)>();

  /// The alarm ID and new time if [event] is a native snooze, else `null`.
  @visibleForTesting
  static (int, DateTime)? snoozeOf(AlarmEvent event) =>
      event is AlarmMoved && event.cause == AlarmEventCause.snooze
      ? (event.id, event.nextRingAt)
      : null;
}

/// Android: `alarm` package (`AlarmManager.setAlarmClock`, Doze-proof, full-screen
/// notification). The alarm tone is the system tone (decision 40, no
/// custom tone): `assetAudioPath` stays empty, the package then uses the
/// default alarm tone of the device.
///
/// The package schedules exactly one occurrence per alarm. Recurring rules
/// therefore schedule the next occurrences of the coming [horizon] in advance, so that
/// the alarm also rings if the app is not opened for weeks;
/// every app start and every ring reschedules.
class AndroidAlarmPlatform implements AlarmPlatform {
  AndroidAlarmPlatform({
    required this._clock,
    this._api = const PackageAlarmApi(),
    this._texts,
    this.horizon = const Duration(days: 21),
    this.maxSlots = 31,
  });

  final Clock _clock;
  final AndroidAlarmApi _api;
  final AlarmTexts? _texts;

  /// How far recurring rules are scheduled in advance.
  final Duration horizon;

  /// Upper limit of occurrences per rule (room for 255 identifiers).
  final int maxSlots;

  /// How late an occurrence may still ring when the device restarts.
  ///
  /// After a reboot the package's `BOOT_COMPLETED` receiver re-arms the
  /// stored occurrences. One that is already due (or due within a few
  /// seconds) is not handed to `AlarmManager` but rung right away, which
  /// starts the `mediaPlayback` foreground service from the boot broadcast.
  /// Android 15 forbids exactly that. With the shortest window the package
  /// accepts, an occurrence missed during the restart is dropped instead, so
  /// the boot path only re-registers future alarms with `AlarmManager` and
  /// playback starts only when an alarm actually fires.
  static const Duration bootStaleAfter = Duration(seconds: 30);

  StreamController<AlarmRing>? _rings;
  StreamSubscription<List<AlarmSettings>>? _ringSub;
  StreamSubscription<(int, DateTime)>? _snoozeSub;

  /// Natively snoozed alarm IDs with a new time: are kept when
  /// rescheduling.
  final Map<int, DateTime> _snoozed = <int, DateTime>{};

  @override
  bool get ringsItself => true;

  /// Alarm ID: 23-bit hash of the rule ID, below it an 8-bit occurrence number.
  static int keyOf(String ruleId) {
    // FNV-1a, 32 bit.
    var h = 0x811c9dc5;
    for (final unit in ruleId.codeUnits) {
      h ^= unit;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h & 0x7fffff;
  }

  static int idFor(String ruleId, int slot) => (keyOf(ruleId) << 8) | slot;

  static int keyOfId(int id) => id >> 8;

  @override
  Stream<AlarmRing> get rings {
    final controller = _rings ??= StreamController<AlarmRing>.broadcast(
      onListen: _attachRinging,
    );
    return controller.stream;
  }

  void _attachRinging() {
    _ringSub ??= _api.ringing.listen((list) {
      for (final alarm in list) {
        final rule = alarm.payload;
        if (rule == null || rule.isEmpty) continue;
        _rings?.add(
          AlarmRing(ruleId: rule, handle: alarm.id, at: alarm.dateTime),
        );
      }
    });
  }

  @override
  Future<void> init() async {
    _snoozeSub ??= _api.snoozed.listen((e) => _snoozed[e.$1] = e.$2);
  }

  Future<bool> _spared(int id) async {
    if (await _api.isRinging(id)) return true;
    final until = _snoozed[id];
    return until != null && until.isAfter(_clock.now());
  }

  @override
  Future<void> schedule(AlarmRule rule) async {
    final key = keyOf(rule.id);
    final existing = await _api.getAlarms();
    final busy = <int>{};
    for (final alarm in existing) {
      if (keyOfId(alarm.id) != key) continue;
      if (await _spared(alarm.id)) {
        // Do not touch a ringing or snoozed alarm; the ID stays
        // occupied.
        busy.add(alarm.id);
      } else {
        await _api.stop(alarm.id);
      }
    }
    if (!rule.enabled) return;

    final now = _clock.now();
    final limit = now.add(horizon);
    // Removed station: the first of the list, as when ringing.
    final station = alarmStationFor(rule.stationSlug);
    final texts = _texts ?? AlarmTexts.system();
    var cursor = now;
    var slot = 0;
    var planned = 0;
    while (planned < maxSlots && slot < 256) {
      final at = AlarmSchedule.nextOccurrence(rule, cursor);
      if (at == null || (planned > 0 && at.isAfter(limit))) break;
      cursor = at;
      // Occupied ID (ringing or snoozed): the occurrence must not
      // be lost, it gets the next free occurrence number.
      var id = idFor(rule.id, slot++);
      while (busy.contains(id) && slot < 256) {
        id = idFor(rule.id, slot++);
      }
      if (busy.contains(id)) break;
      final ok = await _api.set(
        AlarmSettings(
          id: id,
          dateTime: at,
          volumeSettings: const VolumeSettings.fixed(),
          notificationSettings: NotificationSettings(
            title: texts.title,
            body: texts.body(station.displayName),
            stopButton: texts.stopButton,
            androidSnoozeButton: texts.snoozeButton,
          ),
          // The tone keeps playing even if the app is closed.
          androidStopAlarmOnTermination: false,
          warningNotificationOnKill: false,
          allowSameSecondScheduling: true,
          androidSnoozeDuration: AlarmSchedule.snooze,
          androidStaleAfter: bootStaleAfter,
          payload: rule.id,
        ),
      );
      if (!ok) logInfo('Alarm ${rule.id}: occurrence $at not scheduled');
      planned++;
      if (!rule.repeats) break;
    }
  }

  @override
  Future<void> cancel(String ruleId) async {
    final key = keyOf(ruleId);
    for (final alarm in await _api.getAlarms()) {
      if (keyOfId(alarm.id) == key) await _api.stop(alarm.id);
    }
  }

  @override
  Future<void> removeOrphans(Set<String> knownRuleIds) async {
    for (final alarm in await _api.getAlarms()) {
      final payload = alarm.payload;
      final base = payload == null ? null : baseRuleIdOf(payload);
      if (base == null || !knownRuleIds.contains(base)) {
        await _api.stop(alarm.id);
      }
    }
  }

  @override
  Future<AlarmRingState> ringState(AlarmRing ring) async {
    final id = ring.handle;
    if (id == null) return AlarmRingState.ended;
    if (await _api.isRinging(id)) return AlarmRingState.ringing;
    for (final alarm in await _api.getAlarms()) {
      if (alarm.id == id && alarm.dateTime.isAfter(_clock.now())) {
        return AlarmRingState.snoozed;
      }
    }
    return AlarmRingState.ended;
  }

  @override
  Future<void> silence(AlarmRing ring) async {
    final id = ring.handle;
    // Stop only while it is ringing: a natively snoozed occurrence
    // (same ID) must not be deleted.
    if (id != null && await _api.isRinging(id)) await _api.stop(id);
  }

  @override
  Future<void> dispose() async {
    await _snoozeSub?.cancel();
    await _ringSub?.cancel();
    await _rings?.close();
  }
}
