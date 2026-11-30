import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/net/external_url_policy.dart';

void main() {
  group('isAllowedExternalUri', () {
    test('allows https to listed hosts and their own domains', () {
      for (final url in <String>[
        'https://linefm.de',
        'https://app.linefm.de/legal-notice',
        'https://laut.fm/linefm',
        'https://github.com/VectoDE',
        'https://radiogruppe.de',
        'https://music.apple.com/de/album/x?i=1',
        'https://open.spotify.com/search/a',
        'https://music.youtube.com/search?q=a',
        'https://policies.google.com/privacy',
      ]) {
        expect(isAllowedExternalUri(Uri.parse(url)), isTrue, reason: url);
      }
    });

    test('allows mailto addresses', () {
      expect(isAllowedExternalUri(Uri.parse('mailto:info@linefm.de')), isTrue);
      expect(isAllowedExternalUri(Uri.parse('mailto:nobody')), isFalse);
    });

    test('rejects other schemes, http, unknown hosts and tricks', () {
      for (final url in <String>[
        'http://linefm.de',
        'https://evil.example',
        'https://linefm.de.evil.example',
        'https://evillinefm.de',
        'https://user@linefm.de',
        'https://linefm.de:8443',
        'javascript:alert(1)',
        'file:///etc/passwd',
        'intent://x#Intent;end',
        'tel:123',
        'https://',
      ]) {
        expect(isAllowedExternalUri(Uri.parse(url)), isFalse, reason: url);
      }
    });

    test('extra hosts from the build configuration are allowed', () {
      final extra = hostsOf(<String>[
        'https://www.trustpilot.example/review/linefm.de',
        'http://cleartext.example',
        '',
      ]);
      expect(extra, <String>{'www.trustpilot.example'});
      expect(
        isAllowedExternalUri(
          Uri.parse('https://www.trustpilot.example/review/linefm.de'),
          extraHosts: extra,
        ),
        isTrue,
      );
    });

    test('every link in the bundled legal documents is allowed', () {
      final pattern = RegExp(r'https?://[^\s)"<>\]]+');
      final files = Directory('assets/legal')
          .listSync(recursive: true)
          .whereType<File>();
      var count = 0;
      for (final file in files) {
        for (final m in pattern.allMatches(file.readAsStringSync())) {
          count++;
          expect(
            isAllowedExternalUri(Uri.parse(m.group(0)!)),
            isTrue,
            reason: '${file.path}: ${m.group(0)}',
          );
        }
      }
      expect(count, greaterThan(0));
    });
  });

  group('appleMusicUrlOrNull', () {
    test('keeps Apple Music links only', () {
      const ok = 'https://music.apple.com/de/album/a/1?i=2';
      expect(appleMusicUrlOrNull(ok), ok);
      expect(appleMusicUrlOrNull('https://itunes.apple.com/x'), isNotNull);
      expect(appleMusicUrlOrNull('https://evil.example/x'), isNull);
      expect(appleMusicUrlOrNull('http://music.apple.com/x'), isNull);
      expect(appleMusicUrlOrNull(42), isNull);
    });
  });
}
