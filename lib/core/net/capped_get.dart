import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Upper bound for JSON API responses (laut.fm, iTunes Search).
const int jsonMaxBytes = 512 * 1024;

/// Upper bound for downloaded cover images.
const int imageMaxBytes = 2 * 1024 * 1024;

/// Thrown when a response is larger than the allowed number of bytes.
class ResponseTooLargeException extends http.ClientException {
  ResponseTooLargeException(Uri uri, int maxBytes)
    : super('Response larger than $maxBytes bytes', uri);
}

/// GET [uri] with a hard size cap. A declared `Content-Length` above
/// [maxBytes] is refused before the body is read; otherwise the body is
/// streamed and the download aborted as soon as it passes [maxBytes], so an
/// oversized response is never fully buffered.
Future<http.Response> getCapped(
  http.Client client,
  Uri uri, {
  required int maxBytes,
  Map<String, String>? headers,
}) async {
  final request = http.Request('GET', uri);
  if (headers != null) request.headers.addAll(headers);
  final response = await client.send(request);
  final declared = response.contentLength;
  if (declared != null && declared > maxBytes) {
    // Drain nothing: cancelling the listen closes the connection.
    await response.stream.listen(null).cancel();
    throw ResponseTooLargeException(uri, maxBytes);
  }
  final builder = BytesBuilder(copy: false);
  await for (final chunk in response.stream) {
    builder.add(chunk);
    if (builder.length > maxBytes) {
      throw ResponseTooLargeException(uri, maxBytes);
    }
  }
  return http.Response.bytes(
    builder.takeBytes(),
    response.statusCode,
    headers: response.headers,
    request: response.request,
    isRedirect: response.isRedirect,
    persistentConnection: response.persistentConnection,
    reasonPhrase: response.reasonPhrase,
  );
}

/// [Uint8List] view of a capped body, for image callers.
Future<Uint8List?> getCappedImage(
  http.Client client,
  Uri uri, {
  int maxBytes = imageMaxBytes,
}) async {
  final response = await getCapped(client, uri, maxBytes: maxBytes);
  if (response.statusCode != 200 || response.bodyBytes.isEmpty) return null;
  return response.bodyBytes;
}
