// Counter-check of the setup list: every placeholder the
// operator has to fill, and every secret or variable a workflow
// reads, is listed in docs/SETUP.md. If something new is added, this
// test fails until the list is brought up to date.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Folders and files in which operator placeholders `{{NAME}}` may occur.
const List<String> placeholderRoots = <String>[
  'assets',
  'web',
  'packaging',
  'deploy',
  'SECURITY.md',
  'CODE_OF_CONDUCT.md',
  'CONTRIBUTING.md',
  'SUPPORT.md',
  'README.md',
  'docs/ACCESSIBILITY.md',
];

const Set<String> _textExtensions = <String>{
  'md',
  'json',
  'txt',
  'html',
  'xml',
  'yml',
  'yaml',
  'conf',
  'template',
  'plist',
  'webmanifest',
  'js',
  'toml',
  'desktop',
  'metainfo',
  'htaccess',
};

final RegExp placeholderPattern = RegExp(r'\{\{\s*([A-Z][A-Z0-9_]*)\s*\}\}');
final RegExp _secretOrVar = RegExp(r'\b(?:secrets|vars)\.([A-Z][A-Z0-9_]+)');

/// Provided by GitHub itself, nothing to set up.
const Set<String> builtInSecrets = <String>{'GITHUB_TOKEN'};

bool _isText(String path) {
  final name = path.replaceAll('\\', '/').split('/').last;
  if (name == '_headers' || name == '_redirects' || name == '.htaccess') {
    return true;
  }
  final dot = name.lastIndexOf('.');
  return dot >= 0 && _textExtensions.contains(name.substring(dot + 1));
}

Iterable<File> _files(String root) sync* {
  final type = FileSystemEntity.typeSync(root);
  if (type == FileSystemEntityType.file) {
    yield File(root);
  } else if (type == FileSystemEntityType.directory) {
    for (final e in Directory(root).listSync(recursive: true)) {
      if (e is File && _isText(e.path)) yield e;
    }
  }
}

/// All placeholder names with the first occurrence.
Map<String, String> collectPlaceholders() {
  final found = <String, String>{};
  for (final root in placeholderRoots) {
    for (final f in _files(root)) {
      final String text;
      try {
        text = f.readAsStringSync();
      } on FileSystemException {
        continue; // not a UTF-8 file
      }
      for (final m in placeholderPattern.allMatches(text)) {
        found.putIfAbsent(m.group(1)!, () => f.path.replaceAll('\\', '/'));
      }
    }
  }
  final registry =
      (jsonDecode(File('assets/legal/placeholders.json').readAsStringSync())
              as Map<String, dynamic>)['placeholders']
          as Map<String, dynamic>;
  for (final k in registry.keys) {
    found.putIfAbsent(k, () => 'assets/legal/placeholders.json');
  }
  return found;
}

/// Expressions `${{ ... }}`, also across several lines.
final RegExp _expression = RegExp(r'\$\{\{([\s\S]*?)\}\}');

/// `secrets.*`/`vars.*` from all `${{ ... }}` expressions in [text], per name
/// the line (1-based) of the first occurrence.
Map<String, int> secretsAndVarsIn(String text) {
  final found = <String, int>{};
  for (final e in _expression.allMatches(text)) {
    final body = e.group(1)!;
    for (final m in _secretOrVar.allMatches(body)) {
      final name = m.group(1)!;
      if (builtInSecrets.contains(name)) continue;
      final offset = e.start + 3 + m.start;
      found.putIfAbsent(
        name,
        () => '\n'.allMatches(text.substring(0, offset)).length + 1,
      );
    }
  }
  return found;
}

/// All `secrets.*`/`vars.*` from `${{ ... }}` expressions of the workflows and
/// local actions, with the first occurrence.
Map<String, String> collectSecretsAndVars() {
  final found = <String, String>{};
  for (final f in _files('.github')) {
    final path = f.path.replaceAll(r'\', '/');
    for (final e in secretsAndVarsIn(f.readAsStringSync()).entries) {
      found.putIfAbsent(e.key, () => '$path:${e.value}');
    }
  }
  return found;
}

/// Is [name] mentioned in [doc] (`NAME` in backticks or as `{{NAME}}`)?
bool mentioned(String doc, String name) =>
    doc.contains('`$name`') || doc.contains('{{$name}}');

void main() {
  final doc = File('docs/SETUP.md').readAsStringSync();

  test('collectors find something (guard against an empty search)', () {
    expect(collectPlaceholders(), contains('BETREIBER_NAME'));
    expect(collectSecretsAndVars(), contains('PLAY_SERVICE_ACCOUNT_JSON'));
    expect(collectSecretsAndVars(), contains('GTM_ID'));
    expect(collectSecretsAndVars(), contains('GPG_PRIVATE_KEY'));
  });

  test('every placeholder is in docs/SETUP.md', () {
    final missing = <String>[
      for (final e in collectPlaceholders().entries)
        if (!mentioned(doc, e.key)) '{{${e.key}}} (${e.value})',
    ]..sort();
    expect(missing, isEmpty, reason: 'add to SETUP.md');
  });

  test('every secret and every variable is in docs/SETUP.md', () {
    final missing = <String>[
      for (final e in collectSecretsAndVars().entries)
        if (!mentioned(doc, e.key)) '${e.key} (${e.value})',
    ]..sort();
    expect(missing, isEmpty, reason: 'add to SETUP.md');
  });

  test('no open security contact placeholder anymore', () {
    for (final path in <String>[
      'SECURITY.md',
      'CODE_OF_CONDUCT.md',
      'web/.well-known/security.txt',
    ]) {
      expect(
        File(path).readAsStringSync(),
        isNot(contains('{{SECURITY_KONTAKT}}')),
        reason: path,
      );
    }
    expect(
      File('web/.well-known/security.txt').readAsStringSync(),
      contains(
        'Contact: https://github.com/VectoDE/linefm-radio-app/security/advisories/new',
      ),
    );
  });

  test('detection: patterns and helper functions', () {
    expect(
      placeholderPattern.allMatches('a {{X_1}} b {{ Y }}').map((m) => m[1]),
      <String>['X_1', 'Y'],
    );
    expect(mentioned('Trag `FOO` ein', 'FOO'), isTrue);
    expect(mentioned('{{BAR}} fuellen', 'BAR'), isTrue);
    expect(mentioned('FOOBAR', 'FOO'), isFalse);
    // Also multi-line expressions.
    expect(
      secretsAndVarsIn(
        'a: 1\n'
        r'b: ${{'
        '\n'
        '  secrets.MULTI_A ||\n'
        r'  vars.MULTI_B }}'
        '\n'
        r'c: ${{ secrets.GITHUB_TOKEN }} ${{ vars.ONE }}'
        '\n'
        'd: secrets.NOT_IN_EXPR\n',
      ),
      <String, int>{'MULTI_A': 3, 'MULTI_B': 4, 'ONE': 5},
    );
  });
}
