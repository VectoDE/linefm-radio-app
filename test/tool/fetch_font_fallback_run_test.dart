import 'dart:io';

import 'package:test/test.dart';

import '../../tool/fetch_font_fallback.dart' as tool;
import 'fetch_font_fallback_cli_support.dart';
import 'io_capture.dart';

void main() {
  late FontCliFixture f;
  setUp(() async {
    f = FontCliFixture();
    await f.setUp();
  });
  tearDown(() => f.tearDown());

  group('runCli arguments', () {
    test('an option without a value throws', () async {
      await expectLater(
        tool.runCli(<String>['--lock']),
        throwsA(isA<tool.FontFallbackException>()),
      );
    });

    test('unknown options and bad groups return 64', () async {
      expect((await f.cli(<String>['--nope'])).code, 64);
      final bad = await f.cli(<String>['--groups', 'core,emoji', f.tmp.path]);
      expect(bad.code, 64);
      expect(bad.err, contains('--groups only allows core and cjk'));
    });

    test('without a target folder the usage is shown', () async {
      final r = await f.cli(<String>['--strict']);
      expect(r.code, 64);
      expect(r.err, contains('Usage:'));
    });

    test('a missing web folder and a missing license are errors', () async {
      final noWeb = await f.cli(<String>[f.p('web')]);
      expect(noWeb.code, 1);
      expect(noWeb.err, contains('does not exist'));
      final web = Directory(f.p('web'))..createSync();
      final noLicense = await f.cli(<String>[
        web.path,
        '--license',
        f.p('OFL.txt'),
      ]);
      expect(noLicense.code, 1);
      expect(noLicense.err, contains('is missing'));
    });
  });

  group('--update-lock', () {
    test('writes the lock file from the SDK and the network', () async {
      final String data = f.writeSdk();
      final r = await f.cli(<String>[
        '--update-lock',
        '--sdk-data',
        data,
        '--lock',
        f.p('out.lock.json'),
        '--cache',
        f.p('cache'),
        '--source',
        f.server.url,
      ]);
      expect(r.code, 0, reason: r.err);
      final lock = tool.parseLock(
        File(f.p('out.lock.json')).readAsStringSync(),
      );
      expect(lock.fonts.map((x) => x.path), contains('roboto/v1/r.woff2'));
      expect(lock.source, f.server.url);
      expect(r.out, contains('written with 3 files'));
    });

    test('an empty SDK list needs no download and keeps the default', () async {
      final String data = f.writeSdk(data: '// no fonts', roboto: false);
      final r = await f.cli(<String>[
        '--update-lock',
        '--sdk-data',
        data,
        '--lock',
        f.p('out.lock.json'),
      ]);
      expect(r.code, 0, reason: r.err);
      expect(
        tool.parseLock(File(f.p('out.lock.json')).readAsStringSync()).source,
        tool.defaultSource,
      );
    });

    test('an unsafe path in the SDK list is an error', () async {
      final String data = f.writeSdk(
        data: "NotoFont('x', '../evil.woff2', index: 0)",
        roboto: false,
      );
      final r = await f.cli(<String>[
        '--update-lock',
        '--sdk-data',
        data,
        '--lock',
        f.p('out.lock.json'),
      ]);
      expect(r.code, 1);
      expect(r.err, contains('invalid path in the SDK'));
    });
  });

  group('--check-sdk', () {
    test('a matching lock file passes', () async {
      final String data = f.writeSdk();
      final String lock = f.writeLock(withRoboto: true);
      final r = await f.cli(<String>[
        '--check-sdk',
        '--sdk-data',
        data,
        '--lock',
        lock,
      ]);
      expect(r.code, 0, reason: r.err);
      expect(r.out, contains('matches the SDK'));
    });

    test('a different lock file fails', () async {
      final String data = f.writeSdk();
      final String lock = f.writeLock();
      final r = await f.cli(<String>[
        '--check-sdk',
        '--sdk-data',
        data,
        '--lock',
        lock,
      ]);
      expect(r.code, 1);
      expect(r.err, contains('1 new in the SDK'));
    });
  });

  group('fetching', () {
    late Directory web;
    late File ofl;
    setUp(() {
      web = Directory(f.p('web'))..createSync();
      ofl = File(f.p('OFL.txt'))
        ..writeAsStringSync('head\nThis Font Software is licensed under x');
    });

    List<String> args(String lock, {List<String> extra = const <String>[]}) =>
        <String>[
          web.path,
          '--lock',
          lock,
          '--cache',
          f.p('cache'),
          '--license',
          ofl.path,
          '--sdk-data',
          f.writeSdk(),
          ...extra,
        ];

    test('places the files of both groups and the license', () async {
      final r = await f.cli(args(f.writeLock(withRoboto: true)));
      expect(r.code, 0, reason: r.err);
      final String base = '${web.path}/${tool.fallbackSubdir}';
      expect(File('$base/notosans/v1/a.woff2').existsSync(), isTrue);
      expect(File('$base/notosanssc/v1/b.woff2').existsSync(), isTrue);
      expect(File('$base/OFL.txt').readAsStringSync(), contains('Noto fonts'));
      expect(r.out, contains('3 files'));
      expect(r.err, isEmpty);
    });

    test(
      '--groups core leaves the CJK files out, --source overrides',
      () async {
        final String lock = f.writeLock(
          withRoboto: true,
          source: 'http://127.0.0.1:9/',
        );
        final r = await f.cli(
          args(
            lock,
            extra: <String>['--groups', ' core ,', '--source', f.server.url],
          ),
        );
        expect(r.code, 0, reason: r.err);
        final String base = '${web.path}/${tool.fallbackSubdir}';
        expect(File('$base/notosanssc/v1/b.woff2').existsSync(), isFalse);
        expect(File('$base/notosans/v1/a.woff2').existsSync(), isTrue);
      },
    );

    test(
      'a lock file that differs from the SDK is a note, or an error',
      () async {
        final String lock = f.writeLock();
        final soft = await f.cli(args(lock));
        expect(soft.code, 0, reason: soft.err);
        expect(soft.err, contains('note: Lock file does not match'));
        final strict = await f.cli(args(lock, extra: <String>['--strict']));
        expect(strict.code, 1);
        expect(strict.err, contains('Lock file does not match'));
      },
    );

    test('an unreadable SDK is a note, or an error with --strict', () async {
      final String lock = f.writeLock(withRoboto: true);
      final List<String> noSdk = <String>[
        web.path,
        '--lock',
        lock,
        '--cache',
        f.p('cache'),
        '--license',
        ofl.path,
        '--sdk-data',
        f.p('nowhere/font_fallback_data.dart'),
      ];
      final soft = await f.cli(noSdk);
      expect(soft.code, 0, reason: soft.err);
      expect(soft.err, contains('note:'));
      final strict = await f.cli(<String>[...noSdk, '--strict']);
      expect(strict.code, 1);
    });

    test('a failing download ends with exit code 1', () async {
      final String lock = f.writeLock(withRoboto: true);
      f.server.files.remove('notosans/v1/a.woff2');
      final r = await f.cli(args(lock));
      expect(r.code, 1);
      expect(r.err, contains('Download failed'));
    });
  });

  test('main stores the exit code', () async {
    final int previous = exitCode;
    addTearDown(() => exitCode = previous);
    await capture<void>(() => tool.main(<String>['--nope']));
    expect(exitCode, 64);
  });
}
