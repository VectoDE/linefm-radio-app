import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/gen_legal_html.dart' as tool;
import 'io_capture.dart';

void _copy(Directory from, Directory to) {
  to.createSync(recursive: true);
  for (final FileSystemEntity e in from.listSync()) {
    final String name = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
    if (e is Directory) {
      _copy(e, Directory('${to.path}/$name'));
    } else if (e is File) {
      e.copySync('${to.path}/$name');
    }
  }
}

void main() {
  late Directory root;
  late Directory out;

  String p(String path) => '${root.path}/$path';

  Future<({int code, String out, String err})> run(
    List<String> args, {
    String? at,
  }) async {
    final c = await capture<int>(
      () => tool.run(
        <String>['--out=${out.path}', ...args],
        root: at ?? root.path,
        clock: () => DateTime.utc(2027, 3, 4, 12),
      ),
    );
    return (code: c.result, out: c.out, err: c.err);
  }

  Map<String, Object?> json(String path) =>
      jsonDecode(File(p(path)).readAsStringSync()) as Map<String, Object?>;

  setUp(() {
    root = Directory.systemTemp.createTempSync('gen_legal');
    out = Directory('${root.path}/out')..createSync();
    _copy(Directory('assets/legal'), Directory(p('assets/legal')));
    _copy(Directory('tool/pages'), Directory(p('tool/pages')));
  });
  tearDown(() => root.deleteSync(recursive: true));

  Map<String, String> allValues() {
    final Map<String, Object?> reg =
        json('assets/legal/placeholders.json')['placeholders']!
            as Map<String, Object?>;
    return <String, String>{for (final String k in reg.keys) k: 'x-$k'};
  }

  test('writes every page for both languages with open placeholders', () async {
    final r = await run(const <String>[]);
    expect(r.code, 0, reason: r.err);
    for (final String kind in <String>[...tool.legalKinds, ...tool.infoKinds]) {
      expect(File('${out.path}/$kind/index.html').existsSync(), isTrue);
      expect(File('${out.path}/$kind/en/index.html').existsSync(), isTrue);
      expect(File('${out.path}/$kind/legal.css').existsSync(), isTrue);
    }
    expect(r.out, contains('(providers: none)'));
    expect(r.out, contains('Open placeholders ('));
    expect(r.out, contains('noindex until all placeholders are filled'));
  });

  test('the repository root is the default', () async {
    final c = await capture<int>(
      () => tool.run(<String>[
        '--out=${out.path}',
        '--providers=umami, sentry',
        '--base-url=https://example.org',
      ]),
    );
    expect(c.result, 0, reason: c.err);
    expect(c.out, contains('(providers: umami, sentry)'));
    expect(
      File('${out.path}/privacy/index.html').readAsStringSync(),
      contains('https://example.org'),
    );
  });

  test('all values filled: nothing is open and strict passes', () async {
    final File values = File(p('values.json'))
      ..writeAsStringSync(jsonEncode(allValues()));
    final r = await run(<String>['--values=${values.path}', '--strict']);
    expect(r.code, 0, reason: r.err);
    expect(r.out, isNot(contains('Open placeholders')));
  });

  test('strict reports required entries and files with placeholders', () async {
    File(p('SECURITY.md')).writeAsStringSync('contact {{SECURITY_MAIL}}');
    final r = await run(const <String>['--strict']);
    expect(r.code, 1);
    expect(r.err, contains('required entries missing'));
    expect(r.err, contains('SECURITY.md still contains placeholders'));
    final lenient = await run(const <String>[]);
    expect(lenient.code, 0);
  });

  test('strict with only a file problem still fails', () async {
    final File values = File(p('values.json'))
      ..writeAsStringSync(jsonEncode(allValues()));
    File(p('CODE_OF_CONDUCT.md')).writeAsStringSync('{{A}} {{B}}');
    final r = await run(<String>['--values=${values.path}', '--strict']);
    expect(r.code, 1);
    expect(r.err, isNot(contains('required entries missing')));
    expect(r.err, contains('CODE_OF_CONDUCT.md'));
  });

  test('invalid providers and base URLs return 2', () async {
    final providers = await run(const <String>['--providers=nope']);
    expect(providers.code, 2);
    expect(providers.err, contains('gen_legal_html: ERROR:'));
    final url = await run(const <String>['--base-url=ftp://insecure']);
    expect(url.code, 2);
  });

  test('--values must be an object', () async {
    final File values = File(p('values.json'))..writeAsStringSync('[1]');
    await expectLater(
      run(<String>['--values=${values.path}']),
      throwsFormatException,
    );
  });

  test('a legal text with the wrong path is an error', () async {
    final Map<String, Object?> doc = json('assets/legal/en/legal_notice.json')
      ..['path'] = 'other';
    File(p('assets/legal/en/legal_notice.json'))
        .writeAsStringSync(jsonEncode(doc));
    final r = await run(const <String>[]);
    expect(r.code, 2);
    expect(r.err, contains('must carry "path": "legal-notice"'));
  });

  test('--fill-assets writes the values into the source texts', () async {
    final File values = File(p('values.json'))
      ..writeAsStringSync(
        jsonEncode(<String, String>{'BETREIBER_NAME': 'Muster GmbH'}),
      );
    final before = File(p('assets/legal/de/legal_notice.json'))
        .readAsStringSync();
    expect(before, contains('BETREIBER_NAME'));
    final r = await run(<String>['--values=${values.path}', '--fill-assets']);
    expect(r.code, 0, reason: r.err);
    final after = File(p('assets/legal/de/legal_notice.json'))
        .readAsStringSync();
    expect(after, contains('Muster GmbH'));
  });

  group('sitemap', () {
    test('an existing sitemap gets the draft pages', () async {
      final File sitemap = File('${out.path}/sitemap.xml')
        ..writeAsStringSync(File('web/sitemap.xml').readAsStringSync());
      final File values = File(p('values.json'))
        ..writeAsStringSync(jsonEncode(allValues()));
      final r = await run(<String>['--values=${values.path}']);
      expect(r.code, 0, reason: r.err);
      expect(sitemap.readAsStringSync(), contains('2027-03-04'));
    });

    test('an unchanged sitemap is not rewritten', () async {
      final File sitemap = File('${out.path}/sitemap.xml')
        ..writeAsStringSync('<urlset></urlset>');
      final File values = File(p('values.json'))
        ..writeAsStringSync(jsonEncode(allValues()));
      final r = await run(<String>['--values=${values.path}']);
      expect(r.code, 0, reason: r.err);
      expect(sitemap.existsSync(), isTrue);
    });
  });

  test('main stores the exit code', () async {
    final int previous = exitCode;
    addTearDown(() => exitCode = previous);
    await capture<void>(() => tool.main(<String>['--providers=nope']));
    expect(exitCode, 2);
  });
}
