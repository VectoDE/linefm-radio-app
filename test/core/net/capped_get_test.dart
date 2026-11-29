import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/core/net/capped_get.dart';

/// Client that streams [chunks] without a Content-Length header and records
/// how many chunks were pulled before the download stopped.
class _ChunkClient extends http.BaseClient {
  _ChunkClient(this.chunks, {this.declared});

  final int chunks;
  final int? declared;
  int pulled = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final controller = StreamController<List<int>>();
    var i = 0;
    controller
      ..onListen = () {
        void push() {
          if (controller.isClosed) return;
          if (i >= chunks) {
            unawaited(controller.close());
            return;
          }
          i++;
          pulled++;
          controller.add(List<int>.filled(1024, 1));
          scheduleMicrotask(push);
        }

        push();
      }
      ..onCancel = () {
        i = chunks;
      };
    return http.StreamedResponse(
      controller.stream,
      200,
      contentLength: declared,
      request: request,
    );
  }
}

void main() {
  final uri = Uri.parse('https://api.laut.fm/x');

  test('returns small bodies with status and headers', () async {
    final client = MockClient(
      (_) async => http.Response('{"a":1}', 200, headers: {'etag': '"1"'}),
    );
    final r = await getCapped(client, uri, maxBytes: 100);
    expect(r.statusCode, 200);
    expect(r.body, '{"a":1}');
    expect(r.headers['etag'], '"1"');
  });

  test('refuses a declared Content-Length above the cap', () async {
    final client = _ChunkClient(10, declared: 10 * 1024);
    await expectLater(
      getCapped(client, uri, maxBytes: 2048),
      throwsA(isA<ResponseTooLargeException>()),
    );
    expect(client.pulled, lessThanOrEqualTo(1));
  });

  test('aborts a streamed body as soon as it passes the cap', () async {
    final client = _ChunkClient(1000);
    await expectLater(
      getCapped(client, uri, maxBytes: 4 * 1024),
      throwsA(isA<ResponseTooLargeException>()),
    );
    expect(client.pulled, lessThan(10));
  });

  test('image helper returns null for errors and empty bodies', () async {
    expect(
      await getCappedImage(
        MockClient((_) async => http.Response('', 200)),
        uri,
      ),
      isNull,
    );
    expect(
      await getCappedImage(
        MockClient((_) async => http.Response('x', 404)),
        uri,
      ),
      isNull,
    );
    expect(
      await getCappedImage(
        MockClient((_) async => http.Response('x', 200)),
        uri,
      ),
      isNotNull,
    );
  });
}
