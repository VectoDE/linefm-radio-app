// Generates and checks the fastlane-compatible metadata structure under
// fastlane/metadata/ from docs/STORE-LISTINGS.md.
//
// The single source of truth is docs/STORE-LISTINGS.md (that is where
// LineFM Studios reads and approves the texts). The files under fastlane/metadata/ are
// derived and are never edited by hand. fastlane itself is not
// installed, the structure only follows its file names (supply for Google
// Play, deliver for the App Store).
//
// Usage (in the repo root):
//   dart tool/store_metadata.dart            check (default)
//   dart tool/store_metadata.dart --check    same as above
//   dart tool/store_metadata.dart --write    regenerate the files
//
// Checking means: character limits met, German and English complete,
// every file equal to the text from STORE-LISTINGS.md, no unknown files.
//
// Limits (as queried on 2026-11-21):
//   Google Play: title 30, short description 80, description 4000 characters
//     (https://support.google.com/googleplay/android-developer/answer/9859152),
//     what's new 500 characters per language
//     (https://support.google.com/googleplay/android-developer/answer/9859348).
//   App Store: name 30 and subtitle 30 characters
//     (https://developer.apple.com/help/app-store-connect/reference/app-information/app-information),
//     description 4000 characters, keywords 100 bytes, what's new 4000
//     characters
//     (https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information).
import 'dart:convert';
import 'dart:io';

import 'copyright_config.dart';

/// A file that fastlane expects, including its limit.
class MetadataField {
  const MetadataField(
    this.file,
    this.labels, {
    this.maxChars,
    this.maxBytes,
    this.required = true,
  });

  /// Path relative to the language folder.
  final String file;

  /// Bold labels in STORE-LISTINGS.md (German and English).
  final Set<String> labels;
  final int? maxChars;
  final int? maxBytes;
  final bool required;
}

/// Section in STORE-LISTINGS.md with target folder.
class MetadataTarget {
  const MetadataTarget(
    this.heading,
    this.outDir,
    this.fields, {
    this.languages = locales,
  });

  /// Text of the `##` heading (the beginning is enough).
  final String heading;

  /// Folder under fastlane/metadata/, `{locale}` is replaced. Empty means
  /// the metadata root (files that apply to every language).
  final String outDir;
  final List<MetadataField> fields;

  /// `###` headings of the section and the locale each one stands for.
  final Map<String, String> languages;

  /// Path of [field] for [locale], relative to fastlane/metadata/.
  String pathOf(MetadataField field, String locale) {
    final String dir = outDir.replaceAll('{locale}', locale);
    return dir.isEmpty ? field.file : '$dir/${field.file}';
  }
}

/// Sections whose texts apply to the whole app, not to one language.
const Map<String, String> globalOnly = <String, String>{'Alle Sprachen': ''};

const Map<String, String> locales = <String, String>{
  'Deutsch': 'de-DE',
  'English': 'en-US',
};

const List<MetadataTarget> targets = <MetadataTarget>[
  MetadataTarget('Google Play', 'android/{locale}', <MetadataField>[
    MetadataField('title.txt', <String>{'Titel', 'Title'}, maxChars: 30),
    MetadataField('short_description.txt', <String>{
      'Kurzbeschreibung',
      'Short description',
    }, maxChars: 80),
    MetadataField('full_description.txt', <String>{
      'Beschreibung',
      'Description',
    }, maxChars: 4000),
    MetadataField('changelogs/default.txt', <String>{
      'Neuerungen',
      "What's new",
    }, maxChars: 500),
  ]),
  MetadataTarget('App Store (Apple', '{locale}', <MetadataField>[
    MetadataField('name.txt', <String>{'Name'}, maxChars: 30),
    MetadataField('subtitle.txt', <String>{
      'Untertitel',
      'Subtitle',
    }, maxChars: 30),
    MetadataField('description.txt', <String>{
      'Beschreibung',
      'Description',
    }, maxChars: 4000),
    MetadataField('keywords.txt', <String>{
      'Schlüsselwörter',
      'Keywords',
    }, maxBytes: 100),
    MetadataField('release_notes.txt', <String>{
      'Neu in dieser Version',
      "What's new",
    }, maxChars: 4000),
    MetadataField('privacy_url.txt', <String>{
      'Datenschutz-URL',
      'Privacy URL',
    }, maxChars: 255),
    MetadataField('support_url.txt', <String>{
      'Support-URL',
      'Support URL',
    }, maxChars: 255),
    MetadataField('marketing_url.txt', <String>{
      'Marketing-URL',
      'Marketing URL',
    }, maxChars: 255),
  ]),
  // App Review and rights for App Store Connect (fastlane deliver reads
  // copyright.txt and review_information/ from the metadata root). The
  // contact files (first_name, last_name, phone_number, email_address) are
  // left out until the client supplies them; deliver then keeps the values
  // entered in App Store Connect. No demo account: the app has no login.
  MetadataTarget('App Store Prüfung (Apple)', '', <MetadataField>[
    MetadataField('copyright.txt', <String>{'Copyright'}, maxChars: 255),
    MetadataField('review_information/notes.txt', <String>{
      'Hinweise für die Prüfung',
    }, maxChars: 4000),
  ], languages: globalOnly),
];

/// Placeholder in STORE-LISTINGS.md for the first copyright year from
/// config/copyright.yaml (config/copyright.example.yaml without it).
const String firstYearPlaceholder = '{{firstYear}}';

/// Reads STORE-LISTINGS.md and returns path (relative to fastlane/metadata) ->
/// content. Throws [FormatException] if a section or field is missing.
/// [sections] replaces [targets] here and in the checks below (for tests).
/// [firstYear] fills [firstYearPlaceholder]; without it the placeholder stays
/// and [checkLimits] reports it.
Map<String, String> parseStoreTexts(
  String markdown, {
  int? firstYear,
  List<MetadataTarget> sections = targets,
}) {
  if (firstYear != null) {
    markdown = markdown.replaceAll(firstYearPlaceholder, '$firstYear');
  }
  final List<String> lines = const LineSplitter().convert(markdown);
  final Map<String, String> out = <String, String>{};
  for (final MetadataTarget target in sections) {
    final int start = lines.indexWhere(
      (String l) => l.startsWith('## ${target.heading}'),
    );
    if (start < 0) {
      throw FormatException('Section "## ${target.heading}" is missing');
    }
    int end = lines.length;
    for (int i = start + 1; i < lines.length; i++) {
      if (lines[i].startsWith('## ') || lines[i] == '---') {
        end = i;
        break;
      }
    }
    String? lang;
    String? label;
    final List<String> quote = <String>[];
    final Map<String, Map<String, String>> found =
        <String, Map<String, String>>{};

    void flush() {
      if (lang != null && label != null && quote.isNotEmpty) {
        found.putIfAbsent(lang, () => <String, String>{})[label] = quote
            .join('\n')
            .trim();
      }
      quote.clear();
    }

    for (int i = start + 1; i < end; i++) {
      final String line = lines[i];
      if (line.startsWith('### ')) {
        flush();
        lang = line.substring(4).trim();
        label = null;
      } else if (line.startsWith('**')) {
        flush();
        final Match? m = RegExp(r'^\*\*(.+?)\*\*').firstMatch(line);
        label = m?.group(1);
      } else if (line.startsWith('>')) {
        quote.add(line.replaceFirst(RegExp(r'^> ?'), ''));
      } else if (line.trim().isEmpty) {
        continue;
      } else {
        // Running text between the fields does not end an ongoing quote.
        continue;
      }
    }
    flush();

    for (final MapEntry<String, String> loc in target.languages.entries) {
      final Map<String, String>? fields = found[loc.key];
      if (fields == null) {
        throw FormatException(
          'Section "${target.heading}": language "${loc.key}" is missing',
        );
      }
      for (final MetadataField f in target.fields) {
        String? key;
        for (final String candidate in f.labels) {
          if (fields.containsKey(candidate)) key = candidate;
        }
        if (key == null) {
          if (f.required) {
            throw FormatException(
              'Section "${target.heading}", ${loc.key}: field '
              '"${f.labels.first}" is missing',
            );
          }
          continue;
        }
        out[target.pathOf(f, loc.value)] = '${fields[key]!}\n';
      }
    }
  }
  return out;
}

/// Counts Unicode characters (code points), not UTF-16 units.
int charCount(String s) => s.runes.length;

/// Checks limits of the derived files. Returns error messages.
List<String> checkLimits(
  Map<String, String> files, {
  List<MetadataTarget> sections = targets,
}) {
  final List<String> problems = <String>[];
  for (final MetadataTarget target in sections) {
    for (final MapEntry<String, String> loc in target.languages.entries) {
      for (final MetadataField f in target.fields) {
        final String path = target.pathOf(f, loc.value);
        final String? raw = files[path];
        if (raw == null) {
          if (f.required) problems.add('$path is missing');
          continue;
        }
        final String text = raw.trim();
        if (text.isEmpty) problems.add('$path is empty');
        if (f.maxChars != null && charCount(text) > f.maxChars!) {
          problems.add(
            '$path has ${charCount(text)} characters, allowed are ${f.maxChars}',
          );
        }
        if (f.maxBytes != null && utf8.encode(text).length > f.maxBytes!) {
          problems.add(
            '$path has ${utf8.encode(text).length} bytes, allowed are '
            '${f.maxBytes}',
          );
        }
        if (f.file.endsWith('_url.txt') &&
            !RegExp(r'^https://\S+$').hasMatch(text)) {
          problems.add('$path is not an https address without spaces');
        }
        if (f.file == 'keywords.txt' &&
            (text.contains(', ') ||
                text.endsWith(',') ||
                text.contains(',,'))) {
          problems.add(
            '$path: separate keywords with a comma, without spaces, '
            'without a trailing comma',
          );
        }
        if (RegExp(r'\{\{.*?\}\}').hasMatch(text)) {
          problems.add('$path contains an open placeholder');
        }
      }
    }
  }
  return problems;
}

/// Checks whether the character counts stated in STORE-LISTINGS.md are correct, e.g.
/// "(12 von 30 Zeichen)" or "(1158 of 4000 characters)".
List<String> checkStatedCounts(
  String markdown,
  Map<String, String> files, {
  List<MetadataTarget> sections = targets,
}) {
  final List<String> problems = <String>[];
  final List<String> lines = const LineSplitter().convert(markdown);
  for (final MetadataTarget target in sections) {
    final int start = lines.indexWhere(
      (String l) => l.startsWith('## ${target.heading}'),
    );
    String? lang;
    for (int i = start + 1; i < lines.length; i++) {
      final String line = lines[i];
      if (line.startsWith('## ') || line == '---') break;
      if (line.startsWith('### ')) lang = line.substring(4).trim();
      final Match? m = RegExp(
        r'^\*\*(.+?)\*\* \((\d+) (?:von|of) \d+ (?:Zeichen|characters)\)',
      ).firstMatch(line);
      if (m == null || lang == null) continue;
      final String? locale = target.languages[lang];
      if (locale == null) continue;
      for (final MetadataField f in target.fields) {
        if (!f.labels.contains(m.group(1))) continue;
        final String? text = files[target.pathOf(f, locale)];
        if (text == null) continue;
        final int actual = charCount(text.trim());
        if (actual != int.parse(m.group(2)!)) {
          problems.add(
            'STORE-LISTINGS.md ($lang, ${m.group(1)}): states ${m.group(2)} '
            'characters, counted $actual',
          );
        }
      }
    }
  }
  return problems;
}

/// Reads all text files under [metadataDir] (relative path, with `/`).
Map<String, String> readMetadataDir(Directory metadataDir) {
  final Map<String, String> out = <String, String>{};
  if (!metadataDir.existsSync()) return out;
  for (final FileSystemEntity e in metadataDir.listSync(recursive: true)) {
    // Screenshots and graphics live next to the texts (images/); only the
    // .txt files are store texts.
    if (e is! File || !e.path.endsWith('.txt')) continue;
    final String rel = e.path
        .substring(metadataDir.path.length)
        .replaceAll('\\', '/')
        .replaceFirst(RegExp(r'^/'), '');
    out[rel] = e.readAsStringSync().replaceAll('\r\n', '\n');
  }
  return out;
}

/// Compares expected (from STORE-LISTINGS.md) and actual (on disk).
List<String> checkInSync(
  Map<String, String> expected,
  Map<String, String> actual,
) {
  final List<String> problems = <String>[];
  for (final MapEntry<String, String> e in expected.entries) {
    final String? have = actual[e.key];
    if (have == null) {
      problems.add('fastlane/metadata/${e.key} is missing');
    } else if (have != e.value) {
      problems.add('fastlane/metadata/${e.key} differs from STORE-LISTINGS.md');
    }
  }
  for (final String k in actual.keys) {
    if (!expected.containsKey(k)) {
      problems.add(
        'fastlane/metadata/$k is unknown (not in STORE-LISTINGS.md)',
      );
    }
  }
  return problems;
}

/// Overall check for the repo under [root].
List<String> checkRepo(String root) {
  final String md = File('$root/docs/STORE-LISTINGS.md').readAsStringSync();
  final Map<String, String> expected;
  try {
    expected = parseStoreTexts(
      md.replaceAll('\r\n', '\n'),
      firstYear: CopyrightConfig.load(root).firstYear,
    );
  } on FormatException catch (e) {
    return <String>['STORE-LISTINGS.md: ${e.message}'];
  } on CopyrightConfigException catch (e) {
    return <String>['copyright config: $e'];
  }
  return <String>[
    ...checkLimits(expected),
    ...checkStatedCounts(md.replaceAll('\r\n', '\n'), expected),
    ...checkInSync(
      expected,
      readMetadataDir(Directory('$root/fastlane/metadata')),
    ),
  ];
}

void main(List<String> args) => exitCode = run(args);

/// Checks or (with --write) regenerates the metadata below [root] and returns
/// the exit code.
int run(List<String> args, {String root = '.'}) {
  final bool write = args.contains('--write');
  if (write) {
    final String md = File('$root/docs/STORE-LISTINGS.md')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    final Map<String, String> expected = parseStoreTexts(
      md,
      firstYear: CopyrightConfig.load(root).firstYear,
    );
    final List<String> limits = checkLimits(expected);
    if (limits.isNotEmpty) {
      limits.forEach(stderr.writeln);
      return 1;
    }
    final Directory dir = Directory('$root/fastlane/metadata');
    // Replace the texts only; screenshots and graphics (images/) stay.
    if (dir.existsSync()) {
      for (final FileSystemEntity e in dir.listSync(recursive: true)) {
        if (e is File && e.path.endsWith('.txt')) e.deleteSync();
      }
    }
    for (final MapEntry<String, String> e in expected.entries) {
      File('${dir.path}/${e.key}')
        ..createSync(recursive: true)
        ..writeAsStringSync(e.value);
    }
    stdout.writeln('${expected.length} files written to ${dir.path}.');
    return 0;
  }
  final List<String> problems = checkRepo(root);
  if (problems.isEmpty) {
    stdout.writeln('Store metadata OK.');
    return 0;
  }
  problems.forEach(stderr.writeln);
  return 1;
}
