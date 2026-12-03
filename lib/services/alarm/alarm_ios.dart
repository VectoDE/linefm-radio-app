import 'dart:async';

import 'package:flutter/services.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_texts.dart';

/// iOS 26.1 and later: AlarmKit alarm (rings like the Clock app, also in
/// silent mode and Focus) with a "Radio" button that opens
/// `linefm://play?station=slug`. Below iOS 26.1, or when the user declined
/// AlarmKit, the native side falls back to the notification described next.
///
/// Fallback: local notification with system sound (`UNCalendarNotificationTrigger`,
/// hour/minute, weekdays, `repeats: true`). iOS does not start an app at a
/// fixed time; tapping the notification opens `linefm://play?station=slug`
/// and starts the station via the deep link handling. No background
/// audio trick (App Review 2.5.4).
///
/// Dart side of the channel `de.linefm.app/alarm_ios`. The native side (Swift,
/// package P17) must provide the following methods:
///
/// * `requestPermission` -> `bool` (UNUserNotificationCenter, alert + sound)
/// * `schedule` with `{id, hour, minute, weekdays (list of ints)
///   (ISO 1 = Monday, empty = one-time), title: String, body: String,
///   url: String}` -> replaces notifications with this `id` (one
///   identifier `id#weekday` per weekday); sound `UNNotificationSound.default`.
/// * `cancel` with `{id: String}` -> removes all related notifications.
/// * `retain` with `{ids: list of strings}` -> removes all notifications
///   of the app alarm rules whose `id` is not in the list.
/// * `usesAlarmKit` -> `bool`: true when the alarm goes through AlarmKit.
///   `schedule` then also reads `buttonText` (label of the radio button).
class IosAlarmPlatform implements AlarmPlatform {
  IosAlarmPlatform({MethodChannel? channel, this._texts})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'de.linefm.app/alarm_ios';

  final MethodChannel _channel;
  final AlarmTexts? _texts;

  /// Whether the native side rings through AlarmKit (iOS 26.1 and later, not
  /// declined). False when the channel is missing or answers nothing.
  Future<bool> usesAlarmKit() async {
    try {
      return await _channel.invokeMethod<bool>('usesAlarmKit') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Stream<AlarmRing> get rings => const Stream<AlarmRing>.empty();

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
    final texts = _texts ?? AlarmTexts.system();
    // Removed station: like the alarm itself the first of the list.
    final station = alarmStationFor(rule.stationSlug);
    try {
      await _channel.invokeMethod<bool>('requestPermission');
      await _channel.invokeMethod<void>('schedule', <String, Object?>{
        'id': rule.id,
        'hour': rule.hour,
        'minute': rule.minute,
        'weekdays': (rule.weekdays.toList()..sort()),
        'title': texts.title,
        'body': texts.body(station.displayName),
        'url': 'linefm://play?station=${station.slug}',
        'buttonText': texts.radioButton,
      });
    } on MissingPluginException {
      logInfo('Alarm iOS: native channel $channelName missing.');
    }
  }

  @override
  Future<void> cancel(String ruleId) async {
    try {
      await _channel.invokeMethod<void>('cancel', <String, Object?>{
        'id': ruleId,
      });
    } on MissingPluginException {
      logInfo('Alarm iOS: native channel $channelName missing.');
    }
  }

  @override
  Future<void> silence(AlarmRing ring) async {}

  @override
  Future<AlarmRingState> ringState(AlarmRing ring) async =>
      AlarmRingState.ringing;

  @override
  Future<void> removeOrphans(Set<String> knownRuleIds) async {
    try {
      await _channel.invokeMethod<void>('retain', <String, Object?>{
        'ids': knownRuleIds.toList(),
      });
    } on MissingPluginException {
      logInfo('Alarm iOS: native channel $channelName missing.');
    }
  }

  @override
  Future<void> dispose() async {}
}
