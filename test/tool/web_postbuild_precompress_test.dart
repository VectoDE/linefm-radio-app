import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/web_postbuild.dart';
import 'io_capture.dart';
import 'web_postbuild_helpers.dart';

void main() {
  group('precompressWeb', () {
    late Directory web;
    setUp(() => web = Directory.systemTemp.createTempSync('precompress'));
    tearDown(() => web.deleteSync(recursive: true));

    File put(String rel, String content) => File('${web.path}/$rel')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);

    test('writes smaller .gz/.br sidecars for large compressible files', () {
      final big = 'flutter ' * 2000;
      put('main.0123abcd.dart.mjs', big);
      put('assets/NOTICES', big);
      put('icons/logo.png', big);
      put('small.js', 'x');
      put('stale.js.gz', 'old');

      precompressWeb(web);

      final gz = File('${web.path}/main.0123abcd.dart.mjs.gz');
      expect(gz.existsSync(), isTrue);
      expect(utf8.decode(gzip.decode(gz.readAsBytesSync())), big);
      expect(File('${web.path}/assets/NOTICES.gz').existsSync(), isTrue);
      expect(File('${web.path}/icons/logo.png.gz').existsSync(), isFalse);
      expect(File('${web.path}/small.js.gz').existsSync(), isFalse);
      expect(File('${web.path}/stale.js.gz').existsSync(), isFalse);
      final br = File('${web.path}/main.0123abcd.dart.mjs.br');
      if (br.existsSync()) {
        expect(br.lengthSync(), lessThan(gz.lengthSync()));
      }
    });

    test('without brotli only .gz files are written', () {
      put('main.dart.mjs', 'flutter ' * 2000);
      expect(precompressWeb(web, brotli: false), 1);
      expect(File('${web.path}/main.dart.mjs.gz').existsSync(), isTrue);
      expect(File('${web.path}/main.dart.mjs.br').existsSync(), isFalse);
    });

    test('nothing to compress is no brotli error', () {
      put('small.js', 'x');
      expect(precompressWeb(web), 0);
    });

    test('a missing node only warns', () async {
      put('main.dart.mjs', 'flutter ' * 2000);
      final c = await capture<int>(
        () => precompressWeb(
          web,
          node: (List<String> args) =>
              throw const ProcessException('node', <String>[]),
        ),
      );
      expect(c.result, 1, reason: 'only the .gz file');
      expect(c.err, contains('node not available'));
      expect(File('${web.path}/main.dart.mjs.br').existsSync(), isFalse);
    });

    test('a failing node run is reported', () async {
      put('main.dart.mjs', 'flutter ' * 2000);
      final c = await capture<int>(
        () => precompressWeb(
          web,
          node: (List<String> args) => ProcessResult(1, 3, '', 'boom'),
        ),
      );
      expect(c.result, 1);
      expect(c.err, contains('node/brotli: boom'));
      expect(c.err, contains('node not available'));
    });

    test('sidecars stay out of the asset manifest', () {
      put('flutter_bootstrap.js', bootstrap());
      put('main.dart.mjs', 'flutter ' * 2000);
      final opts = PostbuildOptions(
        webDir: web,
        deployDir: '${web.path}/none',
        targets: const <String>{},
      );
      runPostbuild(opts);
      runPostbuild(opts);
      final manifest = File('${web.path}/asset-manifest.txt')
          .readAsStringSync();
      expect(manifest, isNot(contains('.gz')));
      expect(manifest, isNot(contains('.br')));
      expect(
        web.listSync().whereType<File>().where((f) => f.path.endsWith('.gz')),
        isNotEmpty,
      );
      runPostbuild(
        PostbuildOptions(
          webDir: web,
          deployDir: '${web.path}/none',
          targets: const <String>{},
          precompress: false,
        ),
      );
      expect(
        web
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => isPrecompressedSidecar(f.path)),
        isEmpty,
      );
    });
  });
}
