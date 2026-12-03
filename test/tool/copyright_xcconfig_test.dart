import 'dart:io';

import 'package:test/test.dart';

import '../../tool/copyright_config.dart';
import '../../tool/copyright_xcconfig.dart' hide main;
import '../../tool/copyright_xcconfig.dart' as xcconfig_tool show main;
import 'io_capture.dart';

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

    group('run', () {
      late Directory root;
      setUp(() {
        root = Directory.systemTemp.createTempSync('xcconfig');
        Directory('${root.path}/config').createSync();
        for (final d in outputs) {
          Directory('${root.path}/$d').createSync(recursive: true);
        }
      });
      tearDown(() => root.deleteSync(recursive: true));

      test('writes both runners by default', () async {
        File('${root.path}/config/copyright.yaml')
            .writeAsStringSync('firstYear: 2026\ncontinuing: true\n');
        final c = await capture<int>(
          () => run(
            const <String>[],
            root: root.path,
            environment: const <String, String>{
              'SOURCE_DATE_EPOCH': '1830000000',
            },
          ),
        );
        expect(c.result, 0);
        for (final d in outputs) {
          expect(
            File('${root.path}/$d/Copyright.xcconfig').readAsStringSync(),
            endsWith('LF_COPYRIGHT_YEARS = 2026-2027\n'),
          );
        }
        expect(c.out, contains('Copyright.xcconfig: 2026-2027'));
      });

      test('writes only the given folders', () async {
        File('${root.path}/config/copyright.example.yaml')
            .writeAsStringSync('firstYear: 2026\ncontinuing: false\n');
        final target = Directory('${root.path}/custom')..createSync();
        final c = await capture<int>(
          () => run(
            <String>[target.path],
            root: root.path,
            environment: const <String, String>{},
          ),
        );
        expect(c.result, 0);
        expect(
          File('${target.path}/Copyright.xcconfig').readAsStringSync(),
          contains('LF_COPYRIGHT_YEARS = 2026\n'),
        );
        expect(
          File('${root.path}/${outputs.first}/Copyright.xcconfig').existsSync(),
          isFalse,
        );
      });

      test('a missing configuration is reported with exit code 1', () async {
        final c = await capture<int>(
          () => run(
            const <String>[],
            root: root.path,
            environment: const <String, String>{},
          ),
        );
        expect(c.result, 1);
        expect(c.err, contains('copyright_xcconfig: none of'));
      });
    });

    test('main derives the project folder from the script', () async {
      final previous = exitCode;
      final locate = scriptLocation;
      addTearDown(() {
        exitCode = previous;
        scriptLocation = locate;
      });
      final project = Directory.systemTemp.createTempSync('xcconfig_main');
      addTearDown(() => project.deleteSync(recursive: true));
      Directory('${project.path}/config').createSync();
      File('${project.path}/config/copyright.yaml')
          .writeAsStringSync('firstYear: 2020\ncontinuing: false\n');
      scriptLocation = () => Uri.file('${project.path}/tool/x.dart');
      final out = Directory('${project.path}/out')..createSync();
      final c = await capture<void>(
        () => xcconfig_tool.main(<String>[out.path]),
      );
      expect(exitCode, 0);
      expect(
        File('${out.path}/Copyright.xcconfig').readAsStringSync(),
        contains('LF_COPYRIGHT_YEARS = 2020\n'),
      );
      expect(c.out, contains('Copyright.xcconfig: 2020'));
    });

    test('the default script location is the running script', () {
      expect(scriptLocation(), Platform.script);
    });

    test('the project folder is two levels above the script', () {
      expect(
        projectRootFromScript(Uri.file('/repo/tool/copyright_xcconfig.dart')),
        File(Uri.file('/repo/tool/x').toFilePath()).parent.parent.path,
      );
      expect(projectRootFromScript(Uri.parse('data:text/plain,x')), '.');
    });
  });
}
