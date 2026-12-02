// Secures the store metadata: docs/STORE-LISTINGS.md is the source,
// fastlane/metadata/ is derived. The test checks character limits of Google
// Play and App Store, completeness in German and English and that both
// sides match. The limits are listed with their source in the head of
// tool/store_metadata.dart.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/store_metadata.dart';

void main() {
  final String markdown = File('docs/STORE-LISTINGS.md')
      .readAsStringSync()
      .replaceAll('\r\n', '\n');

  group('real repository', () {
    test('metadata is complete, within the limits and up to date', () {
      expect(checkRepo('.'), isEmpty);
    });

    test('both languages have the same files', () {
      final Map<String, String> files = parseStoreTexts(
        markdown,
        firstYear: 2026,
      );
      Set<String> names(String locale) => files.keys
          .where(
            (String k) => k.contains('/$locale/') || k.startsWith('$locale/'),
          )
          .map((String k) => k.replaceAll(locale, '*'))
          .toSet();
      expect(names('de-DE'), names('en-US'));
      expect(names('de-DE'), isNotEmpty);
    });

    test('Google Play limits: 30, 80, 4000 characters', () {
      final Map<String, String> files = parseStoreTexts(
        markdown,
        firstYear: 2026,
      );
      for (final String loc in <String>['de-DE', 'en-US']) {
        expect(
          charCount(files['android/$loc/title.txt']!.trim()),
          lessThanOrEqualTo(30),
        );
        expect(
          charCount(files['android/$loc/short_description.txt']!.trim()),
          lessThanOrEqualTo(80),
        );
        expect(
          charCount(files['android/$loc/full_description.txt']!.trim()),
          lessThanOrEqualTo(4000),
        );
      }
    });

    test('App Store limits: name and subtitle 30, keywords 100 bytes', () {
      final Map<String, String> files = parseStoreTexts(
        markdown,
        firstYear: 2026,
      );
      for (final String loc in <String>['de-DE', 'en-US']) {
        expect(
          charCount(files['$loc/name.txt']!.trim()),
          lessThanOrEqualTo(30),
        );
        expect(
          charCount(files['$loc/subtitle.txt']!.trim()),
          lessThanOrEqualTo(30),
        );
        expect(
          files['$loc/keywords.txt']!.trim().codeUnits.length,
          lessThanOrEqualTo(100),
        );
      }
    });
  });

  group('App Store review and rights', () {
    test('copyright and review notes sit in the metadata root', () {
      final Map<String, String> files = parseStoreTexts(
        markdown,
        firstYear: 2026,
      );
      expect(files['copyright.txt'], matches(RegExp(r'^\d{4} \S')));
      final String notes = files['review_information/notes.txt']!;
      for (final String topic in <String>[
        'No login',
        'AlarmKit',
        'Chromecast',
        'App Sandbox',
        'laut.fm',
      ]) {
        expect(notes, contains(topic));
      }
    });

    test('the global section needs no language headings per locale', () {
      final String broken = markdown.replaceFirst(
        '### Alle Sprachen',
        '### Deutsch',
      );
      expect(
        () => parseStoreTexts(broken, firstYear: 2026),
        throwsA(isA<FormatException>()),
      );
    });

    test('the copyright year comes from the copyright config', () {
      expect(
        parseStoreTexts(markdown, firstYear: 2031)['copyright.txt'],
        startsWith('2031 '),
      );
      final Map<String, String> raw = parseStoreTexts(markdown);
      expect(
        checkLimits(raw),
        contains('copyright.txt contains an open placeholder'),
      );
    });

    test('contact files stay absent until the client supplies them', () {
      final Map<String, String> files = parseStoreTexts(
        markdown,
        firstYear: 2026,
      );
      expect(
        files.keys.where((String k) => k.contains('email_address')),
        isEmpty,
      );
    });
  });

  group('checks take effect', () {
    test('too long title is reported', () {
      final Map<String, String> files = parseStoreTexts(
        markdown,
        firstYear: 2026,
      );
      files['android/de-DE/title.txt'] = '${'x' * 31}\n';
      expect(
        checkLimits(files),
        contains(contains('android/de-DE/title.txt has 31 characters')),
      );
    });

    test('keywords count in bytes', () {
      final Map<String, String> files = parseStoreTexts(
        markdown,
        firstYear: 2026,
      );
      // 51 umlauts = 102 bytes, but only 51 characters.
      files['de-DE/keywords.txt'] = '${'ä' * 51}\n'; // english-code: allow
      expect(
        checkLimits(files),
        contains(contains('keywords.txt has 102 bytes')),
      );
    });

    test('deviation between source and file is reported', () {
      final Map<String, String> expected = parseStoreTexts(
        markdown,
        firstYear: 2026,
      );
      final Map<String, String> actual = Map<String, String>.of(expected)
        ..['de-DE/name.txt'] = 'Anderer Name\n'
        ..remove('en-US/subtitle.txt')
        ..['de-DE/zusatz.txt'] = 'x\n';
      final List<String> problems = checkInSync(expected, actual);
      expect(problems, contains(contains('de-DE/name.txt differs')));
      expect(problems, contains(contains('en-US/subtitle.txt is missing')));
      expect(problems, contains(contains('de-DE/zusatz.txt is unknown')));
    });

    test('missing language in the source is reported', () {
      final String withoutEnglish = markdown.replaceFirst(
        '### English\n\n**Title**',
        '### Francais\n\n**Title**',
      );
      expect(() => parseStoreTexts(withoutEnglish), throwsFormatException);
    });

    test('wrong character count in the source is reported', () {
      final String falsch = markdown.replaceFirst(
        '(12 von 30 Zeichen)',
        '(13 von 30 Zeichen)',
      );
      final List<String> problems = checkStatedCounts(
        falsch,
        parseStoreTexts(falsch),
      );
      expect(problems, contains(contains('states 13 characters, counted 12')));
    });

    test('placeholders and non-https addresses are reported', () {
      final Map<String, String> files = parseStoreTexts(
        markdown,
        firstYear: 2026,
      );
      files['de-DE/privacy_url.txt'] = 'http://example.org/x\n';
      files['en-US/name.txt'] = '{{NAME}}\n';
      final List<String> problems = checkLimits(files);
      expect(problems, contains(contains('privacy_url.txt is not an https')));
      expect(
        problems,
        contains(contains('en-US/name.txt contains an open placeholder')),
      );
    });
  });
  group('brand spelling and support contact', () {
    String read(String path) =>
        File(path).readAsStringSync().replaceAll('\r\n', '\n');

    test('descriptions write LINEFM, never LineFM, outside the owner name', () {
      final bad = RegExp(r'LineFM(?! Studios)');
      final files = <String>[
        ...Directory('fastlane/metadata')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.txt'))
            .map((f) => f.path),
        'linux/de.linefm.app.metainfo.xml',
        'packaging/snap/snapcraft.yaml',
      ];
      for (final path in files) {
        final text = read(path);
        // Station names in the lists keep their own spelling in the app only.
        expect(bad.hasMatch(text), isFalse, reason: path);
      }
    });

    test('store texts keep the Play limits for title, short and full text', () {
      for (final lang in <String>['de-DE', 'en-US']) {
        final dir = 'fastlane/metadata/android/$lang';
        expect(read('$dir/title.txt').trim().length, lessThanOrEqualTo(30));
        expect(
          read('$dir/short_description.txt').trim().length,
          lessThanOrEqualTo(80),
        );
        expect(
          read('$dir/full_description.txt').trim().length,
          lessThanOrEqualTo(4000),
        );
      }
    });

    test('every store points to the support page and the support address', () {
      expect(
        read('fastlane/metadata/de-DE/support_url.txt').trim(),
        'https://app.linefm.de/support/',
      );
      expect(
        read('fastlane/metadata/en-US/support_url.txt').trim(),
        'https://app.linefm.de/support/en/',
      );
      final metainfo = read('linux/de.linefm.app.metainfo.xml');
      expect(
        metainfo,
        contains('<url type="help">https://app.linefm.de/support/en/</url>'),
      );
      expect(
        metainfo,
        contains('<url type="contact">https://app.linefm.de/support/en/</url>'),
      );
      final snap = read('packaging/snap/snapcraft.yaml');
      expect(snap, contains('contact: support@linefm.de'));
      expect(snap, contains('website: https://app.linefm.de/support/en/'));
    });

    test('the Flathub rating is OARS language-profanity moderate', () {
      expect(
        read('linux/de.linefm.app.metainfo.xml'),
        contains(
          '<content_attribute id="language-profanity">moderate'
          '</content_attribute>',
        ),
      );
    });
  });
}
