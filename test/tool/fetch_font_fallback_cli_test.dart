import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/fetch_font_fallback.dart' as tool;
import '../../tool/web_postbuild.dart' show sha256Hex;
import 'fetch_font_fallback_cli_support.dart';

void main() {
  late FontCliFixture f;
  setUp(() async {
    f = FontCliFixture();
    await f.setUp();
  });
  tearDown(() => f.tearDown());

  group('flutterRoot', () {
    test('FLUTTER_ROOT wins when the folder exists', () {
      final Directory? root = tool.flutterRoot(
        environment: <String, String>{'FLUTTER_ROOT': f.tmp.path},
        executable: f.p('x'),
      );
      expect(root!.path, f.tmp.path);
    });

    test('the Dart executable path leads to the root', () {
      File(f.p('bin/internal/engine.version'))
        ..createSync(recursive: true)
        ..writeAsStringSync('rev');
      final String exe = f.p('bin/cache/dart-sdk/bin/dart');
      for (final Map<String, String> env in <Map<String, String>>[
        const <String, String>{},
        const <String, String>{'FLUTTER_ROOT': ''},
        <String, String>{'FLUTTER_ROOT': f.p('missing')},
      ]) {
        final Directory? root = tool.flutterRoot(
          environment: env,
          executable: exe,
        );
        expect(
          root!.path.replaceAll('\\', '/'),
          f.tmp.path.replaceAll('\\', '/'),
        );
      }
    });

    test('without an engine version file there is no root', () {
      expect(
        tool.flutterRoot(
          environment: const <String, String>{},
          executable: f.p('bin/cache/dart-sdk/bin/dart'),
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
      final String data = f.writeSdk();
      File(f.p('root/bin/internal/engine.version'))
        ..createSync(recursive: true)
        ..writeAsStringSync('abc\n');
      final sdk = tool.readSdk(data, findRoot: () => Directory(f.p('root')));
      expect(sdk.engineRevision, 'abc');
      expect(sdk.fonts.map((x) => x.path), <String>[
        'roboto/v1/r.woff2',
        'notosans/v1/a.woff2',
        'notosanssc/v1/b.woff2',
      ]);
    });

    test('a candidate without Roboto is skipped, none means no Roboto', () {
      final String data = f.writeSdk(roboto: false);
      File(f.p('engine/skwasm/skwasm_impl/font_collection.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('// nothing');
      final none = tool.readSdk(data, findRoot: () => null);
      expect(none.fonts, hasLength(2));
      expect(none.engineRevision, '');
      File(f.p('engine/canvaskit/fonts.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync(robotoLine);
      expect(tool.readSdk(data, findRoot: () => null).fonts, hasLength(3));
    });

    test('without a data path the SDK folder below the root is used', () {
      final File data = File(
        f.p(
          'root/bin/cache/flutter_web_sdk/lib/_engine/engine/'
          'font_fallback_data.dart',
        ),
      )..createSync(recursive: true);
      data.writeAsStringSync(fontData);
      final sdk = tool.readSdk(null, findRoot: () => Directory(f.p('root')));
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
    setUp(() => cache = Directory(f.p('cache'))..createSync());

    Future<List<int>> fetch(
      tool.FallbackFont font, {
      bool useCache = true,
      String? source,
    }) => tool.fetchVerified(
      f.client,
      font,
      source: source ?? f.server.url,
      cache: cache,
      useCache: useCache,
      retryDelay: Duration.zero,
    );

    test('downloads, verifies and caches', () async {
      expect(utf8.decode(await fetch(font)), 'notosans/v1/a.woff2');
      expect(File('${cache.path}/${font.path}').existsSync(), isTrue);
      expect(f.server.hits['notosans/v1/a.woff2'], 1);
      await fetch(font);
      expect(f.server.hits['notosans/v1/a.woff2'], 1, reason: 'cache hit');
    });

    test('a font without a checksum accepts what is cached', () async {
      File('${cache.path}/${font.path}')
        ..createSync(recursive: true)
        ..writeAsStringSync('cached');
      final bytes = await fetch(tool.FallbackFont('n', font.path));
      expect(utf8.decode(bytes), 'cached');
      expect(f.server.hits, isEmpty);
    });

    test('a damaged cache entry is replaced', () async {
      File('${cache.path}/${font.path}')
        ..createSync(recursive: true)
        ..writeAsStringSync('damaged');
      expect(utf8.decode(await fetch(font)), 'notosans/v1/a.woff2');
      expect(f.server.hits['notosans/v1/a.woff2'], 1);
    });

    test('without the cache everything is loaded again', () async {
      await fetch(font);
      await fetch(font, useCache: false);
      expect(f.server.hits['notosans/v1/a.woff2'], 2);
    });

    test('a wrong checksum is an error and not cached', () async {
      f.server.files[font.path] = utf8.encode('tampered');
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

    test('a f.client error is not retried', () async {
      await expectLater(
        fetch(const tool.FallbackFont('n', 'missing.woff2')),
        throwsA(isA<tool.FontFallbackException>()),
      );
      expect(f.server.hits['missing.woff2'], 1);
    });

    test('a f.server error is retried three times', () async {
      f.server.status = 500;
      await expectLater(
        fetch(font),
        throwsA(isA<tool.FontFallbackException>()),
      );
      expect(f.server.hits['notosans/v1/a.woff2'], 3);
    });

    test('a status below 400 that is not 200 is retried as well', () async {
      f.server.status = 304;
      await expectLater(
        fetch(font),
        throwsA(isA<tool.FontFallbackException>()),
      );
      expect(f.server.hits['notosans/v1/a.woff2'], 3);
    });

    test('an unreachable server is retried and reported', () async {
      final String dead = f.server.url;
      await f.server.server.close(force: true);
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
}
