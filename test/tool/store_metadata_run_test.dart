// Covers the command line side of tool/store_metadata.dart (check and write
// mode on a temporary repository) and the parser and checks on small custom
// sections, so every branch is exercised without touching the real repo.
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/store_metadata.dart' hide main;
import '../../tool/store_metadata.dart' as store_tool show main;
import 'io_capture.dart';

const List<MetadataTarget> _sections = <MetadataTarget>[
  MetadataTarget(
    'Sec',
    'out/{locale}',
    <MetadataField>[
      MetadataField('a.txt', <String>{'Titel', 'Title'}, maxChars: 5),
      MetadataField('keywords.txt', <String>{'Keys'}, maxBytes: 20),
      MetadataField('b.txt', <String>{'Opt'}, required: false),
    ],
    languages: <String, String>{'Deutsch': 'de', 'English': 'en'},
  ),
];

const String _md = '''
# Listings

## Sec

Running text before the first language.

### Deutsch

**Titel** (2 von 5 Zeichen)
> Hi

Running text between the fields.

**Keys**
> a,b
> c

**Opt**
> extra

### English

**Title** (2 of 5 characters)
> Yo
**Keys**
> k
''';

void main() {
  group('parseStoreTexts on custom sections', () {
    test('collects fields, joins quote lines and keeps optional ones', () {
      final Map<String, String> out = parseStoreTexts(_md, sections: _sections);
      expect(out, <String, String>{
        'out/de/a.txt': 'Hi\n',
        'out/de/keywords.txt': 'a,b\nc\n',
        'out/de/b.txt': 'extra\n',
        'out/en/a.txt': 'Yo\n',
        'out/en/keywords.txt': 'k\n',
      });
    });

    test('a missing optional field is skipped, a required one is an error', () {
      final Map<String, String> out = parseStoreTexts(
        _md.replaceFirst('**Opt**\n> extra\n', ''),
        sections: _sections,
      );
      expect(out.containsKey('out/de/b.txt'), isFalse);
      expect(
        () => parseStoreTexts(
          _md.replaceFirst('**Titel** (2 von 5 Zeichen)\n> Hi\n', ''),
          sections: _sections,
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            contains('field "Titel" is missing'),
          ),
        ),
      );
    });

    test('a missing section is an error', () {
      expect(
        () => parseStoreTexts(_md.replaceFirst('## Sec', '## Other')),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            contains('Section "## Google Play" is missing'),
          ),
        ),
      );
      expect(
        () => parseStoreTexts(
          _md.replaceFirst('## Sec', '## Other'),
          sections: _sections,
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'Section "## Sec" is missing',
          ),
        ),
      );
    });

    test('a bold line without a closing pair drops the label', () {
      final Map<String, String> out = parseStoreTexts(
        _md.replaceFirst('**Opt**', '**Opt'),
        sections: _sections,
      );
      expect(out.containsKey('out/de/b.txt'), isFalse);
    });

    test('a rule line ends the section', () {
      final Map<String, String> out = parseStoreTexts(
        _md.replaceFirst('### English', '---\n### English'),
        sections: <MetadataTarget>[
          MetadataTarget(
            'Sec',
            'o',
            _sections.first.fields,
            languages: const <String, String>{'Deutsch': 'de'},
          ),
        ],
      );
      expect(out['o/a.txt'], 'Hi\n');
    });
  });

  group('checkLimits on custom sections', () {
    test('reports missing, empty, long, keyword and placeholder problems', () {
      final List<String> problems = checkLimits(<String, String>{
        'out/de/a.txt': '  \n',
        'out/de/keywords.txt': 'a, b\n',
        'out/en/a.txt': 'toolong\n',
        'out/en/keywords.txt': '${'\u00e4' * 11}\n',
      }, sections: _sections);
      expect(problems, contains('out/de/a.txt is empty'));
      expect(
        problems,
        contains(contains('out/de/keywords.txt: separate keywords')),
      );
      expect(
        problems,
        contains('out/en/a.txt has 7 characters, allowed are 5'),
      );
      expect(
        problems,
        contains('out/en/keywords.txt has 22 bytes, allowed are 20'),
      );
      expect(problems.where((String p) => p.contains('b.txt')), isEmpty);
      expect(
        checkLimits(<String, String>{
          'out/de/a.txt': 'x\n',
        }, sections: _sections),
        contains('out/de/keywords.txt is missing'),
      );
    });

    test('keywords may not end with a comma or hold an empty entry', () {
      for (final String bad in <String>['a,b,', 'a,,b']) {
        final List<String> problems = checkLimits(<String, String>{
          'out/de/a.txt': 'x\n',
          'out/de/keywords.txt': '$bad\n',
          'out/en/a.txt': 'x\n',
          'out/en/keywords.txt': 'k\n',
        }, sections: _sections);
        expect(problems, hasLength(1), reason: bad);
      }
    });
  });

  group('checkStatedCounts', () {
    final Map<String, String> files = parseStoreTexts(_md, sections: _sections);

    test('matching counts give no problem, wrong ones are reported', () {
      expect(checkStatedCounts(_md, files, sections: _sections), isEmpty);
      final List<String> problems = checkStatedCounts(
        _md.replaceFirst('(2 of 5 characters)', '(3 of 5 characters)'),
        files,
        sections: _sections,
      );
      expect(problems, hasLength(1));
      expect(problems.single, contains('(English, Title): states 3'));
    });

    test('unknown languages, labels and missing files are ignored', () {
      const String md = '''
## Sec
**Titel** (9 von 5 Zeichen)
### Francais
**Titel** (9 von 5 Zeichen)
### Deutsch
**Other** (9 von 5 Zeichen)
**Titel** (9 von 5 Zeichen)
''';
      expect(
        checkStatedCounts(md, <String, String>{}, sections: _sections),
        isEmpty,
      );
    });

    test('a section stops at the next heading or rule', () {
      const String md = '''
## Sec
### Deutsch
---
**Titel** (9 von 5 Zeichen)
''';
      expect(checkStatedCounts(md, files, sections: _sections), isEmpty);
    });
  });

  group('readMetadataDir and checkInSync', () {
    test('a missing folder is empty, only .txt files count', () {
      final Directory tmp = Directory.systemTemp.createTempSync('meta_dir');
      addTearDown(() => tmp.deleteSync(recursive: true));
      expect(readMetadataDir(Directory('${tmp.path}/none')), isEmpty);
      File('${tmp.path}/a/b.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync('x\r\ny\r\n');
      File('${tmp.path}/a/shot.png').writeAsBytesSync(<int>[1]);
      expect(readMetadataDir(tmp), <String, String>{'a/b.txt': 'x\ny\n'});
    });
  });

  group('run on a temporary repository', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('store_meta');
      Directory('${root.path}/docs').createSync();
      Directory('${root.path}/config').createSync();
      File('${root.path}/docs/STORE-LISTINGS.md')
          .writeAsStringSync(File('docs/STORE-LISTINGS.md').readAsStringSync());
      File('${root.path}/config/copyright.yaml')
          .writeAsStringSync('firstYear: 2026\ncontinuing: false\n');
    });
    tearDown(() => root.deleteSync(recursive: true));

    Future<Captured<int>> go(List<String> args) =>
        capture<int>(() => run(args, root: root.path));

    test(
      'write creates the files, keeps images and drops stale texts',
      () async {
        final File stale = File('${root.path}/fastlane/metadata/old/x.txt')
          ..createSync(recursive: true)
          ..writeAsStringSync('old');
        final File image = File('${root.path}/fastlane/metadata/images/i.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(<int>[1]);
        final Captured<int> w = await go(<String>['--write']);
        expect(w.result, 0, reason: w.err);
        expect(w.out, contains('files written to'));
        expect(stale.existsSync(), isFalse);
        expect(image.existsSync(), isTrue);
        final Captured<int> c = await go(<String>[]);
        expect(c.result, 0, reason: c.err);
        expect(c.out, contains('Store metadata OK.'));
      },
    );

    test('write into a fresh folder works too', () async {
      final Captured<int> w = await go(<String>['--write']);
      expect(w.result, 0, reason: w.err);
      expect(
        File('${root.path}/fastlane/metadata/android/de-DE/title.txt')
            .existsSync(),
        isTrue,
      );
    });

    test('write refuses texts over the limits', () async {
      final File md = File('${root.path}/docs/STORE-LISTINGS.md');
      md.writeAsStringSync(
        md
            .readAsStringSync()
            .replaceAll('\r\n', '\n')
            .replaceFirst('> LINEFM Radio', '> ${'x' * 40}'),
      );
      final Captured<int> w = await go(<String>['--write']);
      expect(w.result, 1);
      expect(w.err, contains('characters, allowed are 30'));
      expect(Directory('${root.path}/fastlane').existsSync(), isFalse);
    });

    test('check reports files that are out of sync', () async {
      await go(<String>['--write']);
      File('${root.path}/fastlane/metadata/de-DE/name.txt').deleteSync();
      final Captured<int> c = await go(<String>['--check']);
      expect(c.result, 1);
      expect(c.err, contains('de-DE/name.txt is missing'));
    });

    test(
      'check reports a broken source and a broken copyright config',
      () async {
        File('${root.path}/config/copyright.yaml').writeAsStringSync('nope\n');
        final Captured<int> a = await go(<String>[]);
        expect(a.result, 1);
        expect(a.err, contains('copyright config:'));
        File('${root.path}/config/copyright.yaml')
            .writeAsStringSync('firstYear: 2026\ncontinuing: false\n');
        File('${root.path}/docs/STORE-LISTINGS.md')
            .writeAsStringSync('# empty\n');
        final Captured<int> b = await go(<String>[]);
        expect(b.result, 1);
        expect(b.err, contains('STORE-LISTINGS.md: Section'));
      },
    );

    test('main checks the current folder and sets the exit code', () async {
      final int previous = exitCode;
      addTearDown(() => exitCode = previous);
      await capture<void>(() => store_tool.main(<String>[]));
      expect(exitCode, 0);
    });
  });
}
