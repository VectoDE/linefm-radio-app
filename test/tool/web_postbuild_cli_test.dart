// The command line of tool/web_postbuild.dart: option parsing, exit codes and
// the configuration file lookup, on a temporary output folder.
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/web_postbuild.dart' hide main;
import '../../tool/web_postbuild.dart' as postbuild_tool show main;
import 'io_capture.dart';
import 'web_postbuild_helpers.dart';

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('postbuild_cli');
    File('${tmp.path}/web/flutter_bootstrap.js')
      ..createSync(recursive: true)
      ..writeAsStringSync(bootstrap());
    File('${tmp.path}/web/main.dart.js').writeAsStringSync('js');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  String web() => '${tmp.path}/web';

  Future<Captured<int>> cli(
    List<String> args, {
    String defaultConfig = 'none.json',
  }) => capture<int>(
    () => runCli(<String>[
      '--no-precompress',
      '--deploy-dir',
      '${tmp.path}/none',
      '--hosting-out',
      '${tmp.path}/out',
      ...args,
    ], defaultConfig: '${tmp.path}/$defaultConfig'),
  );

  group('runCli', () {
    test('a run with every option reports the written hosting files', () async {
      File('${tmp.path}/deploy/cloudflare/_headers')
        ..createSync(recursive: true)
        ..writeAsStringSync('h $cspPlaceholder');
      File('${tmp.path}/app.json').writeAsStringSync('{"GSC_VERIFICATION":""}');
      final c = await cli(<String>[
        web(),
        '--config',
        '${tmp.path}/app.json',
        '--csp-connect-extra',
        'https://t.example',
        '--targets',
        ' cloudflare , none,',
        '--deploy-dir',
        '${tmp.path}/deploy',
        '--hosting-out',
        '${tmp.path}/out',
        '--base-url',
        'https://app.example',
        '--gsc',
        'token',
        '--keep-debug',
      ]);
      expect(c.result, 0, reason: c.err);
      expect(c.out, contains('web_postbuild: done (2 hosting files written)'));
      expect(
        File('${web()}/_headers').readAsStringSync(),
        'h https://t.example',
      );
    });

    test(
      'defaults: no targets file, configuration from the default path',
      () async {
        File('${tmp.path}/default.json').writeAsStringSync('{}');
        final c = await cli(<String>[web()], defaultConfig: 'default.json');
        expect(c.result, 0, reason: c.err);
        expect(c.out, contains('done (0 hosting files written)'));
      },
    );

    test('without a configuration file the defaults apply', () async {
      final c = await cli(<String>[web(), '--targets', 'none']);
      expect(c.result, 0, reason: c.err);
    });

    test('a missing explicit configuration file is an error', () async {
      final c = await cli(<String>[web(), '--config', '${tmp.path}/no.json']);
      expect(c.result, 1);
      expect(c.err, contains('web_postbuild: Configuration'));
      expect(c.err, contains('not found'));
    });

    test('--strict turns a missing fallback font into exit code 1', () async {
      final c = await cli(<String>[web(), '--strict']);
      expect(c.result, 1);
      expect(c.err, contains('no fallback fonts'));
    });

    test('a missing option value is reported, not thrown', () async {
      final c = await cli(<String>[web(), '--gsc']);
      expect(c.result, 1);
      expect(c.err, contains('value for --gsc is missing'));
    });

    test('unknown options and a missing folder give exit code 64', () async {
      final unknown = await cli(<String>[web(), '--bogus']);
      expect(unknown.result, 64);
      expect(unknown.err, contains('Unknown option --bogus'));
      final none = await cli(<String>[]);
      expect(none.result, 64);
      expect(none.err, contains('Usage: dart run tool/web_postbuild.dart'));
    });

    test('main sets the exit code', () async {
      final previous = exitCode;
      addTearDown(() => exitCode = previous);
      await capture<void>(() => postbuild_tool.main(<String>['--bogus']));
      expect(exitCode, 64);
    });
  });
}
