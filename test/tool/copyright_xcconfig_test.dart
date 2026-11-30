import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/copyright_config.dart';
import '../../tool/copyright_xcconfig.dart';

void main() {
  group('copyright_xcconfig', () {
    test('copyrightYears: first year up to the build year', () {
      expect(copyrightYears(2026, DateTime.utc(2026, 11, 19)), '2026');
      expect(copyrightYears(2026, DateTime.utc(2027)), '2026-2027');
    });

    test('buildDate honours SOURCE_DATE_EPOCH', () {
      final date = buildDate(const <String, String>{
        'SOURCE_DATE_EPOCH': '1830000000',
      });
      expect(date.toUtc().year, 2027);
      expect(buildDate(const <String, String>{}).year, greaterThan(2025));
    });

    test('copyrightYears: a fixed year ignores the build year', () {
      expect(
        copyrightYears(2026, DateTime.utc(2030), continuing: false),
        '2026',
      );
    });

    test('the settings file is valid', () {
      final text = File('config/copyright.example.yaml').readAsStringSync();
      expect(CopyrightConfig.parse(text).firstYear, 2026);
    });
  });
}
