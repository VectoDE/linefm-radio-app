import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/core/net/capped_get.dart';

/// In-memory HTTP cache for api.laut.fm.
///
/// Measured behaviour of api.laut.fm (2026-11-18):
/// - `current_song`/`last_songs`: `Cache-Control: public, must-revalidate`
///   WITHOUT `max-age`, but with `Expires` (for `current_song` = end of the
///   song) and `Date`. Freshness is therefore taken from `Expires - Date`.
/// - `station`, `listeners`: `max-age=N` plus `Age`.
/// - Weak `ETag`s; `If-None-Match` yields `304` (station, listeners),
///   `If-Modified-Since` never yields `304` but is sent as well in case
///   laut.fm evaluates it later.
/// - CORS only allows `If-Modified-Since` as a request header. On web the
///   cache therefore sets no conditional headers (otherwise preflight or a
///   CORS error); the browser cache handles revalidation there.
///
/// Same URL in flight -> same Future (deduplication). On network errors an
/// existing (even stale) entry is returned; it then carries the header
/// [staleHeader]. Every request aborts after [timeout] and then counts as a
/// network error.
class HttpCache {
  HttpCache({
    http.Client? client,
    this._clock = const SystemClock(),
    bool? conditionalHeaders,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client(),
       _conditional = conditionalHeaders ?? !kIsWeb;

  /// Marks a response that comes from the stale cache because of a network
  /// error.
  static const String staleHeader = 'x-linefm-stale';

  /// Marks a response that comes from the cache without network access.
  static const String cacheHeader = 'x-linefm-cache';

  /// Maximum duration of a request.
  final Duration timeout;

  final http.Client _client;
  final Clock _clock;
  final bool _conditional;
  final Map<Uri, _Entry> _entries = <Uri, _Entry>{};
  final Map<Uri, Future<http.Response>> _inFlight =
      <Uri, Future<http.Response>>{};

  /// Number of real network requests (for tests and diagnostics).
  int networkRequests = 0;

  Future<http.Response> get(Uri uri) {
    final entry = _entries[uri];
    final now = _clock.now();
    if (entry != null && now.isBefore(entry.freshUntil)) {
      return Future<http.Response>.value(
        entry.toResponse(<String, String>{cacheHeader: 'hit'}),
      );
    }
    final running = _inFlight[uri];
    if (running != null) return running;
    // Block body: remove() returns this Future; as the return value of
    // whenComplete it would wait for itself (deadlock).
    final future = _fetch(uri, entry).whenComplete(() {
      _inFlight.remove(uri);
    });
    _inFlight[uri] = future;
    return future;
  }

  /// Discards all entries (e.g. after "clear storage").
  void clear() => _entries.clear();

  void close() => _client.close();

  Future<http.Response> _fetch(Uri uri, _Entry? entry) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (_conditional && entry != null) {
      final etag = entry.headers['etag'];
      if (etag != null && etag.isNotEmpty) headers['If-None-Match'] = etag;
      final since = entry.headers['last-modified'] ?? entry.headers['date'];
      if (since != null && since.isNotEmpty) {
        headers['If-Modified-Since'] = since;
      }
    }

    final http.Response response;
    try {
      networkRequests++;
      response = await getCapped(
        _client,
        uri,
        headers: headers,
        maxBytes: jsonMaxBytes,
      ).timeout(timeout);
    } on Object {
      if (entry != null) {
        return entry.toResponse(<String, String>{staleHeader: '1'});
      }
      rethrow;
    }

    final receivedAt = _clock.now();
    if (response.statusCode == 304 && entry != null) {
      final merged = <String, String>{...entry.headers, ...response.headers};
      final refreshed = _Entry(
        statusCode: entry.statusCode,
        bodyBytes: entry.bodyBytes,
        headers: merged,
        freshUntil: freshUntil(merged, receivedAt),
      );
      _entries[uri] = refreshed;
      return refreshed.toResponse(const <String, String>{});
    }

    if (response.statusCode == 200 && !_noStore(response.headers)) {
      _entries[uri] = _Entry(
        statusCode: response.statusCode,
        bodyBytes: response.bodyBytes,
        headers: response.headers,
        freshUntil: freshUntil(response.headers, receivedAt),
      );
    }
    return response;
  }

  static bool _noStore(Map<String, String> headers) =>
      (headers['cache-control'] ?? '').toLowerCase().contains('no-store');

  /// Freshness per RFC 9111: `max-age - Age`, otherwise `Expires - Date`,
  /// otherwise stale immediately. Header names in lowercase (package:http).
  static DateTime freshUntil(Map<String, String> headers, DateTime receivedAt) {
    final cacheControl = (headers['cache-control'] ?? '').toLowerCase();
    if (cacheControl.contains('no-cache') ||
        cacheControl.contains('no-store')) {
      return receivedAt;
    }
    final maxAge = RegExp(r'max-age=(\d+)').firstMatch(cacheControl);
    final age = int.tryParse((headers['age'] ?? '').trim()) ?? 0;
    if (maxAge != null) {
      final seconds = int.parse(maxAge.group(1)!) - age;
      return seconds > 0
          ? receivedAt.add(Duration(seconds: seconds))
          : receivedAt;
    }
    final expires = parseHttpDate(headers['expires']);
    final date = parseHttpDate(headers['date']);
    if (expires != null && date != null) {
      final lifetime = expires.difference(date);
      return lifetime > Duration.zero ? receivedAt.add(lifetime) : receivedAt;
    }
    return receivedAt;
  }

  static const List<String> _months = <String>[
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];

  static final RegExp _imfDate = RegExp(
    r'(\d{1,2})[ -]([A-Za-z]{3})[ -](\d{2,4}) (\d{2}):(\d{2}):(\d{2}) GMT',
  );

  /// HTTP date (RFC 9110 IMF-fixdate, also RFC 850), without dart:io so the
  /// code runs on web.
  static DateTime? parseHttpDate(String? value) {
    if (value == null) return null;
    final m = _imfDate.firstMatch(value);
    if (m == null) return null;
    final month = _months.indexOf(m.group(2)!.toLowerCase());
    if (month < 0) return null;
    var year = int.parse(m.group(3)!);
    if (year < 100) year += year < 70 ? 2000 : 1900;
    return DateTime.utc(
      year,
      month + 1,
      int.parse(m.group(1)!),
      int.parse(m.group(4)!),
      int.parse(m.group(5)!),
      int.parse(m.group(6)!),
    );
  }
}

class _Entry {
  const _Entry({
    required this.statusCode,
    required this.bodyBytes,
    required this.headers,
    required this.freshUntil,
  });

  final int statusCode;
  final List<int> bodyBytes;
  final Map<String, String> headers;
  final DateTime freshUntil;

  http.Response toResponse(Map<String, String> extra) => http.Response.bytes(
    bodyBytes,
    statusCode,
    headers: <String, String>{...headers, ...extra},
  );
}
