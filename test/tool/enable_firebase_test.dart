import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/enable_firebase.dart' as tool;
import 'io_capture.dart';

void main() {
  late Directory root;
  late List<List<String>> calls;
  late int flutterExit;

  Future<ProcessResult> fakeFlutter(List<String> args) async {
    calls.add(args);
    return ProcessResult(1, flutterExit, 'flutter out\n', 'flutter err\n');
  }

  Future<({int code, String out, String err})> run(
    List<String> args, {
    Map<String, String> env = const <String, String>{},
  }) async {
    final c = await capture<int>(
      () => tool.runEnable(
        args,
        environment: env,
        flutter: fakeFlutter,
        root: root.path,
      ),
    );
    return (code: c.result, out: c.out, err: c.err);
  }

  File file(String path) => File('${root.path}/$path');

  setUp(() {
    root = Directory.systemTemp.createTempSync('enable_firebase');
    calls = <List<String>>[];
    flutterExit = 0;
    file('pubspec.yaml').writeAsStringSync('name: x\n');
    file('tool/templates/firebase_hook.dart.tpl')
      ..createSync(recursive: true)
      ..writeAsStringSync('real hook');
    file('tool/templates/firebase_hook_stub.dart.tpl')
        .writeAsStringSync('stub');
    Directory('${root.path}/lib/services/telemetry')
        .createSync(recursive: true);
  });
  tearDown(() => root.deleteSync(recursive: true));

  test('enabling adds the package and installs the real hook', () async {
    final r = await run(const <String>[]);
    expect(r.code, 0, reason: r.err);
    expect(calls, <List<String>>[
      <String>[
        'pub',
        'add',
        'linefm_firebase',
        '--path',
        'packages/linefm_firebase',
      ],
    ]);
    expect(
      file('lib/services/telemetry/firebase_hook.dart').readAsStringSync(),
      'real hook',
    );
    expect(r.out, contains('flutter out'));
    expect(r.err, contains('flutter err'));
    expect(r.out, contains('Firebase enabled.'));
  });

  test('--disable removes the package and restores the stub', () async {
    final r = await run(const <String>['--disable']);
    expect(r.code, 0, reason: r.err);
    expect(calls.single, <String>['pub', 'remove', 'linefm_firebase']);
    expect(
      file('lib/services/telemetry/firebase_hook.dart').readAsStringSync(),
      'stub',
    );
    expect(r.out, contains('Firebase disabled, stub restored.'));
  });

  test('outside the project root the script stops', () async {
    file('pubspec.yaml').deleteSync();
    final r = await run(const <String>[]);
    expect(r.code, 1);
    expect(r.err, contains('pubspec.yaml is missing'));
    expect(calls, isEmpty);
  });

  test('a failing flutter command ends the script', () async {
    flutterExit = 3;
    final r = await run(const <String>[]);
    expect(r.code, 1);
    expect(
      r.err,
      contains(
        'flutter pub add linefm_firebase --path '
        'packages/linefm_firebase failed (3).',
      ),
    );
    expect(
      file('lib/services/telemetry/firebase_hook.dart').existsSync(),
      isFalse,
    );
  });

  group('--merge-config', () {
    test('creates config/app.json from the environment', () async {
      final r = await run(
        const <String>['--merge-config'],
        env: <String, String>{
          'FIREBASE_CONFIG_JSON': '{"FIREBASE_API_KEY":"k","OTHER":"ignored","FIREBASE_APP_ID_WEB":2}',
        },
      );
      expect(r.code, 0, reason: r.err);
      final json = jsonDecode(
        file('config/app.json').readAsStringSync(),
      ) as Map<String, Object?>;
      expect(json, <String, Object?>{
        'FIREBASE_API_KEY': 'k',
        'FIREBASE_APP_ID_WEB': 2,
        'FIREBASE_ENABLED': true,
      });
      expect(file('config/app.json').readAsStringSync(), endsWith('}\n'));
      expect(r.out, contains('FIREBASE_* merged into config/app.json.'));
      expect(calls, hasLength(1));
    });

    test('keeps the other values of an existing file', () async {
      file('config/app.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{"APP_ENV":"prod","FIREBASE_API_KEY":"old"}');
      final r = await run(
        const <String>['--merge-config'],
        env: <String, String>{
          'FIREBASE_CONFIG_JSON': '{"FIREBASE_API_KEY":"n"}',
        },
      );
      expect(r.code, 0, reason: r.err);
      final json = jsonDecode(
        file('config/app.json').readAsStringSync(),
      ) as Map<String, Object?>;
      expect(json['APP_ENV'], 'prod');
      expect(json['FIREBASE_API_KEY'], 'n');
    });

    test('rejects a missing, blank, broken or non-object value', () async {
      for (final env in <Map<String, String>>[
        const <String, String>{},
        const <String, String>{'FIREBASE_CONFIG_JSON': '  '},
      ]) {
        final r = await run(const <String>['--merge-config'], env: env);
        expect(r.code, 1);
        expect(r.err, contains('FIREBASE_CONFIG_JSON is not set.'));
      }
      final broken = await run(
        const <String>['--merge-config'],
        env: <String, String>{'FIREBASE_CONFIG_JSON': '{'},
      );
      expect(broken.err, contains('is not valid JSON'));
      final list = await run(
        const <String>['--merge-config'],
        env: <String, String>{'FIREBASE_CONFIG_JSON': '[1]'},
      );
      expect(list.err, contains('must be a JSON object.'));
      expect(calls, isEmpty);
    });
  });

  test('runFlutter starts the given program', () async {
    String? seenExecutable;
    List<String>? seenArguments;
    bool? seenShell;
    final result = await tool.runFlutter(
      <String>['pub', 'get'],
      run:
          (
            String executable,
            List<String> arguments, {
            bool runInShell = false,
          }) async {
            seenExecutable = executable;
            seenArguments = arguments;
            seenShell = runInShell;
            return ProcessResult(1, 0, 'out', 'err');
          },
    );
    expect(result.exitCode, 0);
    expect(seenExecutable, 'flutter');
    expect(seenArguments, <String>['pub', 'get']);
    expect(seenShell, isTrue);
  });

  test('main stops outside a project root with exit code 1', () async {
    final previousCode = exitCode;
    final previousDir = Directory.current;
    file('pubspec.yaml').deleteSync();
    Directory.current = root.path;
    try {
      final c = await capture<void>(() => tool.main(<String>[]));
      expect(exitCode, 1);
      expect(c.err, contains('pubspec.yaml is missing'));
    } finally {
      Directory.current = previousDir;
      exitCode = previousCode;
    }
  });
}
