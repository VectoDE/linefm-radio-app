import 'dart:io';

import 'package:test/test.dart';

import '../../tool/copyright_config.dart';
import '../../tool/web_postbuild.dart';

CopyrightConfig parse(String text) => CopyrightConfig.parse(text);

void main() {
  group('CopyrightConfig', () {
    test('fixed year: the build year never extends the line', () {
      final config = parse('firstYear: 2026\ncontinuing: false\n');
      expect(config.years(DateTime.utc(2026, 11, 19)), '2026');
      expect(config.years(DateTime.utc(2031)), '2026');
    });

    test('continuing range: first year up to the build year', () {
      final config = parse('firstYear: 2026\ncontinuing: true\n');
      expect(config.years(DateTime.utc(2026, 11, 19)), '2026');
      expect(config.years(DateTime.utc(2027)), '2026-2027');
      expect(config.years(DateTime.utc(2031)), '2026-2031');
    });

    test('a build year before the first year gives only the first year', () {
      final config = parse('firstYear: 2030\ncontinuing: true\n');
      expect(config.years(DateTime.utc(2026)), '2030');
    });

    test('comments and spacing are accepted', () {
      final config = parse(
        '# note\nfirstYear: 2025 # first\ncontinuing: true\n',
      );
      expect(config.firstYear, 2025);
      expect(config.continuing, isTrue);
    });

    test('invalid values are rejected with a message', () {
      for (final text in <String>[
        'firstYear: 1989\ncontinuing: true\n',
        'firstYear: 2101\ncontinuing: true\n',
        'firstYear: "2026"\ncontinuing: true\n',
        'firstYear: 2026.5\ncontinuing: true\n',
        'firstYear: soon\ncontinuing: true\n',
        'continuing: true\n',
        'firstYear: 2026\ncontinuing: "true"\n',
        'firstYear: 2026\ncontinuing: yes please\n',
        'firstYear: 2026\n',
        'firstYear: 2026\ncontinuing: true\nextra: 1\n',
        'firstYear: 2026\nfirstYear: 2027\ncontinuing: true\n',
        'just text\n',
        '',
        'firstYear: [\n',
      ]) {
        expect(
          () => parse(text),
          throwsA(isA<CopyrightConfigException>()),
          reason: text,
        );
      }
    });

    test('the checked-in example loads and matches the defaults', () {
      final config = CopyrightConfig.parse(
        File('config/copyright.example.yaml').readAsStringSync(),
      );
      expect(config.firstYear, 2026);
      expect(config.continuing, isTrue);
    });

    test('load reads the real file before the example', () {
      final dir = Directory.systemTemp.createTempSync('copyright_cfg');
      addTearDown(() => dir.deleteSync(recursive: true));
      Directory('${dir.path}/config').createSync();
      File('${dir.path}/config/copyright.example.yaml')
          .writeAsStringSync('firstYear: 2026\ncontinuing: true\n');
      expect(CopyrightConfig.load(dir.path).continuing, isTrue);
      File('${dir.path}/config/copyright.yaml')
          .writeAsStringSync('firstYear: 2024\ncontinuing: false\n');
      final real = CopyrightConfig.load(dir.path);
      expect(real.firstYear, 2024);
      expect(real.continuing, isFalse);
    });

    test('load fails when no file exists', () {
      final dir = Directory.systemTemp.createTempSync('copyright_none');
      addTearDown(() => dir.deleteSync(recursive: true));
      expect(
        () => CopyrightConfig.load(dir.path),
        throwsA(isA<CopyrightConfigException>()),
      );
    });
  });

  group('web index.html', () {
    test('the markers hold a readable fallback year, never a placeholder', () {
      final index = File('web/index.html').readAsStringSync();
      final match = RegExp('$copyrightYearsStart(.*?)$copyrightYearsEnd')
          .firstMatch(index);
      expect(match, isNotNull);
      expect(match!.group(1), matches(RegExp(r'^\d{4}$')));
      expect(index, isNot(contains('__COPYRIGHT_YEARS__')));
    });

    test('renderCopyrightYears replaces the range and is repeatable', () {
      const html = 'a ${copyrightYearsStart}2026$copyrightYearsEnd b';
      final once = renderCopyrightYears(html, '2026-2027');
      expect(once, 'a ${copyrightYearsStart}2026-2027$copyrightYearsEnd b');
      expect(renderCopyrightYears(once, '2026-2027'), once);
      expect(
        () => renderCopyrightYears('no markers', '2026'),
        throwsA(isA<PostbuildException>()),
      );
    });
  });
}
