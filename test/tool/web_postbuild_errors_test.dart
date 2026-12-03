// Failure and edge paths of tool/web_postbuild.dart: every guard of
// runPostbuild, the small pure helpers and the app link files.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/web_postbuild.dart';
import 'io_capture.dart';
import 'web_postbuild_helpers.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('postbuild_err'));
  tearDown(() => tmp.deleteSync(recursive: true));

  void write(String path, String content) => File('${tmp.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  void mini() {
    write('web/flutter_bootstrap.js', bootstrap());
    write('web/main.dart.js', 'js');
  }

  PostbuildOptions opts({
    bool strict = false,
    bool keepDebug = false,
    Set<String> targets = const <String>{},
  }) => PostbuildOptions(
    webDir: Directory('${tmp.path}/web'),
    deployDir: '${tmp.path}/deploy',
    hostingOut: '${tmp.path}/hosting',
    targets: targets,
    strict: strict,
    keepDebug: keepDebug,
    precompress: false,
  );

  Matcher failsWith(String text) => throwsA(
    isA<PostbuildException>().having(
      (PostbuildException e) => e.message,
      'message',
      contains(text),
    ),
  );

  group('runPostbuild guards', () {
    test('a missing output folder and a missing bootstrap are reported', () {
      expect(() => runPostbuild(opts()), failsWith('does not exist'));
      Directory('${tmp.path}/web').createSync();
      expect(() => runPostbuild(opts()), failsWith('flutter_bootstrap.js'));
    });

    test('placeholders in security.txt abort only with --strict', () async {
      mini();
      write('web/.well-known/security.txt', 'Contact: {{CONTACT}}');
      expect(
        () => runPostbuild(opts(strict: true)),
        failsWith('security.txt still contains placeholders'),
      );
      final c = await capture<void>(() => runPostbuild(opts()));
      expect(c.err, contains('note: .well-known/security.txt'));
    });

    test('missing fallback fonts abort only with --strict', () {
      mini();
      expect(
        () => runPostbuild(opts(strict: true)),
        failsWith('no fallback fonts'),
      );
    });

    test('a bootstrap without the engine revision is rejected', () {
      write(
        'web/flutter_bootstrap.js',
        bootstrap().replaceAll('"engineRevision":"$engineRev"', ''),
      );
      expect(() => runPostbuild(opts()), failsWith('engineRevision'));
    });

    test('an unedited bootstrap needs the custom marker or a done rename', () {
      write(
        'web/flutter_bootstrap.js',
        bootstrap().replaceFirst(canvasKitMarker, ''),
      );
      expect(() => runPostbuild(opts()), failsWith('Marker'));
    });

    test('the marker without any main.dart.* is rejected', () {
      write('web/flutter_bootstrap.js', bootstrap());
      expect(() => runPostbuild(opts()), failsWith('no main.dart.* found'));
    });

    test('an existing hashed target is replaced by the new build', () {
      mini();
      final hash = sha256Hex(utf8.encode('js')).substring(0, 8);
      write('web/main.$hash.dart.js', 'old');
      runPostbuild(opts());
      expect(
        File('${tmp.path}/web/main.$hash.dart.js').readAsStringSync(),
        'js',
      );
      expect(File('${tmp.path}/web/main.dart.js').existsSync(), isFalse);
    });
  });

  group('runPostbuild steps', () {
    test('sitemap.xml gets the build date as lastmod', () {
      mini();
      write('web/sitemap.xml', '<urlset><lastmod>old</lastmod></urlset>');
      runPostbuild(opts());
      expect(
        File('${tmp.path}/web/sitemap.xml').readAsStringSync(),
        matches(RegExp(r'<lastmod>\d{4}-\d{2}-\d{2}</lastmod>')),
      );
    });

    test('binary hosting files are copied byte for byte', () {
      mini();
      write('deploy/cloudflare/_headers', 'h');
      File('${tmp.path}/deploy/cloudflare/logo.png')
          .writeAsBytesSync(<int>[0, 255, 1, 128]);
      final written = runPostbuild(opts(targets: const <String>{'cloudflare'}));
      expect(
        File('${tmp.path}/hosting/cloudflare/logo.png').readAsBytesSync(),
        <int>[0, 255, 1, 128],
      );
      expect(written, contains('${tmp.path}/hosting/cloudflare/logo.png'));
    });

    test('debug ballast is removed unless --keep-debug', () {
      void fixture() {
        mini();
        write('web/flutter.js', 'f');
        write('web/canvaskit/skwasm.js.symbols', 's');
        write('web/canvaskit/webparagraph/w.js', 'w');
      }

      fixture();
      runPostbuild(opts());
      expect(File('${tmp.path}/web/flutter.js').existsSync(), isFalse);
      final ck = '${tmp.path}/web/canvaskit/$engineRev';
      expect(File('$ck/skwasm.js.symbols').existsSync(), isFalse);
      expect(Directory('$ck/webparagraph').existsSync(), isFalse);

      tmp.deleteSync(recursive: true);
      tmp.createSync();
      fixture();
      runPostbuild(opts(keepDebug: true));
      expect(File('${tmp.path}/web/flutter.js').existsSync(), isTrue);
      expect(File('$ck/skwasm.js.symbols').existsSync(), isTrue);
    });
  });

  group('helpers', () {
    test('the exception names the tool', () {
      expect(PostbuildException('x').toString(), 'web_postbuild: x');
    });

    test('an unparsable origin adds no connect source', () {
      expect(
        deriveCspConnectExtra(<String, dynamic>{'UMAMI_URL': 'http://[x'}),
        deriveCspConnectExtra(const <String, dynamic>{}),
      );
    });

    test('a bootstrap without build configuration is rejected or kept', () {
      expect(
        () => rewriteBootstrap(
          'nothing here',
          renamedMain: const <String, String>{},
          engineRevision: engineRev,
        ),
        failsWith('_flutter.buildConfig not found'),
      );
      expect(pruneWasmHashes('nothing here'), 'nothing here');
    });

    test('engine files that the bootstrap never loads are prunable', () {
      for (final rel in <String>[
        'canvaskit/skwasm.js.symbols',
        'main.dart.js.map',
        'canvaskit/x/webparagraph/a.js',
        'canvaskit/wimp.js',
        'canvaskit\\wimp.wasm',
      ]) {
        expect(isPrunableEngineFile(rel), isTrue, reason: rel);
      }
      for (final rel in <String>['wimp.js', 'canvaskit/canvaskit.js', 'a.js']) {
        expect(isPrunableEngineFile(rel), isFalse, reason: rel);
      }
    });

    test('precompressed sidecars are never compressed again', () {
      expect(isCompressible('main.js.gz'), isFalse);
      expect(isCompressible('main.js.br'), isFalse);
      expect(isCompressible('main.js'), isTrue);
    });

    test('copyrightYears reads the given project folder', () {
      write('config/copyright.yaml', 'firstYear: 2020\ncontinuing: false\n');
      expect(copyrightYears(DateTime.utc(2030), root: tmp.path), '2020');
      File('${tmp.path}/config/copyright.yaml').deleteSync();
      expect(
        () => copyrightYears(DateTime.utc(2030), root: tmp.path),
        failsWith('none of'),
      );
    });
  });

  group('app links', () {
    Directory wellKnown() => Directory('${tmp.path}/web/.well-known');

    test('a malformed team id is an error', () {
      write('web/.well-known/apple-app-site-association', '{{APPLE_TEAM_ID}}');
      expect(
        () => renderAppLinks(
          Directory('${tmp.path}/web'),
          const <String, dynamic>{},
          strict: false,
          env: const <String, String>{'APPLE_TEAM_ID': 'abc'},
        ),
        failsWith('APPLE_TEAM_ID must have 10 characters'),
      );
    });

    test('a filled file counts as done without a value', () {
      write('web/.well-known/apple-app-site-association', '{{APPLE_TEAM_ID}}');
      final env = <String, String>{'APPLE_TEAM_ID': 'ABCDE12345'};
      final web = Directory('${tmp.path}/web');
      expect(
        renderAppLinks(web, const <String, dynamic>{}, strict: true, env: env),
        <String>['apple-app-site-association'],
      );
      expect(
        renderAppLinks(
          web,
          const <String, dynamic>{},
          strict: true,
          env: const <String, String>{},
        ),
        <String>['apple-app-site-association'],
      );
      expect(
        File('${wellKnown().path}/apple-app-site-association')
            .readAsStringSync(),
        'ABCDE12345',
      );
    });
  });
}
