import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/data/artwork/cached_cover_image.dart';
import 'package:linefm_radio/data/artwork/cover_disk_cache.dart';

class _NoCache implements CoverDiskCache {
  @override
  Future<Uint8List?> read(String url) async => null;

  @override
  Future<void> write(String url, Uint8List bytes) async {}

  @override
  Future<void> setMaxBytes(int maxBytes) async {}

  @override
  Future<void> clear() async {}
}

void main() {
  final uri = Uri.parse('https://cdn.linefm.de/cover.jpg');

  test('without an own client the default client is used and closed', () async {
    final seen = <Uri>[];
    final bytes = await http.runWithClient(
      () => defaultCoverFetcher(uri),
      () => MockClient((r) async {
        seen.add(r.url);
        return http.Response.bytes(<int>[9, 8, 7], 200);
      }),
    );
    expect(bytes, <int>[9, 8, 7]);
    expect(seen, <Uri>[uri]);
  });

  test('a failing default client is closed as well', () async {
    await expectLater(
      http.runWithClient(
        () => defaultCoverFetcher(uri),
        () => MockClient((r) async => http.Response('', 404)),
      ),
      throwsA(isA<http.ClientException>()),
    );
  });

  test('providers are equal by URL and describe themselves', () {
    final a = CachedCoverImage('https://x/a.jpg', cache: _NoCache());
    final b = CachedCoverImage('https://x/a.jpg', cache: _NoCache());
    final c = CachedCoverImage('https://x/c.jpg', cache: _NoCache());
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(c));
    expect(a, isNot('https://x/a.jpg'));
    expect(a.toString(), 'CachedCoverImage("https://x/a.jpg")');
  });
}
