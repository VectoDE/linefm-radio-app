import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/web_postbuild.dart';
import 'web_postbuild_helpers.dart';

const String _url = 'https://www.trustpilot.com/review/linefm.de';
const String _id = '5419b6a8b0d04a076446a9ad';

const String _shell =
    '<footer>\n<!--trustpilot--><!--/trustpilot-->\n<p>&copy;</p></footer>';

void main() {
  group('configuration', () {
    test('off without a profile (missing, empty, blank)', () {
      for (final config in <Map<String, dynamic>>[
        <String, dynamic>{},
        <String, dynamic>{'TRUST_TRUSTPILOT_URL': ''},
        <String, dynamic>{'TRUST_TRUSTPILOT_URL': '  '},
      ]) {
        expect(trustpilotConfigured(config), isFalse);
        expect(trustpilotWidgetConfigured(config), isFalse);
        expect(deriveCspScriptExtra(config), isNot(contains('trustpilot')));
        expect(deriveCspFrameExtra(config), isEmpty);
      }
    });

    test('IDs without a profile do nothing', () {
      final config = <String, dynamic>{
        'TRUSTPILOT_BUSINESS_UNIT_ID': _id,
        'TRUSTPILOT_TEMPLATE_ID': _id,
      };
      expect(trustpilotWidgetConfigured(config), isFalse);
      expect(deriveCspFrameExtra(config), isEmpty);
    });

    test('profile only: link, but the CSP stays strict', () {
      final config = <String, dynamic>{'TRUST_TRUSTPILOT_URL': _url};
      expect(trustpilotConfigured(config), isTrue);
      expect(trustpilotWidgetConfigured(config), isFalse);
      expect(deriveCspScriptExtra(config), isNot(contains('trustpilot')));
      expect(deriveCspFrameExtra(config), isEmpty);
    });

    test('profile and both IDs: script-src and frame-src', () {
      final config = <String, dynamic>{
        'TRUST_TRUSTPILOT_URL': _url,
        'TRUSTPILOT_BUSINESS_UNIT_ID': _id,
        'TRUSTPILOT_TEMPLATE_ID': _id,
      };
      expect(trustpilotWidgetConfigured(config), isTrue);
      expect(
        deriveCspScriptExtra(config),
        contains('https://widget.trustpilot.com'),
      );
      expect(deriveCspFrameExtra(config), 'https://widget.trustpilot.com');
    });

    test('one ID alone is no widget', () {
      expect(
        trustpilotWidgetConfigured(<String, dynamic>{
          'TRUST_TRUSTPILOT_URL': _url,
          'TRUSTPILOT_BUSINESS_UNIT_ID': _id,
        }),
        isFalse,
      );
    });

    test('a typo aborts instead of silently turning things off', () {
      expect(
        () => trustpilotConfigured(<String, dynamic>{
          'TRUST_TRUSTPILOT_URL': 'http://www.trustpilot.com/review/x',
        }),
        throwsA(isA<PostbuildException>()),
      );
      expect(
        () => trustpilotWidgetConfigured(<String, dynamic>{
          'TRUST_TRUSTPILOT_URL': _url,
          'TRUSTPILOT_TEMPLATE_ID': 'XYZ',
        }),
        throwsA(isA<PostbuildException>()),
      );
    });
  });

  group('renderTrustpilotLink', () {
    test('not configured: the markers stay empty', () {
      expect(renderTrustpilotLink(_shell, null), _shell);
    });

    test('configured: plain link in German and English, no script', () {
      final out = renderTrustpilotLink(_shell, _url);
      expect(out, contains('href="$_url"'));
      expect(out, contains('LINEFM bei Trustpilot bewerten'));
      expect(out, contains('Rate LINEFM on Trustpilot'));
      expect(out, contains('rel="noopener"'));
      expect(out, isNot(contains('<script')));
      expect(out, contains('<!--trustpilot-->'));
      expect(out, contains('<!--/trustpilot-->'));
    });

    test('idempotent, and switching off removes the link again', () {
      final once = renderTrustpilotLink(_shell, _url);
      expect(renderTrustpilotLink(once, _url), once);
      expect(renderTrustpilotLink(once, null), _shell);
    });

    test('missing markers: fine when off, abort when a link is due', () {
      expect(
        renderTrustpilotLink('<footer></footer>', null),
        '<footer></footer>',
      );
      expect(
        () => renderTrustpilotLink('<footer></footer>', _url),
        throwsA(isA<PostbuildException>()),
      );
    });
  });

  test('the source index.html carries empty markers (off by default)', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains('<!--trustpilot--><!--/trustpilot-->'));
    expect(html.toLowerCase(), isNot(contains('trustpilot.com')));
  });

  group('runPostbuild', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('trustpilot_pb'));
    tearDown(() => tmp.deleteSync(recursive: true));

    void write(String path, String content) => File('${tmp.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);

    ({String index, String headers}) build(Map<String, dynamic> config) {
      write(
        'web/flutter_bootstrap.js',
        bootstrap().replaceFirst(
          'var config = {};',
          "var config = {nonce: '$cspStyleNoncePlaceholder'};",
        ),
      );
      write('web/main.dart.js', 'js');
      write('web/canvaskit/canvaskit.wasm', 'ck');
      write('web/sw.js', "const BUILD_ID = '__BUILD_ID__';");
      write('web/index.html', File('web/index.html').readAsStringSync());
      write(
        'deploy/cloudflare/_headers',
        File('deploy/cloudflare/_headers').readAsStringSync(),
      );
      runPostbuild(
        PostbuildOptions(
          webDir: Directory('${tmp.path}/web'),
          deployDir: '${tmp.path}/deploy',
          hostingOut: '${tmp.path}/hosting',
          targets: const <String>{'cloudflare'},
          config: config,
        ),
      );
      return (
        index: File('${tmp.path}/web/index.html').readAsStringSync(),
        headers: File('${tmp.path}/web/_headers').readAsStringSync(),
      );
    }

    test('not configured: no link, no Trustpilot in the CSP', () {
      final out = build(<String, dynamic>{});
      expect(out.index.toLowerCase(), isNot(contains('trustpilot.com')));
      expect(out.headers.toLowerCase(), isNot(contains('trustpilot')));
      expect(out.headers, isNot(contains('__CSP_FRAME_EXTRA__')));
      expect(out.headers, contains("frame-src 'self';"));
    });

    test('profile only: the link in the shell, the CSP stays strict', () {
      final out = build(<String, dynamic>{'TRUST_TRUSTPILOT_URL': _url});
      expect(out.index, contains('href="$_url"'));
      expect(out.headers.toLowerCase(), isNot(contains('trustpilot')));
    });

    test(
      'widget: CSP allows the TrustBox host in script-src and frame-src',
      () {
        final out = build(<String, dynamic>{
          'TRUST_TRUSTPILOT_URL': _url,
          'TRUSTPILOT_BUSINESS_UNIT_ID': _id,
          'TRUSTPILOT_TEMPLATE_ID': _id,
        });
        expect(out.index, contains('href="$_url"'));
        expect(
          RegExp(r'script-src [^;]*https://widget\.trustpilot\.com')
              .hasMatch(out.headers),
          isTrue,
        );
        expect(
          out.headers,
          contains("frame-src 'self' https://widget.trustpilot.com;"),
        );
      },
    );
  });

  group('hosting files', () {
    const files = <String>[
      'deploy/cloudflare/_headers',
      'deploy/nginx/snippets/linefm-headers.conf',
      'deploy/plesk/.htaccess',
      'deploy/plesk/nginx-additional.conf',
      'netlify.toml',
      'vercel.json',
    ];

    test('every CSP has the frame placeholder and no Trustpilot host', () {
      for (final f in files) {
        final text = File(f).readAsStringSync();
        expect(
          text,
          contains("frame-src 'self' __CSP_FRAME_EXTRA__;"),
          reason: f,
        );
        expect(text.toLowerCase(), isNot(contains('trustpilot')), reason: f);
      }
    });

    test('the placeholder renders to the host or to nothing', () {
      const csp =
          "frame-src 'self' __CSP_FRAME_EXTRA__; frame-ancestors 'none'";
      expect(
        renderCspPlaceholder(
          csp,
          'https://widget.trustpilot.com',
          placeholder: cspFramePlaceholder,
        ),
        "frame-src 'self' https://widget.trustpilot.com; "
        "frame-ancestors 'none'",
      );
      expect(
        renderCspPlaceholder(csp, '', placeholder: cspFramePlaceholder),
        "frame-src 'self'; frame-ancestors 'none'",
      );
    });
  });
}
