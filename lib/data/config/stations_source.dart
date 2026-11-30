import 'dart:async';
import 'dart:convert';
import 'dart:typed_data' show BytesBuilder;

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:http/http.dart' as http;
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/data/storage/prefs_store.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/stations_config.dart';

/// Bundled station list (the only source).
const String stationsAssetPath = 'config/stations.yaml';

/// Loads the bundled station list. main() waits for it before audio,
/// CarPlay, alarms and deep links start; the file is a few KB and lives in
/// the app package (no network).
Future<void> loadBundledStations([AssetBundle? bundle]) async {
  final text = await (bundle ?? rootBundle).loadString(
    stationsAssetPath,
    cache: false,
  );
  installBundledStations(parseStationsConfig(text));
}

/// Result of a fetch (for tests and logging).
enum StationsUpdateOutcome {
  /// No address configured: only the bundled list.
  disabled,

  /// 304: the stored version is current.
  notModified,

  /// New version applied.
  applied,

  /// Valid, but equal to the current list.
  unchanged,

  /// Response discarded (wrong host, too large, invalid ...).
  rejected,

  /// Network error or timeout.
  failed,
}

/// Fetches the station list at startup from the fixed address `STATIONS_URL`
/// (set at build time) and applies it if it passes validation.
///
/// Security:
/// - https only, host exactly the configured one, no redirects (not even to
///   the same host; the file lives at a fixed address).
///   Single exception: a `github.com` release download may redirect once to
///   the release asset host ([releaseRedirectTarget]).
/// - Size limited before (Content-Length) and while reading (streamed).
/// - YAML/JSON/text only (Content-Type), strict schema
///   ([parseStationsConfig]).
/// - Invalid or empty lists are never applied; the previous list stays.
/// - The SHA-256 of the file must match its line in `SHA256SUMS.txt` from
///   the same directory (for a release: the same release). Missing list,
///   missing line or mismatch: rejected, the previous list stays.
/// - Streams always go through `stream.laut.fm/<kuerzel>`; the file cannot
///   set stream addresses.
///
/// Storage: the last valid version (with ETag) only after confirmed storage
/// consent, like the cover cache ([PrefsStore.writeStationsCache]).
class StationsUpdater {
  StationsUpdater({
    required this.url,
    required this._prefs,
    required this.appVersion,
    this._client,
    bool? conditionalHeaders,
    this.timeout = const Duration(seconds: 10),
  }) : _conditional = conditionalHeaders ?? !kIsWeb;

  /// Fixed address or null (then no network fetch).
  final Uri? url;

  /// Stored versions only apply to the same app version; after an update the
  /// bundled file is at least as current.
  final String appVersion;
  final Duration timeout;

  final PrefsStore _prefs;
  final http.Client? _client;
  final bool _conditional;

  /// ETag of the currently applied version (from storage).
  String? _etag;

  /// Validates `STATIONS_URL`: https only, with a host, without credentials,
  /// fragment or foreign port. Otherwise null (no fetch).
  static Uri? parseUrl(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        (uri.hasPort && uri.port != 443)) {
      logError('STATIONS_URL invalid, station list will not be reloaded');
      return null;
    }
    return uri;
  }

  /// Applies the last validly reloaded version from storage. Synchronous and
  /// without network (main(), before the first frame).
  bool applyCached() {
    final target = url;
    if (target == null) return false;
    final raw = _prefs.readStationsCache();
    if (raw == null || raw.isEmpty) return false;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, Object?> ||
          data['v'] != appVersion ||
          data['url'] != target.toString() ||
          data['body'] is! String) {
        return false;
      }
      final result = parseStationsConfig(
        data['body']! as String,
        knownLogoAssets: bundledStationLogoAssets,
      );
      if (!result.ok) return false;
      applyStations(result.active.map(stationFromConfig).toList());
      final etag = data['etag'];
      _etag = etag is String && etag.isNotEmpty ? etag : null;
      return true;
    } on FormatException {
      return false;
    }
  }

  /// Fetches the current version in the background. Never throws.
  Future<StationsUpdateOutcome> refresh() async {
    final target = url;
    if (target == null) return StationsUpdateOutcome.disabled;
    final client = _client ?? http.Client();
    try {
      return await _refresh(client, target).timeout(timeout);
    } on TimeoutException {
      return StationsUpdateOutcome.failed;
    } on Object catch (e) {
      logError('Station list not reloaded', e);
      return StationsUpdateOutcome.failed;
    } finally {
      if (_client == null) client.close();
    }
  }

  Future<StationsUpdateOutcome> _refresh(http.Client client, Uri target) async {
    final etag = _etag;
    http.Request build(Uri uri) {
      final request = http.Request('GET', uri)
        ..followRedirects = false
        ..headers['Accept'] =
            'application/yaml, application/json;q=0.9, text/plain;q=0.5';
      if (_conditional && etag != null) {
        request.headers['If-None-Match'] = etag;
      }
      return request;
    }

    var response = await client.send(build(target));
    // A GitHub release download answers with one redirect to the release
    // asset host. That single hop is the only redirect ever followed.
    final hop = releaseRedirectTarget(response, target);
    if (hop != null) {
      await _discard(response);
      response = await client.send(build(hop));
    }
    final status = response.statusCode;
    if (status == 304 && etag != null) {
      await _discard(response);
      return StationsUpdateOutcome.notModified;
    }
    final reason = rejectReason(response, target, requested: hop);
    if (reason != null) {
      await _discard(response);
      logError('Station list discarded: $reason');
      return StationsUpdateOutcome.rejected;
    }
    final bytes = await readLimited(response.stream, stationsConfigMaxBytes);
    if (bytes == null) {
      logError('Station list discarded: larger than allowed');
      return StationsUpdateOutcome.rejected;
    }
    final checksum = await _verifyChecksum(client, target, bytes);
    if (checksum != null) {
      logError('Station list discarded: $checksum');
      return StationsUpdateOutcome.rejected;
    }
    final result = parseStationsConfigBytes(
      bytes,
      knownLogoAssets: bundledStationLogoAssets,
    );
    if (!result.ok) {
      logError('Station list discarded: ${result.errors.take(3).join('; ')}');
      return StationsUpdateOutcome.rejected;
    }
    final changed = applyStations(
      result.active.map(stationFromConfig).toList(),
    );
    final newEtag = response.headers['etag'];
    _etag = newEtag != null && newEtag.isNotEmpty ? newEtag : null;
    await _prefs.writeStationsCache(
      jsonEncode(<String, Object?>{
        'v': appVersion,
        'url': target.toString(),
        'etag': _etag,
        'body': utf8.decode(bytes),
      }),
    );
    return changed
        ? StationsUpdateOutcome.applied
        : StationsUpdateOutcome.unchanged;
  }

  /// Upper bound for SHA256SUMS.txt (one line per release file).
  @visibleForTesting
  static const int checksumsMaxBytes = 64 * 1024;

  /// Address of the checksum list next to [target]: same directory, file
  /// `SHA256SUMS.txt` (for a release download the same release).
  @visibleForTesting
  static Uri checksumsUrl(Uri target) {
    final r = target.resolve('SHA256SUMS.txt');
    return Uri(
      scheme: r.scheme,
      host: r.host,
      port: r.hasPort ? r.port : null,
      path: r.path,
    );
  }

  /// Fetches SHA256SUMS.txt (same rules as the list itself, including the
  /// one release redirect, no conditional request) and compares the SHA-256
  /// of [bytes] with the line for the list's file name. Returns the reason
  /// for a rejection, or null if the checksum matches.
  Future<String?> _verifyChecksum(
    http.Client client,
    Uri target,
    List<int> bytes,
  ) async {
    final sumsUrl = checksumsUrl(target);
    http.Request build(Uri uri) => http.Request('GET', uri)
      ..followRedirects = false
      ..headers['Accept'] = 'text/plain, application/octet-stream;q=0.5';
    var response = await client.send(build(sumsUrl));
    final hop = releaseRedirectTarget(response, sumsUrl);
    if (hop != null) {
      await _discard(response);
      response = await client.send(build(hop));
    }
    final reason = rejectReason(response, sumsUrl, requested: hop);
    if (reason != null) {
      await _discard(response);
      return 'checksum not retrievable ($reason)';
    }
    final raw = await readLimited(response.stream, checksumsMaxBytes);
    if (raw == null) return 'checksum list too large';
    final name = target.pathSegments.isEmpty ? '' : target.pathSegments.last;
    final expected = expectedChecksum(
      utf8.decode(raw, allowMalformed: true),
      name,
    );
    if (expected == null) return 'no checksum for $name';
    final actual = sha256.convert(bytes).toString();
    return actual == expected ? null : 'checksum mismatch';
  }

  /// Hex SHA-256 for [fileName] from `sha256sum` output (`<hex>  <name>` or
  /// `<hex> *<name>`), lower case; null if missing or malformed.
  @visibleForTesting
  static String? expectedChecksum(String sums, String fileName) {
    if (fileName.isEmpty) return null;
    final line = RegExp(r'^([0-9a-fA-F]{64}) [ *](.+)$');
    for (final raw in const LineSplitter().convert(sums)) {
      final m = line.firstMatch(raw.trimRight());
      if (m != null && m.group(2) == fileName) return m.group(1)!.toLowerCase();
    }
    return null;
  }

  /// Reason for discarding a response, otherwise null.
  @visibleForTesting
  static String? rejectReason(
    http.BaseResponse response,
    Uri target, {
    Uri? requested,
  }) {
    final status = response.statusCode;
    if (status >= 300 && status < 400) return 'redirect ($status)';
    if (status != 200) return 'status $status';
    // Platforms that follow redirects themselves (browsers) report the final
    // address: it must be the configured one.
    bool isReleaseHost(Uri uri) =>
        _isGitHub(target) &&
        uri.scheme == 'https' &&
        releaseAssetHosts.contains(uri.host.toLowerCase());
    var fromReleaseHost = requested != null && isReleaseHost(requested);
    if (response is http.BaseResponseWithUrl) {
      final finalUrl = response.url;
      final host = finalUrl.host.toLowerCase();
      fromReleaseHost = isReleaseHost(finalUrl);
      if (finalUrl.scheme != 'https' ||
          (host != target.host.toLowerCase() && !fromReleaseHost)) {
        return 'foreign host';
      }
    }
    final length = response.contentLength;
    if (length != null && length > stationsConfigMaxBytes) return 'too large';
    final type = (response.headers['content-type'] ?? '').toLowerCase();
    // YAML (or JSON as a subset); some servers deliver text/plain.
    // The release asset host serves every asset as octet-stream; the strict
    // schema check below still applies.
    final allowed = <String>[
      'yaml',
      'json',
      'text/plain',
      if (fromReleaseHost) 'application/octet-stream',
    ];
    if (!allowed.any(type.contains)) return 'not YAML/JSON ($type)';
    return null;
  }

  /// Hosts GitHub redirects release downloads to.
  @visibleForTesting
  static const Set<String> releaseAssetHosts = <String>{
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  static bool _isGitHub(Uri target) =>
      target.host.toLowerCase() == 'github.com';

  /// The one allowed redirect: from a `github.com` release download to the
  /// release asset host, https only, without credentials or a custom port.
  /// Returns the next address, otherwise null (the response is then judged
  /// by [rejectReason], which rejects every other redirect).
  @visibleForTesting
  static Uri? releaseRedirectTarget(http.BaseResponse response, Uri target) {
    const redirects = <int>{301, 302, 303, 307, 308};
    if (!_isGitHub(target) || !redirects.contains(response.statusCode)) {
      return null;
    }
    final location = response.headers['location'];
    if (location == null) return null;
    final next = Uri.tryParse(location.trim());
    if (next == null ||
        next.scheme != 'https' ||
        !releaseAssetHosts.contains(next.host.toLowerCase()) ||
        next.userInfo.isNotEmpty ||
        (next.hasPort && next.port != 443)) {
      return null;
    }
    return next;
  }

  /// Reads at most [limit] bytes; more aborts and returns null.
  @visibleForTesting
  static Future<List<int>?> readLimited(Stream<List<int>> stream, int limit) {
    final completer = Completer<List<int>?>();
    final out = BytesBuilder(copy: false);
    late final StreamSubscription<List<int>> sub;
    sub = stream.listen(
      (chunk) {
        out.add(chunk);
        if (out.length > limit) {
          unawaited(sub.cancel());
          if (!completer.isCompleted) completer.complete(null);
        }
      },
      onError: (Object e, StackTrace s) {
        if (!completer.isCompleted) completer.completeError(e, s);
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete(out.takeBytes());
      },
      cancelOnError: true,
    );
    return completer.future;
  }

  static Future<void> _discard(http.StreamedResponse response) async {
    try {
      await response.stream.listen(null).cancel();
    } on Object {
      // Nothing to do.
    }
  }
}
