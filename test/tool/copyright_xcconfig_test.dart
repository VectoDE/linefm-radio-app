import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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

    test('the year source holds exactly one year', () {
      final text = File('cmake/copyright-first-year.txt').readAsStringSync();
      expect(int.tryParse(text.trim()), isNotNull);
    });
  });
}
