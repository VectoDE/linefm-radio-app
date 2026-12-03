import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/fetch_font_fallback.dart' as tool;
import '../../tool/web_postbuild.dart' show sha256Hex;
import 'io_capture.dart';

const String _robotoLine =
    "String _robotoUrl = '\${configuration.fontFallbackBaseUrl}"
    "roboto/v1/r.woff2';";

const String _fontData = '''
List<NotoFont> getFallbackFontList() => <NotoFont>[
  NotoFont('Noto Sans', 'notosans/v1/a.woff2', index: 0),
  NotoFont('Noto Sans SC', 'notosanssc/v1/b.woff2', index: 1),
];
''';

/// A loopback server that serves [files] and counts the requests per path.
class _Server {
  _Server(this.server) {
    server.listen((HttpRequest request) {
      final String path = request.uri.path.substring(1);
      hits[path] = (hits[path] ?? 0) + 1;
      final int? forced = status;
      if (forced != null) {
        request.response.statusCode = forced;
      } else if (files.containsKey(path)) {
        request.response.add(files[path]!);
      } else {
        request.response.statusCode = 404;
      }
      request.response.close();
    });
  }

  final HttpServer server;
  final Map<String, List<int>> files = <String, List<int>>{};
  final Map<String, int> hits = <String, int>{};
  int? status;

  String get url => 'http://127.0.0.1:${server.port}/';
}

void main() {
  late Directory tmp;
  late _Server server;
  late HttpClient client;

  String p(String name) => '${tmp.path}/$name';

  /// Writes a fake SDK (font list, Roboto in canvaskit) and returns the path of
  /// the font list file.
  String writeSdk({String data = _fontData, bool roboto = true}) {
    final File f = File(p('engine/font_fallback_data.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync(data);
    if (roboto) {
      File(p('engine/canvaskit/fonts.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync(_robotoLine);
    }
    return f.path;
  }

  /// Writes a lock file for the served fonts and returns its path.
  String writeLock({String? source, bool withRoboto = false}) {
    final List<tool.FallbackFont> fonts = <tool.FallbackFont>[
      for (final (String name, String path) in <(String, String)>[
        ('Noto Sans', 'notosans/v1/a.woff2'),
        ('Noto Sans SC', 'notosanssc/v1/b.woff2'),
        if (withRoboto) ('Roboto', 'roboto/v1/r.woff2'),
      ])
        tool.FallbackFont(
          name,
          path,
          sha256: sha256Hex(utf8.encode(path)),
          bytes: path.length,
        ),
    ];
    final File f = File(p('lock.json'))
      ..writeAsStringSync(
        tool.encodeLock(
          engineRevision: 'rev',
          source: source ?? server.url,
          fonts: fonts,
        ),
      );
    return f.path;
  }

  Future<({int code, String out, String err})> cli(List<String> args) async {
    final c = await capture<int>(() => tool.runCli(args));
    return (code: c.result, out: c.out, err: c.err);
  }

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('fff_cli');
    server = _Server(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    for (final String path in <String>[
      'notosans/v1/a.woff2',
      'notosanssc/v1/b.woff2',
      'roboto/v1/r.woff2',
    ]) {
      server.files[path] = utf8.encode(path);
    }
    client = HttpClient();
  });
  tearDown(() async {
    client.close(force: true);
    await server.server.close(force: true);
    tmp.deleteSync(recursive: true);
  });

  group('flutterRoot', () {
    test('FLUTTER_ROOT wins when the folder exists', () {
      final Directory? root = tool.flutterRoot(
        environment: <String, String>{'FLUTTER_ROOT': tmp.path},
        executable: p('x'),
      );
      expect(root!.path, tmp.path);
    });

    test('the Dart executable path leads to the root', () {
      File(p('bin/internal/engine.version'))
        ..createSync(recursive: true)
        ..writeAsStringSync('rev');
      final String exe = p('bin/cache/dart-sdk/bin/dart');
      for (final Map<String, String> env in <Map<String, String>>[
        const <String, String>{},
        const <String, String>{'FLUTTER_ROOT': ''},
        <String, String>{'FLUTTER_ROOT': p('missing')},
      ]) {
        final Directory? root = tool.flutterRoot(
          environment: env,
          executable: exe,
        );
        expect(
          root!.path.replaceAll('\\', '/'),
          tmp.path.replaceAll('\\', '/'),
        );
      }
    });

    test('without an engine version file there is no root', () {
      expect(
        tool.flutterRoot(
          environment: const <String, String>{},
          executable: p('bin/cache/dart-sdk/bin/dart'),
        ),
        isNull,
      );
    });

    test('the running process has a Flutter root', () {
      expect(tool.flutterRoot(), isNotNull);
    });
  });

  group('readSdk', () {
    test('reads the fonts, Roboto and the engine revision', () {
      final String data = writeSdk();
      File(p('root/bin/internal/engine.version'))
        ..createSync(recursive: true)
        ..writeAsStringSync('abc\n');
      final sdk = tool.readSdk(data, findRoot: () => Directory(p('root')));
      expect(sdk.engineRevision, 'abc');
      expect(sdk.fonts.map((f) => f.path), <String>[
        'roboto/v1/r.woff2',
        'notosans/v1/a.woff2',
        'notosanssc/v1/b.woff2',
      ]);
    });

    test('a candidate without Roboto is skipped, none means no Roboto', () {
      final String data = writeSdk(roboto: false);
      File(p('engine/skwasm/skwasm_impl/font_collection.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('// nothing');
      final none = tool.readSdk(data, findRoot: () => null);
      expect(none.fonts, hasLength(2));
      expect(none.engineRevision, '');
      File(p('engine/canvaskit/fonts.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync(_robotoLine);
      expect(tool.readSdk(data, findRoot: () => null).fonts, hasLength(3));
    });

    test('without a data path the SDK folder below the root is used', () {
      final File data = File(
        p(
          'root/bin/cache/flutter_web_sdk/lib/_engine/engine/'
          'font_fallback_data.dart',
        ),
      )..createSync(recursive: true);
      data.writeAsStringSync(_fontData);
      final sdk = tool.readSdk(null, findRoot: () => Directory(p('root')));
      expect(sdk.fonts, hasLength(2));
    });

    test('a missing font list is an error', () {
      expect(
        () => tool.readSdk(null, findRoot: () => null),
        throwsA(
          isA<tool.FontFallbackException>().having(
            (e) => e.message,
            'message',
            contains('not found'),
          ),
        ),
      );
    });

    test('the default root search finds the real SDK data or reports it', () {
      expect(
        () => tool.readSdk(null),
        anyOf(returnsNormally, throwsA(isA<tool.FontFallbackException>())),
      );
    });
  });

  group('fetchVerified', () {
    final tool.FallbackFont font = tool.FallbackFont(
      'Noto Sans',
      'notosans/v1/a.woff2',
      sha256: sha256Hex(utf8.encode('notosans/v1/a.woff2')),
    );
    late Directory cache;
    setUp(() => cache = Directory(p('cache'))..createSync());

    Future<List<int>> fetch(
      tool.FallbackFont f, {
      bool useCache = true,
      String? source,
    }) => tool.fetchVerified(
      client,
      f,
      source: source ?? server.url,
      cache: cache,
      useCache: useCache,
      retryDelay: Duration.zero,
    );

    test('downloads, verifies and caches', () async {
      expect(utf8.decode(await fetch(font)), 'notosans/v1/a.woff2');
      expect(File('${cache.path}/${font.path}').existsSync(), isTrue);
      expect(server.hits['notosans/v1/a.woff2'], 1);
      await fetch(font);
      expect(server.hits['notosans/v1/a.woff2'], 1, reason: 'cache hit');
    });

    test('a font without a checksum accepts what is cached', () async {
      File('${cache.path}/${font.path}')
        ..createSync(recursive: true)
        ..writeAsStringSync('cached');
      final bytes = await fetch(tool.FallbackFont('n', font.path));
      expect(utf8.decode(bytes), 'cached');
      expect(server.hits, isEmpty);
    });

    test('a damaged cache entry is replaced', () async {
      File('${cache.path}/${font.path}')
        ..createSync(recursive: true)
        ..writeAsStringSync('damaged');
      expect(utf8.decode(await fetch(font)), 'notosans/v1/a.woff2');
      expect(server.hits['notosans/v1/a.woff2'], 1);
    });

    test('without the cache everything is loaded again', () async {
      await fetch(font);
      await fetch(font, useCache: false);
      expect(server.hits['notosans/v1/a.woff2'], 2);
    });

    test('a wrong checksum is an error and not cached', () async {
      server.files[font.path] = utf8.encode('tampered');
      await expectLater(
        fetch(font),
        throwsA(
          isA<tool.FontFallbackException>().having(
            (e) => e.message,
            'message',
            contains('Checksum mismatch'),
          ),
        ),
      );
      expect(File('${cache.path}/${font.path}').existsSync(), isFalse);
    });

    test('a client error is not retried', () async {
      await expectLater(
        fetch(const tool.FallbackFont('n', 'missing.woff2')),
        throwsA(isA<tool.FontFallbackException>()),
      );
      expect(server.hits['missing.woff2'], 1);
    });

    test('a server error is retried three times', () async {
      server.status = 500;
      await expectLater(
        fetch(font),
        throwsA(isA<tool.FontFallbackException>()),
      );
      expect(server.hits['notosans/v1/a.woff2'], 3);
    });

    test('a status below 400 that is not 200 is retried as well', () async {
      server.status = 304;
      await expectLater(
        fetch(font),
        throwsA(isA<tool.FontFallbackException>()),
      );
      expect(server.hits['notosans/v1/a.woff2'], 3);
    });

    test('an unreachable server is retried and reported', () async {
      final String dead = server.url;
      await server.server.close(force: true);
      await expectLater(
        fetch(font, source: dead),
        throwsA(
          isA<tool.FontFallbackException>().having(
            (e) => e.message,
            'message',
            contains('Download failed'),
          ),
        ),
      );
    });
  });

  group('runCli arguments', () {
    test('an option without a value throws', () async {
      await expectLater(
        tool.runCli(<String>['--lock']),
        throwsA(isA<tool.FontFallbackException>()),
      );
    });

    test('unknown options and bad groups return 64', () async {
      expect((await cli(<String>['--nope'])).code, 64);
      final bad = await cli(<String>['--groups', 'core,emoji', tmp.path]);
      expect(bad.code, 64);
      expect(bad.err, contains('--groups only allows core and cjk'));
    });

    test('without a target folder the usage is shown', () async {
      final r = await cli(<String>['--strict']);
      expect(r.code, 64);
      expect(r.err, contains('Usage:'));
    });

    test('a missing web folder and a missing license are errors', () async {
      final noWeb = await cli(<String>[p('web')]);
      expect(noWeb.code, 1);
      expect(noWeb.err, contains('does not exist'));
      final web = Directory(p('web'))..createSync();
      final noLicense = await cli(<String>[
        web.path,
        '--license',
        p('OFL.txt'),
      ]);
      expect(noLicense.code, 1);
      expect(noLicense.err, contains('is missing'));
    });
  });

  group('--update-lock', () {
    test('writes the lock file from the SDK and the network', () async {
      final String data = writeSdk();
      final r = await cli(<String>[
        '--update-lock',
        '--sdk-data',
        data,
        '--lock',
        p('out.lock.json'),
        '--cache',
        p('cache'),
        '--source',
        server.url,
      ]);
      expect(r.code, 0, reason: r.err);
      final lock = tool.parseLock(File(p('out.lock.json')).readAsStringSync());
      expect(lock.fonts.map((f) => f.path), contains('roboto/v1/r.woff2'));
      expect(lock.source, server.url);
      expect(r.out, contains('written with 3 files'));
    });

    test('an empty SDK list needs no download and keeps the default', () async {
      final String data = writeSdk(data: '// no fonts', roboto: false);
      final r = await cli(<String>[
        '--update-lock',
        '--sdk-data',
        data,
        '--lock',
        p('out.lock.json'),
      ]);
      expect(r.code, 0, reason: r.err);
      expect(
        tool.parseLock(File(p('out.lock.json')).readAsStringSync()).source,
        tool.defaultSource,
      );
    });

    test('an unsafe path in the SDK list is an error', () async {
      final String data = writeSdk(
        data: "NotoFont('x', '../evil.woff2', index: 0)",
        roboto: false,
      );
      final r = await cli(<String>[
        '--update-lock',
        '--sdk-data',
        data,
        '--lock',
        p('out.lock.json'),
      ]);
      expect(r.code, 1);
      expect(r.err, contains('invalid path in the SDK'));
    });
  });

  group('--check-sdk', () {
    test('a matching lock file passes', () async {
      final String data = writeSdk();
      final String lock = writeLock(withRoboto: true);
      final r = await cli(<String>[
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
      final String data = writeSdk();
      final String lock = writeLock();
      final r = await cli(<String>[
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
      web = Directory(p('web'))..createSync();
      ofl = File(p('OFL.txt'))
        ..writeAsStringSync('head\nThis Font Software is licensed under x');
    });

    List<String> args(String lock, {List<String> extra = const <String>[]}) =>
        <String>[
          web.path,
          '--lock',
          lock,
          '--cache',
          p('cache'),
          '--license',
          ofl.path,
          '--sdk-data',
          writeSdk(),
          ...extra,
        ];

    test('places the files of both groups and the license', () async {
      final r = await cli(args(writeLock(withRoboto: true)));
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
        final String lock = writeLock(
          withRoboto: true,
          source: 'http://127.0.0.1:9/',
        );
        final r = await cli(
          args(
            lock,
            extra: <String>['--groups', ' core ,', '--source', server.url],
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
        final String lock = writeLock();
        final soft = await cli(args(lock));
        expect(soft.code, 0, reason: soft.err);
        expect(soft.err, contains('note: Lock file does not match'));
        final strict = await cli(args(lock, extra: <String>['--strict']));
        expect(strict.code, 1);
        expect(strict.err, contains('Lock file does not match'));
      },
    );

    test('an unreadable SDK is a note, or an error with --strict', () async {
      final String lock = writeLock(withRoboto: true);
      final List<String> noSdk = <String>[
        web.path,
        '--lock',
        lock,
        '--cache',
        p('cache'),
        '--license',
        ofl.path,
        '--sdk-data',
        p('nowhere/font_fallback_data.dart'),
      ];
      final soft = await cli(noSdk);
      expect(soft.code, 0, reason: soft.err);
      expect(soft.err, contains('note:'));
      final strict = await cli(<String>[...noSdk, '--strict']);
      expect(strict.code, 1);
    });

    test('a failing download ends with exit code 1', () async {
      final String lock = writeLock(withRoboto: true);
      server.files.remove('notosans/v1/a.woff2');
      final r = await cli(args(lock));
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
