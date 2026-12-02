import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:flutter/services.dart' show SystemSound, SystemSoundType;
import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/alarm/alarm_schedule.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/alarm/alarm_platform_factory.dart'
    as platforms;
import 'package:linefm_radio/services/audio/playback_service.dart';

part 'alarm_types.dart';

/// Initializes the platform side of the alarm before `runApp` (Android:
/// `alarm` package; otherwise nothing).
Future<void> initAlarm() => platforms.initAlarmPlatform();

Future<void> _systemBeep() => SystemSound.play(SystemSoundType.alert);

/// Alarm behaviour: schedules rules, on ringing starts the station with a
/// volume ramp and ends the alarm tone only when the stream of the
/// target station is actually playing. If the stream fails (offline), the
/// alarm tone keeps ringing (no silent oversleeping, spec 2.2).
class DefaultAlarmCoordinator implements AlarmCoordinator {
  DefaultAlarmCoordinator({
    required this.platform,
    required this._clock,
    required this._playback,
    required this.startStation,
    required this.rules,
    this.onRuleFired,
    this.bringToFront,
    this.beep = _systemBeep,
    this.rampStart = 0.2,
    this.rampDuration = const Duration(seconds: 30),
    this.rampStep = const Duration(seconds: 1),
    this.streamTimeout = const Duration(seconds: 45),
    this.beepInterval = const Duration(seconds: 3),
    this.bannerTimeout = const Duration(minutes: 3),
  }) {
    _sub = platform.rings.listen((ring) => unawaited(handleRing(ring)));
  }

  final AlarmPlatform platform;
  final Clock _clock;
  final PlaybackService _playback;

  /// Selects and starts a station (app path via the PlayerController).
  final Future<void> Function(Station station) startStation;

  /// Current rules (from storage; also works after a cold start).
  final List<AlarmRule> Function() rules;

  /// Saves a changed rule (one-time alarm after ringing,
  /// missed occurrence): switches it off.
  final Future<void> Function(AlarmRule updated)? onRuleFired;

  /// Desktop: show and focus the window.
  final Future<void> Function()? bringToFront;

  /// Fallback tone if neither platform tone nor stream is running (desktop/web).
  final Future<void> Function() beep;

  final double rampStart;
  final Duration rampDuration;
  final Duration rampStep;
  final Duration streamTimeout;
  final Duration beepInterval;
  final Duration bannerTimeout;

  final ValueNotifier<AlarmRinging?> _ringing = ValueNotifier<AlarmRinging?>(
    null,
  );
  StreamSubscription<AlarmRing>? _sub;
  Timer? _rampTimer;
  Timer? _beepTimer;
  Timer? _bannerTimer;
  AlarmRing? _activeRing;

  /// Ringing that the user snoozed while the station was starting.
  AlarmRing? _snoozedRing;

  /// Changes the coordinator triggers itself (one-time alarm switches
  /// itself off): not a user switch-off.
  int _internalChange = 0;

  /// Last seen enabled state per rule (detects switch-off by
  /// the user).
  Map<String, bool> _enabledBefore = <String, bool>{};
  final Set<String> _handled = <String>{};

  /// Rule IDs that were scheduled last (detects deleted rules).
  Set<String> _known = <String>{};

  /// Rule IDs for which a snooze repeat is currently scheduled.
  final Set<String> _snoozing = <String>{};

  @override
  ValueListenable<AlarmRinging?> get ringing => _ringing;

  AlarmRule? _ruleById(String id) {
    for (final rule in rules()) {
      if (rule.id == id) return rule;
    }
    return null;
  }

  @override
  Future<void> rescheduleAll(List<AlarmRule> rules) async {
    final ids = <String>{for (final r in rules) r.id};
    for (final removed in _known.difference(ids)) {
      _snoozing.remove(removed);
      await platform.cancel(removed);
      await platform.cancel('$removed$snoozeSuffix');
    }
    _known = ids;

    final now = _clock.now();
    final before = _enabledBefore;
    _enabledBefore = <String, bool>{for (final r in rules) r.id: r.enabled};
    for (final rule in rules) {
      final at = rule.firesAt;
      if (rule.enabled && !rule.repeats && at != null && !at.isAfter(now)) {
        // One-time occurrence is in the past (missed or currently
        // ringing): switch off instead of moving it to tomorrow.
        await _fired(rule.copyWith(enabled: false));
        continue;
      }
      await platform.schedule(rule);
      // Only if the user switches the rule from on to off themselves, its
      // snooze occurrence is dropped too. After a restart (no previous state) or
      // if a one-time alarm switches itself off after ringing, a snoozed
      // occurrence is kept.
      if (!rule.enabled && before[rule.id] == true && _internalChange == 0) {
        _snoozing.remove(rule.id);
        await platform.cancel('${rule.id}$snoozeSuffix');
      }
    }
    await platform.removeOrphans(ids);
  }

  /// Alarm rings: start the station with a ramp, end the tone only when the stream
  /// of the target station is running, then schedule the next occurrences. Public
  /// for tests.
  Future<void> handleRing(AlarmRing ring) async {
    if (!_handled.add(ring.key)) return;
    final rule = _ruleById(ring.baseRuleId);
    if (rule == null) {
      // Rule deleted in the meantime: do not let the tone ring on.
      await platform.silence(ring);
      return;
    }
    final station = alarmStationFor(rule.stationSlug);
    final target = rule.volume.clamp(0.1, 1.0);
    final start = rampStart < target ? rampStart : target;

    _activeRing = ring;
    _showRinging(AlarmRinging(ruleId: rule.id, station: station));
    try {
      await bringToFront?.call();
    } on Object {
      // Showing the window is only a convenience.
    }

    final ok = await _startAndAwaitPlaying(station, start);
    if (!identical(_activeRing, ring)) {
      // The user snoozed or switched off in the banner during the wait:
      // neither ramp nor beep. After snoozing stop the radio
      // again, which may have started in the meantime.
      if (identical(_snoozedRing, ring)) {
        _snoozedRing = null;
        await _playback.stopPlayback();
      }
    } else if (ok) {
      switch (await platform.ringState(ring)) {
        case AlarmRingState.ringing:
          await platform.silence(ring);
          _startRamp(from: start, to: target);
          _armBannerTimeout();
        case AlarmRingState.snoozed:
          // User snoozed in the notification: radio off, the
          // native occurrence stays.
          _rampTimer?.cancel();
          await _playback.stopPlayback();
          _clearRinging();
        case AlarmRingState.ended:
          _startRamp(from: start, to: target);
          _armBannerTimeout();
      }
    } else if (!platform.ringsItself) {
      // Without a stream the banner and beep stay until the user chooses.
      _startBeeping();
    }
    if (ring.isSnoozeRing) {
      _snoozing.remove(rule.id);
    } else {
      await _afterFired(rule);
    }
  }

  /// Starts the station and waits for `playing` of exactly this station.
  Future<bool> _startAndAwaitPlaying(Station station, double volume) async {
    final done = Completer<bool>();
    bool matches(PlayerUiState s) => s.isPlaying && s.station == station;
    final sub = _playback.stateStream.listen((s) {
      if (matches(s) && !done.isCompleted) done.complete(true);
    });
    final timer = Timer(streamTimeout, () {
      if (!done.isCompleted) done.complete(false);
    });
    try {
      await startStation(station);
      await _playback.setVolume(volume);
    } on Object {
      // Stream cannot be started: tone keeps ringing, the timer reports false.
    }
    if (matches(_playback.state) && !done.isCompleted) done.complete(true);
    final result = await done.future;
    timer.cancel();
    // Removing a listener takes effect at once; nothing to wait for.
    unawaited(sub.cancel());
    return result;
  }

  void _startRamp({required double from, required double to}) {
    _rampTimer?.cancel();
    if (to <= from || rampDuration <= Duration.zero) {
      unawaited(_playback.setVolume(to));
      return;
    }
    final begin = _clock.now();
    _rampTimer = Timer.periodic(rampStep, (timer) {
      final elapsed = _clock.now().difference(begin);
      final t = elapsed.inMicroseconds / rampDuration.inMicroseconds;
      if (t >= 1) {
        timer.cancel();
        unawaited(_playback.setVolume(to));
        return;
      }
      unawaited(_playback.setVolume(from + (to - from) * t));
    });
  }

  void _startBeeping() {
    _beepTimer?.cancel();
    unawaited(beep());
    _beepTimer = Timer.periodic(beepInterval, (_) => unawaited(beep()));
  }

  Future<void> _silenceActive() async {
    final ring = _activeRing;
    _activeRing = null;
    if (ring != null) await platform.silence(ring);
  }

  void _showRinging(AlarmRinging value) {
    _ringing.value = value;
    _bannerTimer?.cancel();
  }

  /// Banner fades out only when the stream is running; without a stream it stays
  /// together with the fallback tone until the user chooses snooze or off.
  void _armBannerTimeout() {
    _bannerTimer?.cancel();
    _bannerTimer = Timer(bannerTimeout, _clearRinging);
  }

  void _clearRinging() {
    _bannerTimer?.cancel();
    _beepTimer?.cancel();
    _beepTimer = null;
    _ringing.value = null;
  }

  /// One-time rules switch themselves off, recurring ones get new occurrences.
  /// A still ringing alarm stays untouched (platform contract
  /// of [AlarmPlatform.schedule]).
  Future<void> _afterFired(AlarmRule rule) async {
    final updated = AlarmSchedule.afterFired(rule);
    if (updated != rule) {
      await _fired(updated);
    } else {
      await platform.schedule(rule);
    }
  }

  Future<void> _fired(AlarmRule updated) async {
    _internalChange++;
    try {
      await onRuleFired?.call(updated);
    } finally {
      _internalChange--;
    }
  }

  @override
  Future<void> snooze(String ruleId) async {
    final base = baseRuleIdOf(ruleId);
    final rule = _ruleById(base);
    if (rule == null) return;
    _rampTimer?.cancel();
    _snoozedRing = _activeRing;
    await _silenceActive();
    _clearRinging();
    if (_playback.state.status != PlayerStatus.idle) {
      await _playback.stopPlayback();
    }
    var at = AlarmSchedule.snoozeUntil(_clock.now());
    // Alarms only know minutes: round up so it is never less than 9
    // minutes.
    if (at.second > 0 || at.millisecond > 0) {
      at = DateTime(at.year, at.month, at.day, at.hour, at.minute + 1);
    }
    _snoozing.add(base);
    await platform.schedule(
      rule.copyWith(
        id: '$base$snoozeSuffix',
        enabled: true,
        hour: at.hour,
        minute: at.minute,
        weekdays: const <int>{},
        firesAt: at,
      ),
    );
  }

  @override
  Future<void> dismiss(String ruleId) async {
    final base = baseRuleIdOf(ruleId);
    _rampTimer?.cancel();
    await _silenceActive();
    _clearRinging();
    if (_snoozing.remove(base)) {
      await platform.cancel('$base$snoozeSuffix');
    }
    final rule = _ruleById(base);
    if (rule != null && rule.enabled && rule.repeats) {
      await platform.schedule(rule);
    }
  }

  Future<void> dispose() async {
    _rampTimer?.cancel();
    _beepTimer?.cancel();
    _bannerTimer?.cancel();
    await _sub?.cancel();
    await platform.dispose();
    _ringing.dispose();
  }
}
