// Checks the task starter tool/task.dart without starting
// commands: which commands a task triggers, help and error codes.
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/task.dart' hide main;
import '../../tool/task.dart' as task_tool show main;
import 'io_capture.dart';

class _FakeProcess implements Process {
  _FakeProcess(this._code);
  final int _code;

  @override
  Future<int> get exitCode async => _code;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('every task has a description and at least one command', () {
    expect(tasks, isNotEmpty);
    for (final MapEntry<String, TaskDef> e in tasks.entries) {
      expect(e.value.description, isNotEmpty, reason: e.key);
      expect(e.value.build(const <String>[]), isNotEmpty, reason: e.key);
    }
  });

  test('the required tasks exist', () {
    expect(
      tasks.keys,
      containsAll(<String>[
        'format',
        'analyze',
        'test',
        'gen-l10n',
        'web-build',
        'check',
      ]),
    );
  });

  test('check matches CI: format, analyzer, tests', () {
    final List<Command> cmds = tasks['check']!.build(const <String>[]);
    expect(cmds, <Command>[
      <String>['dart', 'format', '--output=none', '--set-exit-if-changed', '.'],
      <String>['flutter', 'analyze', '--fatal-infos'],
      <String>['flutter', 'test'],
    ]);
  });

  test('test passes arguments through', () {
    expect(
      tasks['test']!.build(<String>['test/tool/task_test.dart']).single,
      <String>['flutter', 'test', 'test/tool/task_test.dart'],
    );
  });

  test('web-build calls build, fallback fonts and postbuild in this order', () {
    final List<Command> cmds = tasks['web-build']!.build(const <String>[]);
    expect(cmds.length, 3);
    expect(cmds[0], containsAll(<String>['build', 'web', '--wasm']));
    expect(cmds[1], contains('tool/fetch_font_fallback.dart'));
    expect(cmds[2], contains('tool/web_postbuild.dart'));
  });

  test('Windows starts flutter and dart via the .bat files', () {
    expect(resolveExecutable('flutter', windows: true), 'flutter.bat');
    expect(resolveExecutable('dart', windows: true), 'dart.bat');
    expect(resolveExecutable('flutter', windows: false), 'flutter');
  });

  test('help names all tasks', () {
    final String help = helpText();
    for (final String name in tasks.keys) {
      expect(help, contains(name));
    }
  });

  test('unknown task and missing argument return code 2', () async {
    expect(await run(const <String>['gibtsnicht']), 2);
    expect(await run(const <String>[]), 2);
    expect(await run(const <String>['help']), 0);
  });

  test('--help prints the help and succeeds', () async {
    final c = await capture<int>(() => run(const <String>['--help']));
    expect(c.result, 0);
    expect(c.out, contains('Usage: dart tool/task.dart'));
  });

  test('an unknown task prints the help on stderr', () async {
    final c = await capture<int>(() => run(const <String>['nope']));
    expect(c.result, 2);
    expect(c.err, contains('Unknown task "nope".'));
  });

  test('outside the repo root the run stops', () async {
    final c = await capture<int>(
      () => run(const <String>['format'], pubspecPath: 'no/such/pubspec.yaml'),
    );
    expect(c.result, 2);
    expect(c.err, contains('pubspec.yaml is missing'));
  });

  test('a task runs its commands in order', () async {
    final List<List<String>> started = <List<String>>[];
    final c = await capture<int>(
      () => run(
        const <String>['test', 'a_test.dart'],
        start: (String exe, List<String> args) async {
          started.add(<String>[exe, ...args]);
          return 0;
        },
      ),
    );
    expect(c.result, 0);
    expect(started.single.sublist(1), <String>['test', 'a_test.dart']);
    expect(c.out, contains('> flutter test a_test.dart'));
  });

  test('the first failing command aborts with its exit code', () async {
    int calls = 0;
    final c = await capture<int>(
      () => run(
        const <String>['check'],
        start: (String exe, List<String> args) async {
          calls++;
          return 7;
        },
      ),
    );
    expect(c.result, 7);
    expect(calls, 1);
    expect(c.err, contains('exited with code 7'));
  });

  test('startInherited hands the console to the process', () async {
    String? seenExecutable;
    List<String>? seenArguments;
    ProcessStartMode? seenMode;
    final int code = await startInherited(
      'tool',
      const <String>['a', 'b'],
      spawn:
          (
            String executable,
            List<String> arguments, {
            ProcessStartMode mode = ProcessStartMode.normal,
            bool runInShell = false,
          }) async {
            seenExecutable = executable;
            seenArguments = arguments;
            seenMode = mode;
            return _FakeProcess(5);
          },
    );
    expect(code, 5);
    expect(seenExecutable, 'tool');
    expect(seenArguments, <String>['a', 'b']);
    expect(seenMode, ProcessStartMode.inheritStdio);
  });

  test('main stores the exit code', () async {
    final int previous = exitCode;
    addTearDown(() => exitCode = previous);
    await capture<void>(() => task_tool.main(const <String>['help']));
    expect(exitCode, 0);
  });
}
