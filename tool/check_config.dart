// Checks the configuration folder config/ (structure also for the operator details).
//
//   dart run tool/check_config.dart              check the whole folder
//   dart run tool/check_config.dart file.yaml    only this file(s)
//   dart run tool/check_config.dart --defines config/app.json
//       writes the build values (app + features + updater: default values,
//       overridden by config/app.yaml, features.yaml and updater.yaml, if
//       present) as
//       flat JSON for `flutter build --dart-define-from-file=...`.
//
// Rules:
// - All files are YAML with comments. Each file has a fixed
//   name; unknown files are an error.
// - Above every key there is a comment (meaning, required/optional,
//   values/format, default, example). If it is missing, that is an error.
// - Every *.example.yaml contains ALL keys of its schema, no
//   others, with the right type and exactly the default value.
// - Real files (without "example", not in the repo per .gitignore) are
//   checked if they exist.
// - config/stations.yaml is the only real file in the repo and is checked
//   strictly (lib/domain/stations_config.dart, same rule as in the app).
// - app.example.yaml must contain every value that the app code reads via
//   String/bool.fromEnvironment (except those from features, the UPDATER_*
//   values from updater.yaml and the values set by the build: APP_VERSION,
//   APP_COMMIT, LINEFM_PERF_MARKS, SCREENSHOT_MODE).
//
// New topic = new entry in [_schemas]; loading path and CI stay the same.
// Exit code 0 = all good, 1 = at least one error.

import 'dart:convert';
import 'dart:io';

import 'package:linefm_radio/domain/stations_config.dart';
import 'package:yaml/yaml.dart';

import 'copyright_config.dart';

/// Type and default value of a key.
sealed class _Type {
  const _Type();
  Object get standard;
}

class _Str extends _Type {
  const _Str([this.pattern, this.standard = '']);
  final String? pattern;
  @override
  final String standard;
}

class _Bool extends _Type {
  const _Bool([this.standard = false]);
  @override
  final bool standard;
}

class _Int extends _Type {
  const _Int(this.min, this.max, this.standard);
  final int min;
  final int max;
  @override
  final int standard;
}

class _OneOf extends _Type {
  const _OneOf(this.values);
  final List<String> values;
  @override
  String get standard => values.first;
}

const _str = _Str();
const _bool = _Bool();
const _https = _Str(r'^$|^https://\S+$');
const _hex24 = _Str(r'^$|^[0-9a-f]{24}$');

const Map<String, Map<String, _Type>> _schemas = <String, Map<String, _Type>>{
  'app': <String, _Type>{
    'APP_ENV': _OneOf(<String>['dev', 'prod']),
    'WEB_BASE_URL': _Str(r'^https://\S*[^/\s]$', 'https://app.linefm.de'),
    'UMAMI_URL': _https,
    'UMAMI_WEBSITE_ID': _str,
    'SENTRY_DSN': _https,
    'SENTRY_ENVIRONMENT': _str,
    'FIREBASE_ENABLED': _bool,
    'FIREBASE_API_KEY': _str,
    'FIREBASE_PROJECT_ID': _str,
    'FIREBASE_MESSAGING_SENDER_ID': _str,
    'FIREBASE_APP_ID_ANDROID': _str,
    'FIREBASE_APP_ID_IOS': _str,
    'FIREBASE_APP_ID_MACOS': _str,
    'FIREBASE_APP_ID_WEB': _str,
    'WS_ENABLED': _bool,
    'GSC_VERIFICATION': _str,
    'GTM_ID': _Str(r'^$|^GTM-[A-Z0-9]+$'),
    'GA4_MEASUREMENT_ID': _Str(r'^$|^G-[A-Z0-9]+$'),
    'TRUST_GRIDINSOFT_URL': _https,
    'STATIONS_URL': _https,
  },
  'copyright': <String, _Type>{
    'firstYear': _Int(copyrightMinYear, copyrightMaxYear, 2026),
    'continuing': _Bool(true),
  },
  'features': <String, _Type>{'showListenerCount': _bool},
  'operator': <String, _Type>{
    'name': _str,
    'rechtsform': _str,
    'vertretenDurch': _str,
    'strasse': _str,
    'plz': _Str(r'^$|^[0-9A-Za-z -]{3,10}$'),
    'ort': _str,
    'land': _str,
    'email': _Str(r'^$|^[^@\s]+@[^@\s]+\.[^@\s]+$'),
    'telefon': _Str(r'^$|^\+?[0-9 ()/-]{5,30}$'),
    'ustId': _str,
    'verantwortlichInhalt': _str,
  },
  'telemetry': <String, _Type>{
    'umamiUrl': _https,
    'umamiWebsiteId': _str,
    'sentryDsn': _https,
    'sentryEnvironment': _str,
    'firebaseEnabled': _bool,
  },
  'trustpilot': <String, _Type>{
    'profileUrl': _Str(
      r'^$|^https://(www|de)\.trustpilot\.com/review/[A-Za-z0-9.-]+/?$',
    ),
    'businessUnitId': _hex24,
    'templateId': _hex24,
  },
  'updater': <String, _Type>{
    'enabled': _bool,
    'channel': _OneOf(<String>['auto', 'stable', 'rc', 'beta', 'alpha']),
  },
};

void main(List<String> args) => exitCode = runCheck(args);

/// [path] below [root]; the plain [path] for the current folder.
String _in(String root, String path) => root == '.' ? path : '$root/$path';

/// Runs the checks and returns the exit code. [root] is the project folder
/// that holds config/, lib/ and packages/ (default: the current folder).
int runCheck(List<String> args, {String root = '.'}) {
  if (args.length == 2 && args.first == '--defines') {
    return _writeDefines(File(args[1]), root);
  }
  final files = args.isEmpty
      ? (Directory(_in(root, 'config'))
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.yaml') || f.path.endsWith('.yml'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      : <File>[for (final a in args) File(a)];
  var failed = false;
  for (final file in files) {
    final name = file.uri.pathSegments.last;
    final notes = <String>[];
    final errors = file.existsSync()
        ? _check(file, name, notes, root)
        : <String>['File not found.'];
    for (final n in notes) {
      stdout.writeln('NOTE    ${file.path}: $n');
    }
    if (errors.isEmpty) {
      stdout.writeln('OK      ${file.path}');
    } else {
      failed = true;
      for (final e in errors) {
        stderr.writeln('check_config: ERROR ${file.path}: $e');
      }
    }
  }
  return failed ? 1 : 0;
}

List<String> _check(File file, String name, List<String> notes, String root) {
  final text = file.readAsStringSync();
  if (name.startsWith('stations') &&
      (name.endsWith('.yaml') || name.endsWith('.json'))) {
    return <String>[
      if (name.endsWith('.yaml')) ..._missingComments(text),
      ..._checkStations(file, notes, root),
    ];
  }
  final match = RegExp(r'^([a-z]+)(\.example)?\.ya?ml$').firstMatch(name);
  final schema = match == null ? null : _schemas[match.group(1)];
  if (match == null || schema == null) {
    return <String>[
      'Unknown file. Allowed are stations.yaml and '
          '${_schemas.keys.map((k) => '$k(.example).yaml').join(', ')}.',
    ];
  }
  final example = match.group(2) != null;
  return <String>[
    ..._missingComments(text),
    ..._checkSchema(
      text,
      schema,
      example: example,
      emptyMeansOff: match.group(1) == 'trustpilot',
    ),
    if (example && match.group(1) == 'app') ..._appKeysInCode(text, root),
  ];
}

/// Every top-level key needs a comment directly above it; several keys
/// under one comment (group) are allowed, a blank line in between is not.
/// The station fields are explained by the comment block above `sender:`.
List<String> _missingComments(String text) {
  final errors = <String>[];
  final lines = const LineSplitter().convert(text);
  final key = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*:');
  for (var i = 0; i < lines.length; i++) {
    if (!key.hasMatch(lines[i])) continue;
    var j = i - 1;
    while (j >= 0 && key.hasMatch(lines[j])) {
      j--;
    }
    if (j < 0 || !lines[j].trimLeft().startsWith('#')) {
      errors.add(
        'Line ${i + 1}: The comment above "${lines[i].split(':').first}" is '
        'missing (meaning, required/optional, values, default, example).',
      );
    }
  }
  return errors;
}

Map<String, Object?>? _readYaml(String text, List<String> errors) {
  try {
    final data = loadYaml(text);
    if (data is YamlMap) {
      return <String, Object?>{
        for (final e in data.entries) '${e.key}': e.value,
      };
    }
    if (data == null) return <String, Object?>{};
    errors.add('The file must consist of lines of the form "key: value".');
  } on YamlException catch (e) {
    final span = e.span;
    final line = span == null ? '' : 'Line ${span.start.line + 1}: ';
    errors.add(
      '${line}Not valid YAML (${e.message}). Common causes: tab instead of '
      'spaces or "#" without quotes.',
    );
  }
  return null;
}

List<String> _checkSchema(
  String text,
  Map<String, _Type> schema, {
  required bool example,
  bool emptyMeansOff = false,
}) {
  final errors = <String>[];
  final data = _readYaml(text, errors);
  if (data == null) return errors;
  // An empty real file means "off" (e.g. config/trustpilot.yaml).
  if (data.isEmpty && !example && emptyMeansOff) return errors;
  for (final key in schema.keys) {
    if (!data.containsKey(key)) errors.add('Key "$key" is missing.');
  }
  for (final MapEntry(:key, :value) in data.entries) {
    final type = schema[key];
    if (type == null) {
      errors.add('Key "$key" is unknown. Allowed: ${schema.keys.join(', ')}.');
      continue;
    }
    switch (type) {
      case _Bool():
        if (value is! bool) {
          errors.add('"$key" must be true or false (without quotes).');
        }
      case _Int(:final min, :final max):
        if (value is! int || value < min || value > max) {
          errors.add('"$key" must be a whole number from $min to $max.');
        }
      case _OneOf(:final values):
        if (value is! String || !values.contains(value)) {
          errors.add(
            '"$key" must be one of these values: ${values.join(', ')}.',
          );
        }
      case _Str(:final pattern):
        if (value is! String) {
          errors.add('"$key" must be text (in doubt, in quotes).');
        } else if (pattern != null && !RegExp(pattern).hasMatch(value)) {
          errors.add('"$key" has an invalid format: "$value".');
        }
    }
    if (example && value != type.standard) {
      errors.add(
        '"$key" must have the default value in the example file '
        '(${jsonEncode(type.standard)}).',
      );
    }
  }
  return errors;
}

// Build values from config/updater.yaml (key in the file -> define name).
const Map<String, String> _updaterDefines = <String, String>{
  'enabled': 'UPDATER_ENABLED',
  'channel': 'UPDATER_CHANNEL',
};

// Build values from config/trustpilot.yaml (key in the file -> define name).
// The real file is committed; missing or empty = Trustpilot is off.
const Map<String, String> _trustpilotDefines = <String, String>{
  'profileUrl': 'TRUST_TRUSTPILOT_URL',
  'businessUnitId': 'TRUSTPILOT_BUSINESS_UNIT_ID',
  'templateId': 'TRUSTPILOT_TEMPLATE_ID',
};

// Set by the build, release or screenshot workflow, never by the operator.
const Set<String> _injectedKeys = <String>{
  'APP_VERSION',
  'APP_COMMIT',
  'LINEFM_PERF_MARKS',
  'SCREENSHOT_MODE',
};

List<String> _appKeysInCode(String text, String root) {
  final data = _readYaml(text, <String>[]) ?? const <String, Object?>{};
  final source =
      <Directory>[Directory(_in(root, 'lib')), Directory(_in(root, 'packages'))]
          .where((d) => d.existsSync())
          .expand((d) => d.listSync(recursive: true))
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .map((f) => f.readAsStringSync())
          .join();
  final read = RegExp(r"(?:String|bool)\.fromEnvironment\('([A-Za-z0-9_]+)'")
      .allMatches(source)
      .map((m) => m.group(1)!)
      .toSet();
  final features = _schemas['features']!.keys.toSet();
  return <String>[
    for (final key
        in read
            .difference(features)
            .difference(_injectedKeys)
            .difference(_updaterDefines.values.toSet())
            .difference(_trustpilotDefines.values.toSet()))
      if (!data.containsKey(key))
        'Key "$key" is missing (read by the app code).',
  ];
}

List<String> _checkStations(File file, List<String> notes, String root) {
  final result = parseStationsConfigBytes(file.readAsBytesSync());
  notes.addAll(result.notes.map((n) => n.toString()));
  final errors = <String>[for (final e in result.errors) e.toString()];
  if (!result.ok && errors.isEmpty) {
    errors.add('At least one station must be shown (aktiv: true).');
  }
  for (final e in result.entries) {
    final asset = e.logoAsset;
    if (asset != null && !File(_in(root, asset)).existsSync()) {
      errors.add(
        '${e.line == null ? '' : 'Line ${e.line}: '}The logo file '
        '"$asset" does not exist. Put it there or omit logoDatei.',
      );
    }
  }
  return errors;
}

/// Build values for --dart-define-from-file: default values of the schemas,
/// overridden by config/app.yaml, config/features.yaml,
/// config/updater.yaml and config/trustpilot.yaml (validated; updater keys as
/// UPDATER_*, Trustpilot keys as TRUST_TRUSTPILOT_URL and TRUSTPILOT_*).
int _writeDefines(File out, String root) {
  final values = <String, Object>{};
  for (final topic in <String>['app', 'features', 'updater', 'trustpilot']) {
    final schema = _schemas[topic]!;
    String name(String key) => switch (topic) {
      'updater' => _updaterDefines[key]!,
      'trustpilot' => _trustpilotDefines[key]!,
      _ => key,
    };
    for (final e in schema.entries) {
      values[name(e.key)] = e.value.standard;
    }
    final real = File(_in(root, 'config/$topic.yaml'));
    if (!real.existsSync()) continue;
    final text = real.readAsStringSync();
    final errors = _checkSchema(
      text,
      schema,
      example: false,
      emptyMeansOff: topic == 'trustpilot',
    );
    if (errors.isNotEmpty) {
      for (final e in errors) {
        stderr.writeln('check_config: ERROR ${real.path}: $e');
      }
      return 1;
    }
    // The schema check above rejects null values, so every value is set.
    for (final e in _readYaml(text, <String>[])!.entries) {
      values[name(e.key)] = e.value!;
    }
    stdout.writeln('${real.path} applied.');
  }
  out.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(values)}\n',
  );
  stdout.writeln('${out.path} written.');
  return 0;
}
