// Checks the task starter tool/task.dart without starting
// commands: which commands a task triggers, help and error codes.
import 'package:flutter_test/flutter_test.dart';

import '../../tool/task.dart';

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
}
