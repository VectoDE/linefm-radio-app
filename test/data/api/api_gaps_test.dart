import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/data/api/http_cache.dart';
import 'package:linefm_radio/data/api/laut_api.dart';
import 'package:linefm_radio/data/api/laut_parsers.dart';

void main() {
  group('LautApiException', () {
    final uri = Uri.parse('https://api.laut.fm/x');

    test('names the message, the status and the address', () {
      expect(
        LautApiException(uri, 'HTTP 500', statusCode: 500).toString(),
        'LautApiException(HTTP 500, 500, https://api.laut.fm/x)',
      );
      expect(
        LautApiException(uri, 'broken JSON').toString(),
        'LautApiException(broken JSON, https://api.laut.fm/x)',
      );
    });
  });

  group('HttpLautApi', () {
    test('works with its own cache and the real address', () async {
      final api = HttpLautApi();
      expect(api.cache, isA<HttpCache>());
      api.cache.close();
    });

    test('an own cache and base address are used', () async {
      final seen = <Uri>[];
      final cache = HttpCache(
        client: MockClient((r) async {
          seen.add(r.url);
          return http.Response('{}', 200);
        }),
      );
      final api = HttpLautApi(
        cache: cache,
        baseUri: Uri.parse('https://example.test'),
      );
      await api.listeners('linefm');
      expect(seen.single.host, 'example.test');
    });
  });

  group('HttpCache', () {
    test('clear forgets cached answers', () async {
      var calls = 0;
      final cache = HttpCache(
        client: MockClient((r) async {
          calls++;
          return http.Response(
            '1',
            200,
            headers: <String, String>{'cache-control': 'max-age=600'},
          );
        }),
      );
      final uri = Uri.parse('https://api.laut.fm/a');
      await cache.get(uri);
      await cache.get(uri);
      expect(calls, 1);
      cache.clear();
      await cache.get(uri);
      expect(calls, 2);
    });

    test('an unknown month name is no date', () {
      expect(HttpCache.parseHttpDate('Mon, 01 Foo 2026 00:00:00 GMT'), isNull);
      expect(
        HttpCache.parseHttpDate('Mon, 01 Jan 2026 00:00:00 GMT'),
        DateTime.utc(2026),
      );
      expect(HttpCache.parseHttpDate(null), isNull);
      expect(HttpCache.parseHttpDate('yesterday'), isNull);
    });
  });

  group('LautParsers.secureMediaUrl', () {
    test('loopback http is accepted in debug builds only', () {
      expect(
        LautParsers.secureMediaUrl('http://127.0.0.1/a.jpg'),
        'http://127.0.0.1/a.jpg',
      );
      expect(
        LautParsers.secureMediaUrl('http://127.0.0.1/a.jpg', debug: false),
        isNull,
      );
      expect(
        LautParsers.secureMediaUrl('http://localhost/a.jpg', debug: false),
        isNull,
      );
    });
  });
}
