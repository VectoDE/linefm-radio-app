import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:linefm_radio/data/config/stations_source.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/stations_config.dart';

import '../../support/in_memory_prefs_store.dart';
import 'stations_source_helpers.dart';

/// Response that knows its final URL, as browsers report it.
class _UrlResponse extends http.BaseResponse
    implements http.BaseResponseWithUrl {
  _UrlResponse(this.url, int status, {Map<String, String>? headers})
    : super(status, headers: headers ?? const <String, String>{});

  @override
  final Uri url;
}

/// Client with a streamed answer whose body cannot be cancelled cleanly.
class _StreamClient extends http.BaseClient {
  _StreamClient(this.answer);

  final http.StreamedResponse Function(http.BaseRequest) answer;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      answer(request);
}

http.StreamedResponse _brokenCancel(int status, Map<String, String> headers) {
  final controller = StreamController<List<int>>(
    onCancel: () => throw StateError('cancel failed'),
  );
  return http.StreamedResponse(controller.stream, status, headers: headers);
}

void main() {
  final fixture = File('test/fixtures/stations/stations_6.json')
      .readAsStringSync();
  final url = Uri.parse('https://app.linefm.de/stations.yaml');

  setUp(() => installBundledStations(parseStationsConfig(fixture)));

  StationsUpdater updater(http.Client? client, InMemoryPrefsStore prefs) =>
      StationsUpdater(
        url: url,
        prefs: prefs,
        appVersion: '1.0.0',
        client: client,
        conditionalHeaders: true,
      );

  http.Response json(String body, {String? etag}) => http.Response.bytes(
    utf8.encode(body),
    200,
    headers: <String, String>{
      'content-type': 'application/json',
      'etag': ?etag,
    },
  );

  group('bundled list', () {
    test('is read from the given bundle', () async {
      final bundle = _Bundle(<String, String>{
        stationsAssetPath: File('config/stations.yaml').readAsStringSync(),
      });
      await loadBundledStations(bundle);
      expect(bundle.loaded, <String>[stationsAssetPath]);
      expect(stationsCatalog, isNotEmpty);
    });

    test('comes from the app package by default', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await loadBundledStations();
      expect(stationsCatalog, isNotEmpty);
    });
  });

  group('stored version', () {
    Future<StationsUpdater> withStored(String raw) async {
      final prefs = InMemoryPrefsStore();
      await prefs.writeStationsCache(raw);
      return updater(null, prefs);
    }

    test('text that is no JSON is ignored', () async {
      expect((await withStored('{nope')).applyCached(), isFalse);
    });

    test('empty, foreign and unusable content is ignored', () async {
      for (final raw in <String>[
        '',
        '[]',
        jsonEncode(<String, Object?>{'v': '0.0.1'}),
        jsonEncode(<String, Object?>{'v': '1.0.0', 'url': 'https://x/'}),
        jsonEncode(<String, Object?>{
          'v': '1.0.0',
          'url': url.toString(),
          'body': 5,
        }),
        jsonEncode(<String, Object?>{
          'v': '1.0.0',
          'url': url.toString(),
          'body': '{"sender":[]}',
        }),
      ]) {
        expect((await withStored(raw)).applyCached(), isFalse, reason: raw);
      }
    });

    test('a stored version without a usable ETag is applied', () async {
      for (final etag in <Object?>[null, '', 7]) {
        final u = await withStored(
          jsonEncode(<String, Object?>{
            'v': '1.0.0',
            'url': url.toString(),
            'etag': etag,
            'body': fixture,
          }),
        );
        expect(u.applyCached(), isTrue, reason: '$etag');
      }
    });

    test('without an address nothing is applied', () {
      final u = StationsUpdater(
        url: null,
        prefs: InMemoryPrefsStore(),
        appVersion: '1',
      );
      expect(u.applyCached(), isFalse);
    });
  });

  group('refresh', () {
    test('an empty ETag header counts as none', () async {
      final prefs = InMemoryPrefsStore();
      final u = updater(checked((_) async => json(fixture, etag: '')), prefs);
      expect(await u.refresh(), StationsUpdateOutcome.unchanged);
      final cache =
          jsonDecode(prefs.readStationsCache()!) as Map<String, Object?>;
      expect(cache['etag'], isNull);
    });

    test(
      'without an own client the default client is used and closed',
      () async {
        final seen = <Uri>[];
        final outcome = await http.runWithClient(
          () => updater(null, InMemoryPrefsStore()).refresh(),
          () => checked((r) async {
            seen.add(r.url);
            return json(fixture);
          }),
        );
        expect(outcome, StationsUpdateOutcome.unchanged);
        expect(seen.first, url);
      },
    );

    test('a body that breaks off is a failure', () async {
      final u = updater(
        _StreamClient(
          (_) => http.StreamedResponse(
            Stream<List<int>>.error(http.ClientException('reset')),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          ),
        ),
        InMemoryPrefsStore(),
      );
      expect(await u.refresh(), StationsUpdateOutcome.failed);
    });

    test(
      'a redirect whose body cannot be cancelled is still refused',
      () async {
        final u = StationsUpdater(
          url: Uri.parse('https://github.com/o/r/releases/download/v1/s.yaml'),
          prefs: InMemoryPrefsStore(),
          appVersion: '1',
          client: _StreamClient(
            (_) => _brokenCancel(302, const <String, String>{
              'location': 'https://evil.example/s.yaml',
            }),
          ),
        );
        expect(await u.refresh(), StationsUpdateOutcome.rejected);
      },
    );

    test('the one release redirect works with a stubborn first body', () async {
      var calls = 0;
      final u = StationsUpdater(
        url: Uri.parse('https://github.com/o/r/releases/download/v1/s.yaml'),
        prefs: InMemoryPrefsStore(),
        appVersion: '1',
        client: _StreamClient((r) {
          calls++;
          if (calls == 1) {
            return _brokenCancel(302, const <String, String>{
              'location':
                  'https://objects.githubusercontent.com/github-production/s',
            });
          }
          return http.StreamedResponse(const Stream<List<int>>.empty(), 404);
        }),
      );
      expect(await u.refresh(), StationsUpdateOutcome.rejected);
      expect(calls, 2);
    });
  });

  group('limits', () {
    final big = List<int>.filled(stationsConfigMaxBytes + 1, 32);
    const yaml = <String, String>{'content-type': 'application/json'};

    test('a list above the size cap is rejected', () async {
      final u = updater(
        _StreamClient(
          (_) => http.StreamedResponse(
            Stream<List<int>>.value(big),
            200,
            headers: yaml,
          ),
        ),
        InMemoryPrefsStore(),
      );
      expect(await u.refresh(), StationsUpdateOutcome.rejected);
    });

    test('a checksum list above its cap is rejected', () async {
      final u = updater(
        _StreamClient((r) {
          final sums = r.url.pathSegments.last == 'SHA256SUMS.txt';
          return http.StreamedResponse(
            Stream<List<int>>.value(
              sums
                  ? List<int>.filled(StationsUpdater.checksumsMaxBytes + 1, 32)
                  : utf8.encode(fixture),
            ),
            200,
            headers: sums ? const {'content-type': 'text/plain'} : yaml,
          );
        }),
        InMemoryPrefsStore(),
      );
      expect(await u.refresh(), StationsUpdateOutcome.rejected);
    });

    test('a slow server ends in a failure', () async {
      final u = StationsUpdater(
        url: url,
        prefs: InMemoryPrefsStore(),
        appVersion: '1',
        timeout: const Duration(milliseconds: 20),
        client: _StreamClient(
          (_) => http.StreamedResponse(
            StreamController<List<int>>().stream,
            200,
            headers: yaml,
          ),
        ),
      );
      expect(await u.refresh(), StationsUpdateOutcome.failed);
    });

    test('a release redirect without a location is no hop', () {
      expect(
        StationsUpdater.releaseRedirectTarget(
          http.Response('', 302),
          Uri.parse('https://github.com/o/r/releases/download/v1/s.yaml'),
        ),
        isNull,
      );
    });
  });

  group('rejectReason', () {
    test('a browser that reports a foreign final address is refused', () {
      expect(
        StationsUpdater.rejectReason(
          _UrlResponse(Uri.parse('https://evil.example/s.yaml'), 200),
          url,
        ),
        'foreign host',
      );
      expect(
        StationsUpdater.rejectReason(
          _UrlResponse(Uri.parse('http://app.linefm.de/s.yaml'), 200),
          url,
        ),
        'foreign host',
      );
      expect(
        StationsUpdater.rejectReason(
          _UrlResponse(url, 200, headers: const {'content-type': 'text/html'}),
          url,
        ),
        startsWith('not YAML/JSON'),
      );
    });

    test('a release asset host is accepted for a GitHub download', () {
      final target = Uri.parse(
        'https://github.com/o/r/releases/download/v1/s.yaml',
      );
      expect(
        StationsUpdater.rejectReason(
          _UrlResponse(
            Uri.parse('https://objects.githubusercontent.com/x'),
            200,
            headers: const {'content-type': 'application/octet-stream'},
          ),
          target,
        ),
        isNull,
      );
    });
  });

  group('readLimited', () {
    test('an error of the stream reaches the caller', () async {
      await expectLater(
        StationsUpdater.readLimited(
          Stream<List<int>>.error(StateError('x')),
          10,
        ),
        throwsStateError,
      );
    });

    test('more than the limit gives null, exactly the limit passes', () async {
      expect(
        await StationsUpdater.readLimited(
          Stream<List<int>>.fromIterable(<List<int>>[
            <int>[1, 2, 3],
            <int>[4, 5, 6],
          ]),
          4,
        ),
        isNull,
      );
      expect(
        await StationsUpdater.readLimited(
          Stream<List<int>>.value(<int>[1, 2, 3]),
          3,
        ),
        <int>[1, 2, 3],
      );
    });
  });
}

class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);

  final Map<String, String> files;
  final List<String> loaded = <String>[];

  @override
  Future<ByteData> load(String key) async {
    loaded.add(key);
    final bytes = utf8.encode(files[key]!);
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }
}
