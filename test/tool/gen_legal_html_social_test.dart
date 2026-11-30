import 'package:flutter_test/flutter_test.dart';

import '../../tool/gen_legal_html.dart';

void main() {
  group('socialImageUrl', () {
    test('points to web/social on the host', () {
      expect(
        socialImageUrl('https://app.linefm.de', 'og', 'privacy', 'en'),
        'https://app.linefm.de/social/og-privacy-en.png',
      );
    });
  });

  group('socialMetaHtml', () {
    final String html = socialMetaHtml(
      kind: 'license',
      lang: 'de',
      base: 'https://app.linefm.de',
      title: 'Lizenz',
      desc: 'Lizenz & Nutzung',
      selfUrl: 'https://app.linefm.de/license/',
    );

    test('Open Graph image with size, type and alt text', () {
      expect(
        html,
        contains(
          '<meta property="og:image" content="https://app.linefm.de/social/og-license-de.png">',
        ),
      );
      expect(html, contains('<meta property="og:image:width" content="1200">'));
      expect(html, contains('<meta property="og:image:height" content="630">'));
      expect(
        html,
        contains('<meta property="og:image:type" content="image/png">'),
      );
      expect(html, contains('og:image:alt" content="LINEFM Radio, Lizenz.'));
    });

    test('Twitter card with its own image', () {
      expect(html, contains('content="summary_large_image"'));
      expect(
        html,
        contains(
          '<meta name="twitter:image" content="https://app.linefm.de/social/twitter-license-de.png">',
        ),
      );
      expect(html, contains('twitter:image:alt'));
    });

    test('locale and escaped description', () {
      expect(html, contains('<meta property="og:locale" content="de_DE">'));
      expect(html, contains('content="en_US"'));
      expect(html, contains('Lizenz &amp; Nutzung'));
    });

    test('no version number in the tags', () {
      expect(RegExp(r'\d+\.\d+\.\d+').hasMatch(html), isFalse);
    });
  });
}
