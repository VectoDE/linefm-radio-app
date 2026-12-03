import 'dart:convert';
import 'dart:io';

import '../../tool/fetch_font_fallback.dart' as tool;
import '../../tool/web_postbuild.dart' show sha256Hex;
import 'io_capture.dart';

const String robotoLine =
    "String _robotoUrl = '\${configuration.fontFallbackBaseUrl}"
    "roboto/v1/r.woff2';";

const String fontData = '''
List<NotoFont> getFallbackFontList() => <NotoFont>[
  NotoFont('Noto Sans', 'notosans/v1/a.woff2', index: 0),
  NotoFont('Noto Sans SC', 'notosanssc/v1/b.woff2', index: 1),
];
''';

/// A loopback server that serves [files] and counts the requests per path.
class FontServer {
  FontServer(this.server) {
    server.listen((HttpRequest request) {
      final String path = request.uri.path.substring(1);
      hits[path] = (hits[path] ?? 0) + 1;
      final int? forced = status;
      if (forced != null) {
        request.response.statusCode = forced;
      } else if (files.containsKey(path)) {
        request.response.add(files[path]!);
      } else {
        request.response.statusCode = 404;
      }
      request.response.close();
    });
  }

  final HttpServer server;
  final Map<String, List<int>> files = <String, List<int>>{};
  final Map<String, int> hits = <String, int>{};
  int? status;

  String get url => 'http://127.0.0.1:${server.port}/';
}

/// Temporary folder, loopback font server and HTTP client of one test.
class FontCliFixture {
  late Directory tmp;
  late FontServer server;
  late HttpClient client;

  String p(String name) => '${tmp.path}/$name';

  /// Writes a fake SDK (font list, Roboto in canvaskit) and returns the path of
  /// the font list file.
  String writeSdk({String data = fontData, bool roboto = true}) {
    final File f = File(p('engine/font_fallback_data.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync(data);
    if (roboto) {
      File(p('engine/canvaskit/fonts.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync(robotoLine);
    }
    return f.path;
  }

  /// Writes a lock file for the served fonts and returns its path.
  String writeLock({String? source, bool withRoboto = false}) {
    final List<tool.FallbackFont> fonts = <tool.FallbackFont>[
      for (final (String name, String path) in <(String, String)>[
        ('Noto Sans', 'notosans/v1/a.woff2'),
        ('Noto Sans SC', 'notosanssc/v1/b.woff2'),
        if (withRoboto) ('Roboto', 'roboto/v1/r.woff2'),
      ])
        tool.FallbackFont(
          name,
          path,
          sha256: sha256Hex(utf8.encode(path)),
          bytes: path.length,
        ),
    ];
    final File f = File(p('lock.json'))
      ..writeAsStringSync(
        tool.encodeLock(
          engineRevision: 'rev',
          source: source ?? server.url,
          fonts: fonts,
        ),
      );
    return f.path;
  }

  Future<({int code, String out, String err})> cli(List<String> args) async {
    final c = await capture<int>(() => tool.runCli(args));
    return (code: c.result, out: c.out, err: c.err);
  }

  Future<void> setUp() async {
    tmp = Directory.systemTemp.createTempSync('fff_cli');
    server = FontServer(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    for (final String path in <String>[
      'notosans/v1/a.woff2',
      'notosanssc/v1/b.woff2',
      'roboto/v1/r.woff2',
    ]) {
      server.files[path] = utf8.encode(path);
    }
    client = HttpClient();
  }

  Future<void> tearDown() async {
    client.close(force: true);
    await server.server.close(force: true);
    tmp.deleteSync(recursive: true);
  }
}
