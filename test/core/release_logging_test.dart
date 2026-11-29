import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Release builds must not write diagnostics to the system log: all output
/// goes through `core/logging.dart`, which prints only in debug mode.
void main() {
  test('no debugPrint outside core/logging.dart', () {
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final path = file.path.replaceAll(r'\', '/');
      if (path.endsWith('lib/core/logging.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('debugPrint')) offenders.add('$path:${i + 1}');
      }
    }
    expect(offenders, isEmpty);
  });

  test('core/logging.dart only prints in debug mode', () {
    final source = File('lib/core/logging.dart').readAsStringSync();
    final prints = 'debugPrint('.allMatches(source).length;
    final guards = 'kDebugMode'.allMatches(source).length;
    expect(prints, greaterThan(0));
    expect(guards, greaterThanOrEqualTo(2));
  });
}
