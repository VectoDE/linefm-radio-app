// Unified task runner for Windows, Linux and macOS, without an additional
// runtime dependency (dart: only).
//
// Run from the repo root:
//   dart tool/task.dart <task> [arguments]
//
// "dart tool/task.dart" instead of "dart run tool/task.dart": with "run" Dart also builds
// the native-asset hooks of the dependencies (Rust, GTK), which is slow and needs
// the system packages on Linux. The tasks here do not need that.
//
// For tasks see [tasks] or "dart tool/task.dart help". Description:
// docs/DEVELOPMENT.md.
import 'dart:io';

/// One command: program and arguments.
typedef Command = List<String>;

/// A named task that consists of one or more commands.
class TaskDef {
  const TaskDef(this.description, this.build);

  final String description;

  /// Returns the commands. [args] are the arguments after the task name.
  final List<Command> Function(List<String> args) build;
}

/// Tasks. The order matches what the CI does (ci.yml).
final Map<String, TaskDef> tasks = <String, TaskDef>{
  'pub-get': TaskDef(
    'Fetch dependencies (respect the lock file)',
    (_) => <Command>[
      <String>['flutter', 'pub', 'get', '--enforce-lockfile'],
    ],
  ),
  'format': TaskDef(
    'Format Dart code',
    (_) => <Command>[
      <String>['dart', 'format', '.'],
    ],
  ),
  'format-check': TaskDef(
    'Check formatting without changing files (like the CI)',
    (_) => <Command>[
      <String>['dart', 'format', '--output=none', '--set-exit-if-changed', '.'],
    ],
  ),
  'analyze': TaskDef(
    'Analyzer with fatal-infos (like the CI)',
    (_) => <Command>[
      <String>['flutter', 'analyze', '--fatal-infos'],
    ],
  ),
  'test': TaskDef(
    'Tests. All without arguments, otherwise the given files or folders',
    (List<String> args) => <Command>[
      <String>['flutter', 'test', ...args],
    ],
  ),
  'gen-l10n': TaskDef(
    'Regenerate localisation (lib/l10n/gen)',
    (_) => <Command>[
      <String>['flutter', 'gen-l10n'],
    ],
  ),
  'store-metadata': TaskDef(
    'Check store metadata. With --write, regenerate from docs/STORE-LISTINGS.md',
    (List<String> args) => <Command>[
      <String>['dart', 'tool/store_metadata.dart', ...args],
    ],
  ),
  'web-build': TaskDef(
    'Build the web version (build, fallback fonts, postbuild) into build/web',
    (_) => <Command>[
      <String>[
        'flutter',
        'build',
        'web',
        '--release',
        '--wasm',
        '--no-web-resources-cdn',
        '--dart-define-from-file=config/app.json',
        '--base-href',
        '/',
      ],
      <String>[
        'dart',
        'tool/fetch_font_fallback.dart',
        'build/web',
        '--strict',
      ],
      <String>['dart', 'tool/web_postbuild.dart', 'build/web'],
    ],
  ),
  'check': TaskDef(
    'Everything that should run before submitting a change: format, analyzer, tests',
    (_) => <Command>[
      ...tasks['format-check']!.build(const <String>[]),
      ...tasks['analyze']!.build(const <String>[]),
      ...tasks['test']!.build(const <String>[]),
    ],
  ),
};

/// Appends the extension on Windows that starting without a shell needs.
String resolveExecutable(String name, {required bool windows}) {
  if (!windows) return name;
  if (name == 'flutter' || name == 'dart') return '$name.bat';
  return name;
}

/// For tests: formats the help.
String helpText() {
  final StringBuffer b = StringBuffer(
    'Usage: dart tool/task.dart <task> [arguments]\n\nTasks:\n',
  );
  final int width = tasks.keys.fold<int>(
    0,
    (int m, String k) => k.length > m ? k.length : m,
  );
  for (final MapEntry<String, TaskDef> e in tasks.entries) {
    b.writeln('  ${e.key.padRight(width)}  ${e.value.description}');
  }
  return b.toString();
}

/// Starts a process like [Process.start]; replaced in tests.
typedef ProcessSpawner = Future<Process> Function(
  String executable,
  List<String> arguments, {
  ProcessStartMode mode,
  bool runInShell,
});

/// Starts [executable] with the console of this process and returns its exit
/// code.
Future<int> startInherited(
  String executable,
  List<String> arguments, {
  ProcessSpawner spawn = Process.start,
}) async {
  final Process p = await spawn(
    executable,
    arguments,
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );
  return p.exitCode;
}

/// Runs the task named by the first argument and returns the exit code.
/// [start] runs one command; [pubspecPath] is the file that marks the root.
Future<int> run(
  List<String> args, {
  Future<int> Function(String executable, List<String> arguments) start =
      startInherited,
  String pubspecPath = 'pubspec.yaml',
}) async {
  if (args.isEmpty || args.first == 'help' || args.first == '--help') {
    stdout.write(helpText());
    return args.isEmpty ? 2 : 0;
  }
  final TaskDef? task = tasks[args.first];
  if (task == null) {
    stderr.writeln('Unknown task "${args.first}".\n');
    stderr.write(helpText());
    return 2;
  }
  if (!File(pubspecPath).existsSync()) {
    stderr.writeln('Please run from the repo root (pubspec.yaml is missing).');
    return 2;
  }
  for (final Command c in task.build(args.sublist(1))) {
    final String exe = resolveExecutable(c.first, windows: Platform.isWindows);
    stdout.writeln('> ${c.join(' ')}');
    final int code = await start(exe, c.sublist(1));
    if (code != 0) {
      stderr.writeln('Aborted: "${c.join(' ')}" exited with code $code.');
      return code;
    }
  }
  return 0;
}

Future<void> main(List<String> args) async {
  exitCode = await run(args);
}
