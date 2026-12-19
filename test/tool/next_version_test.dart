import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/release/next_version.dart' as tool;
import 'io_capture.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('next_version'));
  tearDown(() => dir.deleteSync(recursive: true));

  String write(String name, String text) {
    final f = File('${dir.path}/$name')..writeAsStringSync(text);
    return f.path;
  }

  String items(List<List<String>> labels) => write(
    'items.json',
    jsonEncode(<Object>[
      for (final l in labels)
        <String, Object>{
          'labels': <Object>[
            for (final n in l) <String, String>{'name': n},
          ],
        },
    ]),
  );

  Future<({int code, String out, String err})> run(List<String> args) async {
    final c = await capture<int>(() => tool.run(args));
    return (code: c.result, out: c.out, err: c.err);
  }

  test('without --items the run stops with code 2', () async {
    final r = await run(<String>['--tags', write('tags.txt', '')]);
    expect(r.code, 2);
    expect(r.err, contains('--items is missing.'));
  });

  test(
    'no release yet starts with 0.1.0 (alpha because of a feature)',
    () async {
      final r = await run(<String>[
        '--items',
        items(<List<String>>[
          <String>['typ:feature'],
        ]),
      ]);
      expect(r.code, 0);
      expect(r.out, contains('last=\n'));
      expect(r.out, contains('version=0.1.0\n'));
      expect(r.out, contains('tag=v0.1.0\n'));
      expect(r.out, contains('prerelease='));
      expect(r.out, isNot(contains('note=')));
    },
  );

  test('a stable 0.x release gets a patch and the 0.9 note', () async {
    final r = await run(<String>[
      '--tags',
      write('tags.txt', 'v0.2.0\nv0.1.0\nnoise\n'),
      '--items',
      items(const <List<String>>[]),
      '--subjects',
      write('subjects.txt', 'fix: x\n'),
    ]);
    expect(r.code, 0);
    expect(r.out, contains('last=v0.2.0\n'));
    expect(r.out, contains('version=0.2.1\n'));
    expect(r.out, contains('stage=stable\n'));
    expect(r.out, contains('prerelease=true\n'));
    expect(r.out, contains('note=only owner tasks are open'));
  });

  test('closed milestones raise the minor version', () async {
    final r = await run(<String>[
      '--tags',
      write('tags.txt', 'v0.1.0\n'),
      '--items',
      items(<List<String>>[
        <String>['bug'],
      ]),
      '--milestones',
      write('milestones.json', '[{"title":"v0.3"},{"title":"other"}]'),
    ]);
    expect(r.code, 0);
    expect(r.out, contains('version=0.3.0\n'));
    expect(r.out, contains('stage=stable\n'));
  });

  test('main sets the exit code', () async {
    final previous = exitCode;
    addTearDown(() => exitCode = previous);
    await capture<void>(() => tool.main(<String>[]));
    expect(exitCode, 2);
  });

  test('a valid pin is printed as the next version', () async {
    final r = await run(<String>['--items', items([]), '--pin', '1.2.3']);
    expect(r.code, 0);
    expect(r.out, contains('last=\n'));
    expect(r.out, contains('version=1.2.3\n'));
    expect(r.out, contains('tag=v1.2.3\n'));
    expect(r.out, contains('stage=stable\n'));
    expect(r.out, contains('prerelease=false\n'));
  });

  test('a prerelease pin stays a prerelease', () async {
    final r = await run(<String>[
      '--items',
      items([]),
      '--pin',
      '0.1.0-alpha.1',
    ]);
    expect(r.code, 0);
    expect(r.out, contains('version=0.1.0-alpha.1\n'));
    expect(r.out, contains('stage=alpha\n'));
    expect(r.out, contains('prerelease=true\n'));
  });

  test('an invalid pin is rejected', () async {
    final r = await run(<String>[
      '--items',
      items([]),
      '--pin',
      'not-a-version',
    ]);
    expect(r.code, 2);
    expect(r.err, contains('is not a release version'));
  });
}
