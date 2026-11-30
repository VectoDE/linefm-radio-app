/// Desktop updater core: lists the releases of this repository, picks the
/// newest one for the chosen channel and downloads the installer with a size
/// cap and a SHA-256 check against the release's SHA256SUMS.txt. The
/// checksum file is trusted only after its Ed25519 signature
/// (SHA256SUMS.txt.sig) has been verified against the pinned public key.
///
/// No personal data is sent: the requests carry only a generic user agent,
/// no version, no device or user identifier.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' as ed;
import 'package:http/http.dart' as http;
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/core/update/update_policy.dart';

/// Why an update step failed. Nothing is installed after any failure.
enum UpdateFailure {
  /// No connection, timeout or an HTTP error status.
  network,

  /// A host or address outside the allowed set (also in a redirect).
  wrongHost,

  /// A response larger than allowed or larger than announced.
  tooLarge,

  /// The API answer or the checksum file could not be read.
  badResponse,

  /// The release has no installer for this operating system.
  noAsset,

  /// SHA256SUMS.txt.sig is missing, malformed or does not verify against
  /// the pinned public key.
  signatureInvalid,

  /// SHA256SUMS.txt lists no hash for the installer.
  checksumMissing,

  /// The downloaded file does not match SHA256SUMS.txt.
  checksumMismatch,

  /// The installer could not be started.
  launchFailed,
}

class UpdateException implements Exception {
  const UpdateException(this.failure, [this.detail = '']);
  final UpdateFailure failure;
  final String detail;

  @override
  String toString() => 'UpdateException(${failure.name}: $detail)';
}

/// A file attached to a release.
class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.url,
    required this.size,
  });
  final String name;
  final Uri url;
  final int size;
}

/// A release as the GitHub API lists it.
class GithubRelease {
  const GithubRelease({
    required this.tag,
    required this.draft,
    required this.assets,
    this.htmlUrl,
  });

  final String tag;
  final bool draft;
  final List<ReleaseAsset> assets;
  final Uri? htmlUrl;

  SemVer? get version => SemVer.tryParse(tag);

  ReleaseAsset? asset(String name) {
    for (final a in assets) {
      if (a.name == name) return a;
    }
    return null;
  }
}

/// The release to install and its installer file.
class UpdateCandidate {
  const UpdateCandidate({
    required this.release,
    required this.version,
    required this.installer,
    required this.checksums,
    required this.signature,
  });
  final GithubRelease release;
  final SemVer version;
  final ReleaseAsset installer;
  final ReleaseAsset checksums;
  final ReleaseAsset signature;
}

/// Where the downloaded bytes go. The io implementation writes a file in
/// the temp folder; tests collect the bytes in memory.
abstract interface class DownloadSink {
  void add(List<int> chunk);

  /// Finishes the file and returns its path.
  Future<String> close();

  /// Removes everything written so far.
  Future<void> discard();
}

/// Talks to GitHub. The [http.Client] is injected so tests use fakes.
class UpdateService {
  /// [publicKey] is the raw 32-byte Ed25519 key that must have signed
  /// SHA256SUMS.txt; it defaults to the pinned release key and is only
  /// replaced in tests.
  UpdateService(
    this._client, {
    Uri? api,
    Duration? timeout,
    List<int>? publicKey,
  }) : _api = api ?? releasesApiUri,
       _timeout = timeout ?? const Duration(seconds: 30),
       _publicKey = publicKey ?? base64Decode(updateSigningPublicKeyBase64);

  final http.Client _client;
  final List<int> _publicKey;
  final Uri _api;
  final Duration _timeout;

  static const Map<String, String> _headers = <String, String>{
    'Accept': 'application/vnd.github+json',
    'User-Agent': 'linefm-radio-updater',
    'X-GitHub-Api-Version': '2022-11-28',
  };

  /// Lists the releases. Draft releases and foreign asset URLs are dropped.
  Future<List<GithubRelease>> fetchReleases() async {
    if (!isAllowedApiUri(_api)) {
      throw UpdateException(UpdateFailure.wrongHost, _api.host);
    }
    final bytes = <int>[];
    await _get(
      _api,
      maxBytes: maxApiResponseBytes,
      allowRedirect: false,
      onChunk: bytes.addAll,
    );
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException catch (e) {
      throw UpdateException(UpdateFailure.badResponse, e.message);
    }
    if (json is! List) {
      throw const UpdateException(UpdateFailure.badResponse, 'no list');
    }
    return <GithubRelease>[
      for (final r in json)
        if (r is Map && r['tag_name'] is String)
          GithubRelease(
            tag: r['tag_name'] as String,
            draft: r['draft'] == true,
            htmlUrl: _releasePage(r['html_url']),
            assets: <ReleaseAsset>[
              if (r['assets'] is List)
                for (final a in r['assets'] as List)
                  if (_asset(a) case final ReleaseAsset asset) asset,
            ],
          ),
    ];
  }

  static Uri? _releasePage(Object? raw) {
    final uri = raw is String ? Uri.tryParse(raw) : null;
    if (uri == null || uri.scheme != 'https' || uri.host != 'github.com') {
      return null;
    }
    return uri.path.startsWith('/$updateRepoOwner/$updateRepoName/releases/')
        ? uri
        : null;
  }

  static ReleaseAsset? _asset(Object? a) {
    if (a is! Map) return null;
    final name = a['name'];
    final url = a['browser_download_url'];
    final size = a['size'];
    if (name is! String || url is! String || size is! int) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || !isAllowedDownloadUri(uri)) return null;
    return ReleaseAsset(name: name, url: uri, size: size);
  }

  /// Newest release for [channel] that is newer than [running] and has an
  /// installer for [target]; null when the app is up to date.
  Future<UpdateCandidate?> check({
    required SemVer running,
    required UpdateChannel channel,
    required DesktopTarget target,
  }) async {
    final releases = await fetchReleases();
    final stage = channel.resolve(running);
    final byTag = <String, GithubRelease>{for (final r in releases) r.tag: r};
    final picked = pickUpdate(
      <ReleaseInfo>[
        for (final r in releases) ReleaseInfo(tag: r.tag, draft: r.draft),
      ],
      channel: stage,
      running: running,
    );
    if (picked == null) return null;
    final release = byTag[picked.tag]!;
    final version = release.version!;
    final installer = release.asset(target.assetNameFor(version));
    final sums = release.asset(checksumFileName);
    if (installer == null || sums == null) {
      throw UpdateException(UpdateFailure.noAsset, release.tag);
    }
    final signature = release.asset(signatureFileName);
    if (signature == null) {
      throw UpdateException(UpdateFailure.signatureInvalid, release.tag);
    }
    if (installer.size <= 0 || installer.size > maxInstallerBytes) {
      throw UpdateException(UpdateFailure.tooLarge, installer.name);
    }
    return UpdateCandidate(
      release: release,
      version: version,
      installer: installer,
      checksums: sums,
      signature: signature,
    );
  }

  /// Downloads the installer into [sink] and checks it against
  /// SHA256SUMS.txt after verifying the signature of that file. Returns the file path; on any failure the sink is
  /// discarded and an [UpdateException] is thrown.
  Future<String> download(
    UpdateCandidate candidate,
    DownloadSink sink, {
    void Function(int received, int total)? onProgress,
  }) async {
    try {
      final sumBytes = <int>[];
      await _get(
        candidate.checksums.url,
        maxBytes: maxChecksumFileBytes,
        allowRedirect: true,
        onChunk: sumBytes.addAll,
      );
      await _verifySignature(candidate.signature, sumBytes);
      final String sumText;
      try {
        sumText = utf8.decode(sumBytes);
      } on FormatException catch (e) {
        throw UpdateException(UpdateFailure.badResponse, e.message);
      }
      final expected = parseChecksums(sumText)[candidate.installer.name];
      if (expected == null) {
        throw UpdateException(
          UpdateFailure.checksumMissing,
          candidate.installer.name,
        );
      }

      final digestSink = _DigestSink();
      final hasher = sha256.startChunkedConversion(digestSink);
      var received = 0;
      final total = candidate.installer.size;
      await _get(
        candidate.installer.url,
        maxBytes: total,
        allowRedirect: true,
        onChunk: (chunk) {
          received += chunk.length;
          hasher.add(chunk);
          sink.add(chunk);
          onProgress?.call(received, total);
        },
      );
      hasher.close();
      if (received != total) {
        throw UpdateException(
          UpdateFailure.badResponse,
          'size $received != $total',
        );
      }
      if (digestSink.value.toString() != expected) {
        throw UpdateException(
          UpdateFailure.checksumMismatch,
          candidate.installer.name,
        );
      }
      return await sink.close();
    } on Object {
      await sink.discard();
      rethrow;
    }
  }

  /// Downloads the detached signature and verifies it over the exact bytes
  /// of SHA256SUMS.txt. Transport problems keep their own failure; a
  /// short, oversized or wrong signature throws
  /// [UpdateFailure.signatureInvalid]. Nothing in the checksum file is read before this passed.
  Future<void> _verifySignature(ReleaseAsset asset, List<int> message) async {
    final sig = <int>[];
    await _get(
      asset.url,
      maxBytes: signatureBytes,
      allowRedirect: true,
      onChunk: sig.addAll,
    );
    if (sig.length != signatureBytes) {
      throw UpdateException(
        UpdateFailure.signatureInvalid,
        'length ${sig.length}',
      );
    }
    final bool valid;
    try {
      valid = await ed.Ed25519().verify(
        message,
        signature: ed.Signature(
          sig,
          publicKey: ed.SimplePublicKey(
            _publicKey,
            type: ed.KeyPairType.ed25519,
          ),
        ),
      );
    } on Object catch (e) {
      throw UpdateException(UpdateFailure.signatureInvalid, '$e');
    }
    if (!valid) {
      throw const UpdateException(UpdateFailure.signatureInvalid, 'mismatch');
    }
  }

  /// GET with a byte cap. At most one redirect, and only from a release
  /// download on github.com to a GitHub download host.
  Future<void> _get(
    Uri uri, {
    required int maxBytes,
    required bool allowRedirect,
    required void Function(List<int> chunk) onChunk,
  }) async {
    if (!(isAllowedApiUri(uri) || isAllowedDownloadUri(uri))) {
      throw UpdateException(UpdateFailure.wrongHost, uri.host);
    }
    var target = uri;
    var redirected = false;
    while (true) {
      final request = http.Request('GET', target)
        ..followRedirects = false
        ..headers.addAll(_headers);
      final http.StreamedResponse response;
      try {
        response = await _client.send(request).timeout(_timeout);
      } on TimeoutException {
        throw const UpdateException(UpdateFailure.network, 'timeout');
      } on http.ClientException catch (e) {
        throw UpdateException(UpdateFailure.network, e.message);
      }
      final status = response.statusCode;
      if (status >= 300 && status < 400) {
        unawaited(response.stream.drain<void>().catchError((_) {}));
        final location = response.headers['location'];
        final next = location == null ? null : target.resolve(location);
        if (!allowRedirect ||
            redirected ||
            next == null ||
            !isAllowedDownloadUri(target) ||
            !isAllowedRedirectUri(next)) {
          throw UpdateException(UpdateFailure.wrongHost, next?.host ?? '');
        }
        redirected = true;
        target = next;
        continue;
      }
      if (status != 200) {
        unawaited(response.stream.drain<void>().catchError((_) {}));
        throw UpdateException(UpdateFailure.network, 'HTTP $status');
      }
      final announced = response.contentLength;
      if (announced != null && announced > maxBytes) {
        unawaited(response.stream.drain<void>().catchError((_) {}));
        throw UpdateException(UpdateFailure.tooLarge, '$announced');
      }
      var count = 0;
      try {
        await for (final chunk in response.stream.timeout(_timeout)) {
          count += chunk.length;
          if (count > maxBytes) {
            throw UpdateException(UpdateFailure.tooLarge, '>$maxBytes');
          }
          onChunk(chunk);
        }
      } on TimeoutException {
        throw const UpdateException(UpdateFailure.network, 'timeout');
      } on http.ClientException catch (e) {
        throw UpdateException(UpdateFailure.network, e.message);
      }
      return;
    }
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? _value;
  Digest get value => _value!;

  @override
  void add(Digest data) => _value = data;

  @override
  void close() {}
}
