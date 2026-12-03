// Enables or disables the optional Firebase integration.
//
//   dart run tool/enable_firebase.dart             enable
//   dart run tool/enable_firebase.dart --disable   back to the stub
//   dart run tool/enable_firebase.dart --merge-config
//       additionally merge FIREBASE_CONFIG_JSON (environment variable, JSON
//       object with FIREBASE_* keys) into config/app.json (CI route)
//
// Standard builds contain no Firebase code: the package is not listed in
// pubspec.yaml. Only this script adds it (spec 2.3).
import 'dart:convert';
import 'dart:io';

const _hookPath = 'lib/services/telemetry/firebase_hook.dart';
const _hookTemplate = 'tool/templates/firebase_hook.dart.tpl';
const _stubTemplate = 'tool/templates/firebase_hook_stub.dart.tpl';
const _packagePath = 'packages/linefm_firebase';
const _configPath = 'config/app.json';

/// Runs `flutter` with [args]; [executable] only differs in tests.
Future<ProcessResult> runFlutter(
  List<String> args, {
  Future<ProcessResult> Function(
        String executable,
        List<String> arguments, {
        bool runInShell,
      })
      run =
      Process.run,
}) => run('flutter', args, runInShell: true);

Future<void> main(List<String> args) async {
  exitCode = await runEnable(
    args,
    environment: Platform.environment,
    flutter: runFlutter,
  );
}

/// Thrown for every error that ends the script with exit code 1.
class _Failure implements Exception {
  _Failure(this.message);
  final String message;
}

/// Runs the script below [root] and returns the exit code. [environment] holds
/// FIREBASE_CONFIG_JSON, [flutter] starts the `flutter` command.
Future<int> runEnable(
  List<String> args, {
  required Map<String, String> environment,
  required Future<ProcessResult> Function(List<String> args) flutter,
  String root = '.',
}) async {
  try {
    await _run(args, environment, flutter, root);
    return 0;
  } on _Failure catch (e) {
    stderr.writeln(e.message);
    return 1;
  }
}

Future<void> _run(
  List<String> args,
  Map<String, String> environment,
  Future<ProcessResult> Function(List<String> args) flutter,
  String root,
) async {
  final disable = args.contains('--disable');
  final mergeConfig = args.contains('--merge-config');

  if (!File('$root/pubspec.yaml').existsSync()) {
    throw _Failure(
      'Please run from the project root (pubspec.yaml is missing).',
    );
  }

  if (disable) {
    await _flutter(flutter, ['pub', 'remove', 'linefm_firebase']);
    File('$root/$_stubTemplate').copySync('$root/$_hookPath');
    stdout.writeln('Firebase disabled, stub restored.');
    return;
  }

  if (mergeConfig) _mergeConfigFromEnv(environment, root);

  await _flutter(flutter, [
    'pub',
    'add',
    'linefm_firebase',
    '--path',
    _packagePath,
  ]);
  File('$root/$_hookTemplate').copySync('$root/$_hookPath');
  stdout.writeln(
    'Firebase enabled. For the build, set FIREBASE_ENABLED=true and the '
    'FIREBASE_* values in config/app.json (see docs/telemetry.md).',
  );
}

void _mergeConfigFromEnv(Map<String, String> environment, String root) {
  final raw = environment['FIREBASE_CONFIG_JSON'];
  if (raw == null || raw.trim().isEmpty) {
    throw _Failure('FIREBASE_CONFIG_JSON is not set.');
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException catch (e) {
    throw _Failure('FIREBASE_CONFIG_JSON is not valid JSON: ${e.message}');
  }
  if (decoded is! Map<String, Object?>) {
    throw _Failure('FIREBASE_CONFIG_JSON must be a JSON object.');
  }
  final file = File('$root/$_configPath');
  final current = file.existsSync()
      ? jsonDecode(file.readAsStringSync()) as Map<String, Object?>
      : <String, Object?>{};
  for (final entry in decoded.entries) {
    if (entry.key.startsWith('FIREBASE_')) current[entry.key] = entry.value;
  }
  current['FIREBASE_ENABLED'] = true;
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(current)}\n',
  );
  stdout.writeln('FIREBASE_* merged into $_configPath.');
}

Future<void> _flutter(
  Future<ProcessResult> Function(List<String> args) flutter,
  List<String> args,
) async {
  final result = await flutter(args);
  stdout.write(result.stdout);
  stderr.write(result.stderr);
  if (result.exitCode != 0) {
    throw _Failure('flutter ${args.join(' ')} failed (${result.exitCode}).');
  }
}
