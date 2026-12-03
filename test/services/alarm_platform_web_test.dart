import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/services/alarm/alarm_inapp.dart';
import 'package:linefm_radio/services/alarm/alarm_platform_web.dart' as web;
import 'package:linefm_radio/services/alarm/alarm_texts.dart';

void main() {
  test('the browser alarm is the in-app timer', () async {
    final platform = web.createAlarmPlatform(clock: const SystemClock());
    expect(platform, isA<InAppAlarmPlatform>());
    expect(platform.ringsItself, isFalse);
    await platform.dispose();
  });

  test('the browser needs no platform init', () async {
    await expectLater(web.initAlarmPlatform(), completes);
  });

  test('English notification texts carry the station name', () {
    final texts = AlarmTexts.english;
    expect(texts.title, isNotEmpty);
    expect(texts.body('LINEFM'), contains('LINEFM'));
    expect(texts.body('LINEFM'), isNot(AlarmTexts.german.body('LINEFM')));
  });
}
