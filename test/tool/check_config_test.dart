import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/check_config.dart' as tool;
import 'io_capture.dart';

/// Runs [tool.runCheck] and returns the exit code with both output streams.
Future<({int code, String out, String err})> _run(
  List<String> args, {
  String root = '.',
}) async {
  final c = await capture<int>(() => tool.runCheck(args, root: root));
  return (code: c.result, out: c.out, err: c.err);
}

const String _station = '''
# Stations.
# Required.
schemaVersion: 1

# List.
# Required.
sender:
  - kuerzel: linefm
    name: "LineFM"
    farbe: "#4B4B7D"
    logo: https://cdn.linefm.de/images/icons/main.png
''';

void main() {
  late Directory root;
  late Directory config;

  setUp(() {
    root = Directory.systemTemp.createTempSync('check_config');
    config = Directory('${root.path}/config')..createSync();
  });
  tearDown(() => root.deleteSync(recursive: true));

  File put(String name, String text) =>
      File('${config.path}/$name')..writeAsStringSync(text);

  group('the repository configuration', () {
    test('config/ passes as a whole', () async {
      final r = await _run(const <String>[]);
      expect(r.code, 0, reason: r.err);
      expect(r.out, contains('OK      config'));
    });

    test('--defines writes the defaults', () async {
      final out = File('${root.path}/app.json');
      final r = await _run(<String>['--defines', out.path]);
      expect(r.code, 0, reason: r.err);
      final json = jsonDecode(out.readAsStringSync()) as Map<String, Object?>;
      expect(json['APP_ENV'], 'dev');
      expect(json['UPDATER_CHANNEL'], 'auto');
      expect(json['TRUST_TRUSTPILOT_URL'], '');
    });
  });

  group('files', () {
    test('a missing file is an error', () async {
      final r = await _run(<String>['${config.path}/app.yaml']);
      expect(r.code, 1);
      expect(r.err, contains('File not found.'));
    });

    test('an unknown file name is an error', () async {
      final f = put('other.yaml', '# c\nkey: 1\n');
      final r = await _run(<String>[f.path]);
      expect(r.code, 1);
      expect(r.err, contains('Unknown file'));
      final odd = put('note.txt', 'x');
      expect((await _run(<String>[odd.path])).err, contains('Unknown file'));
    });

    test(
      'without arguments the yaml files of the folder are checked',
      () async {
        put('features.yaml', '# c\nshowListenerCount: true\n');
        put('readme.txt', 'ignored');
        put('b.yml', '# c\nx: 1\n');
        final r = await _run(const <String>[], root: root.path);
        expect(r.code, 1);
        expect(r.out, contains('features.yaml'));
        expect(r.err, contains('b.yml'));
        expect(r.err, isNot(contains('readme.txt')));
      },
    );
  });

  group('schema checks', () {
    test('a valid real file passes', () async {
      final f = put('features.yaml', '# c\nshowListenerCount: true\n');
      final r = await _run(<String>[f.path]);
      expect(r.code, 0, reason: r.err);
    });

    test('missing comment, missing key and unknown key', () async {
      final f = put('features.yaml', 'other: 1\n');
      final r = await _run(<String>[f.path]);
      expect(r.err, contains('The comment above "other" is missing'));
      expect(r.err, contains('Key "showListenerCount" is missing.'));
      expect(r.err, contains('Key "other" is unknown.'));
    });

    test('a comment above a group of keys is enough', () async {
      final f = put(
        'copyright.yaml',
        '# both\nfirstYear: 2026\ncontinuing: true\n',
      );
      expect((await _run(<String>[f.path])).code, 0);
    });

    test('the first line without a comment is reported', () async {
      final f = put('features.yaml', 'showListenerCount: true\n');
      expect((await _run(<String>[f.path])).err, contains('Line 1'));
    });

    test('a non-comment line above a key is no comment', () async {
      final f = put('features.yaml', 'text\nshowListenerCount: true\n');
      expect((await _run(<String>[f.path])).err, contains('Line 2'));
    });

    test('text and pattern errors', () async {
      final f = put(
        'operator.yaml',
        '# c\nname: 3\nrechtsform: ""\nvertretenDurch: ""\nstrasse: ""\n'
            'plz: "!"\nort: ""\nland: ""\nemail: "x"\ntelefon: "x"\n'
            'ustId: ""\nverantwortlichInhalt: ""\n',
      );
      final r = await _run(<String>[f.path]);
      expect(r.err, contains('"name" must be text'));
      expect(r.err, contains('"plz" has an invalid format: "!"'));
      expect(r.err, contains('"email" has an invalid format'));
    });

    test('bool, int and one-of errors', () async {
      final flag = put('features.yaml', '# c\nshowListenerCount: "yes"\n');
      expect(
        (await _run(<String>[flag.path])).err,
        contains('must be true or false'),
      );
      final low = put(
        'copyright.yaml',
        '# c\nfirstYear: 1800\ncontinuing: true\n',
      );
      expect(
        (await _run(<String>[low.path])).err,
        contains('must be a whole number from 1990 to 2100'),
      );
      final text = put(
        'copyright.yaml',
        '# c\nfirstYear: "2026"\ncontinuing: true\n',
      );
      expect((await _run(<String>[text.path])).err, contains('whole number'));
      final high = put(
        'copyright.yaml',
        '# c\nfirstYear: 2101\ncontinuing: true\n',
      );
      expect((await _run(<String>[high.path])).err, contains('whole number'));
      final channel = put('updater.yaml', '# c\nenabled: true\nchannel: x\n');
      expect(
        (await _run(<String>[channel.path])).err,
        contains('must be one of these values: auto, stable'),
      );
      final number = put('updater.yaml', '# c\nenabled: true\nchannel: 3\n');
      expect(
        (await _run(<String>[number.path])).err,
        contains('must be one of these values'),
      );
    });

    test('invalid yaml and a non-map document', () async {
      final bad = put('features.yaml', '# c\nshowListenerCount: [\n');
      final r = await _run(<String>[bad.path]);
      expect(r.err, contains('Not valid YAML'));
      expect(r.err, contains('Line '));
      final list = put('features.yaml', '# c\n- a\n- b\n');
      expect(
        (await _run(<String>[list.path])).err,
        contains('must consist of lines of the form'),
      );
      final empty = put('features.yaml', '# only a comment\n');
      expect(
        (await _run(<String>[empty.path])).err,
        contains('Key "showListenerCount" is missing.'),
      );
    });

    test('an empty trustpilot file means off, others do not', () async {
      final tp = put('trustpilot.yaml', '');
      expect((await _run(<String>[tp.path])).code, 0);
      final tpExample = put('trustpilot.example.yaml', '');
      expect((await _run(<String>[tpExample.path])).code, 1);
    });

    test('example files must carry the default values', () async {
      final f = put('features.example.yaml', '# c\nshowListenerCount: true\n');
      final r = await _run(<String>[f.path]);
      expect(r.err, contains('must have the default value'));
      final ok = put(
        'features.example.yaml',
        '# c\nshowListenerCount: false\n',
      );
      expect((await _run(<String>[ok.path])).code, 0);
    });

    test('the app example must list every key the code reads', () async {
      final example = File('config/app.example.yaml').readAsStringSync();
      final f = put('app.example.yaml', example);
      Directory('${root.path}/lib').createSync();
      Directory('${root.path}/packages/p').createSync(recursive: true);
      File('${root.path}/lib/a.dart').writeAsStringSync(
        "const a = String.fromEnvironment('APP_ENV');\n"
        "const b = bool.fromEnvironment('SOME_NEW_KEY');\n"
        "const c = String.fromEnvironment('APP_VERSION');\n"
        "const d = bool.fromEnvironment('UPDATER_ENABLED');\n"
        "const e = String.fromEnvironment('TRUSTPILOT_TEMPLATE_ID');\n"
        "const f = bool.fromEnvironment('showListenerCount');\n",
      );
      File('${root.path}/lib/note.txt').writeAsStringSync('x');
      File(
        '${root.path}/packages/p/b.dart',
      ).writeAsStringSync("const a = String.fromEnvironment('PACKAGE_KEY');\n");
      final r = await _run(<String>[f.path], root: root.path);
      expect(r.err, contains('Key "SOME_NEW_KEY" is missing'));
      expect(r.err, contains('Key "PACKAGE_KEY" is missing'));
      expect(r.err, isNot(contains('APP_VERSION')));
      expect(r.err, isNot(contains('UPDATER_ENABLED')));
      expect(r.err, isNot(contains('TRUSTPILOT_TEMPLATE_ID')));
      expect(r.err, isNot(contains('showListenerCount')));
    });

    test('the app example check copes with broken yaml and no code', () async {
      final f = put('app.example.yaml', '# c\nAPP_ENV: [\n');
      final r = await _run(<String>[f.path], root: root.path);
      expect(r.code, 1);
    });
  });

  group('stations', () {
    test('a valid file passes', () async {
      final f = put('stations.yaml', _station);
      final r = await _run(<String>[f.path], root: root.path);
      expect(r.code, 0, reason: r.err);
    });

    test('json stations get no comment check', () async {
      final f = put('stations.json', 'not json');
      final r = await _run(<String>[f.path], root: root.path);
      expect(r.code, 1);
      expect(r.err, isNot(contains('The comment above')));
    });

    test('an empty list is reported', () async {
      final f = put(
        'stations.yaml',
        '# c\nschemaVersion: 1\n# c\nsender: []\n',
      );
      final r = await _run(<String>[f.path], root: root.path);
      expect(r.code, 1);
      expect(r.err, isNotEmpty);
    });

    test('a list with only hidden stations is reported', () async {
      final f = put(
        'stations.yaml',
        '${_station.trimRight()}\n    aktiv: false\n',
      );
      final r = await _run(<String>[f.path], root: root.path);
      expect(r.code, 1);
      expect(r.err, contains('No station is active'));
    });

    test('a missing logo file is an error', () async {
      final f = put(
        'stations.yaml',
        '${_station.trimRight()}\n    logoDatei: assets/images/stations/x.png\n',
      );
      final r = await _run(<String>[f.path], root: root.path);
      expect(r.err, contains('The logo file'));
      expect(r.err, contains('Line '));
      Directory('${root.path}/assets/images/stations')
          .createSync(recursive: true);
      File('${root.path}/assets/images/stations/x.png')
          .writeAsBytesSync(<int>[1]);
      expect((await _run(<String>[f.path], root: root.path)).code, 0);
    });
  });

  group('--defines', () {
    test('real files override the defaults', () async {
      put(
        'app.yaml',
        File('config/app.example.yaml')
            .readAsStringSync()
            .replaceFirst('APP_ENV: dev', 'APP_ENV: prod'),
      );
      put('features.yaml', '# c\nshowListenerCount: true\n');
      put('updater.yaml', '# c\nenabled: true\nchannel: beta\n');
      put('trustpilot.yaml', '');
      final out = File('${root.path}/o.json');
      final r = await _run(<String>['--defines', out.path], root: root.path);
      expect(r.code, 0, reason: r.err);
      expect(r.out, contains('applied.'));
      final json = jsonDecode(out.readAsStringSync()) as Map<String, Object?>;
      expect(json['APP_ENV'], 'prod');
      expect(json['showListenerCount'], true);
      expect(json['UPDATER_CHANNEL'], 'beta');
      expect(json['TRUSTPILOT_TEMPLATE_ID'], '');
    });

    test('an invalid real file aborts without writing', () async {
      put('features.yaml', '# c\nshowListenerCount: 3\n');
      final out = File('${root.path}/o.json');
      final r = await _run(<String>['--defines', out.path], root: root.path);
      expect(r.code, 1);
      expect(r.err, contains('check_config: ERROR'));
      expect(out.existsSync(), isFalse);
    });

    test('--defines with a missing value is a file list', () async {
      final r = await _run(<String>['--defines'], root: root.path);
      expect(r.code, 1);
      expect(r.err, contains('File not found.'));
    });
  });

  test('main sets the exit code', () async {
    final previous = exitCode;
    addTearDown(() => exitCode = previous);
    await capture<void>(() => tool.main(<String>['${config.path}/nope.yaml']));
    expect(exitCode, 1);
  });
}
