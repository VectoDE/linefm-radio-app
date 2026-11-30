@Timeout(Duration(minutes: 8))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Runs `dart run tool/check_config.dart <file>` on a trustpilot.yaml with
/// [content]; returns the exit code and the combined output.
Future<(int, String)> _check(Directory dir, String content) async {
  final file = File('${dir.path}/trustpilot.yaml')..writeAsStringSync(content);
  final result = await Process.run('dart', <String>[
    'run',
    'tool/check_config.dart',
    file.path,
  ], runInShell: true);
  return (result.exitCode, '${result.stdout}${result.stderr}');
}

const String _valid = '''
# profile
profileUrl: "https://www.trustpilot.com/review/linefm.de"
# unit
businessUnitId: "5419b6a8b0d04a076446a9ad"
# template
templateId: "5419b6a8b0d04a076446a9ad"
''';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('tp_check'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('the example file is valid and fully off', () {
    final text = File('config/trustpilot.example.yaml').readAsStringSync();
    for (final key in <String>['profileUrl', 'businessUnitId', 'templateId']) {
      expect(text, contains('\n$key: ""\n'));
    }
  });

  test('a complete real file passes', () async {
    final (code, out) = await _check(dir, _valid);
    expect(code, 0, reason: out);
  });

  test('an empty real file passes and means off', () async {
    expect((await _check(dir, '')).$1, 0);
    expect((await _check(dir, '# nothing yet\n')).$1, 0);
  });

  test('wrong values are errors', () async {
    final bad = <String, String>{
      'http': _valid.replaceFirst('https://', 'http://'),
      'other host': _valid.replaceFirst('www.trustpilot.com', 'example.org'),
      'no review path': _valid.replaceFirst('/review/linefm.de', '/'),
      'short id': _valid.replaceFirst('5419b6a8b0d04a076446a9ad', '5419'),
      'upper-case id': _valid.replaceFirst(
        '5419b6a8b0d04a076446a9ad',
        '5419B6A8B0D04A076446A9AD',
      ),
      'unknown key': '$_valid\n# extra\nextra: 1\n',
    };
    for (final MapEntry(:key, :value) in bad.entries) {
      final (code, out) = await _check(dir, value);
      expect(code, 1, reason: '$key: $out');
    }
  });

  test('a key without a comment is an error', () async {
    final (code, out) = await _check(
      dir,
      _valid.replaceFirst('# profile\n', ''),
    );
    expect(code, 1, reason: out);
    expect(out, contains('comment'));
  });
}
