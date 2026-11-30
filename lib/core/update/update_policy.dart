/// Fixed rules of the desktop updater: where releases come from, which hosts
/// may serve a download, how large a file may be and which release file
/// belongs to which operating system.
///
/// Pure Dart without Flutter so it can be tested without an engine.
library;

import 'package:linefm_radio/core/update/app_version.dart';

/// The only repository the updater accepts releases from.
const String updateRepoOwner = 'VectoDE';
const String updateRepoName = 'linefm-radio-app';

/// GitHub Releases API listing of the repository (newest first).
final Uri releasesApiUri = Uri.https(
  'api.github.com',
  '/repos/$updateRepoOwner/$updateRepoName/releases',
  <String, String>{'per_page': '30'},
);

/// Upper bound for the API answer (30 releases with their asset lists).
const int maxApiResponseBytes = 2 * 1024 * 1024;

/// Upper bound for SHA256SUMS.txt.
const int maxChecksumFileBytes = 256 * 1024;

/// Upper bound for an installer. The real limit is the size the API
/// announces for the asset; this cap stops a release listing that announces
/// an absurd size.
const int maxInstallerBytes = 512 * 1024 * 1024;

/// Name of the checksum file attached to every release.
const String checksumFileName = 'SHA256SUMS.txt';

/// Detached Ed25519 signature of [checksumFileName]: the raw 64-byte
/// signature, attached to every release next to the checksum file.
const String signatureFileName = 'SHA256SUMS.txt.sig';

/// Exact size of an Ed25519 signature.
const int signatureBytes = 64;

/// Public halves of the release signing keys (raw 32-byte Ed25519 keys,
/// base64). A signature from any of them is accepted. Normally there is
/// exactly one; during a key rotation the old and the new key are listed
/// together for one release cycle. The private half exists only as a secret
/// of the protected release environment. Rotation: see
/// docs/en/desktop-updater.md.
const List<String> updateSigningPublicKeysBase64 = <String>[
  'cQV3FXDIk5h7TfcTxC7tIU/x8Z0LtHluLde6ye3GZmo=',
];

/// Hosts GitHub redirects release downloads to. Exactly one redirect from
/// github.com to one of these hosts is allowed, nothing else.
const Set<String> downloadRedirectHosts = <String>{
  'objects.githubusercontent.com',
  'release-assets.githubusercontent.com',
};

bool _plainHttps(Uri uri) =>
    uri.scheme == 'https' &&
    uri.userInfo.isEmpty &&
    (!uri.hasPort || uri.port == 443) &&
    uri.fragment.isEmpty;

/// The API address the updater talks to.
bool isAllowedApiUri(Uri uri) =>
    _plainHttps(uri) &&
    uri.host == 'api.github.com' &&
    uri.path == '/repos/$updateRepoOwner/$updateRepoName/releases';

/// A release file address as the API lists it.
bool isAllowedDownloadUri(Uri uri) =>
    _plainHttps(uri) &&
    uri.host == 'github.com' &&
    uri.path.startsWith(
      '/$updateRepoOwner/$updateRepoName/releases/download/',
    ) &&
    !uri.pathSegments.contains('..');

/// The target of the single redirect a release download may take.
bool isAllowedRedirectUri(Uri uri) =>
    _plainHttps(uri) && downloadRedirectHosts.contains(uri.host);

/// Operating systems with a self-updating installer in the release.
enum DesktopTarget {
  windows('-windows-x64-setup.exe'),
  macos('-macos-setup.dmg'),
  linux('-linux-x64-setup.AppImage');

  const DesktopTarget(this.assetSuffix);

  /// Release files are named `linefm-radio-<version><suffix>`.
  final String assetSuffix;

  String assetNameFor(SemVer version) => 'linefm-radio-$version$assetSuffix';
}

/// Update channel chosen in the settings or in config/updater.yaml.
/// [auto] follows the stage of the running version; a stable 0.x version
/// follows rc so it also receives 1.0.0-rc.N.
enum UpdateChannel {
  auto,
  stable,
  rc,
  beta,
  alpha;

  static UpdateChannel parse(String? value) => values.firstWhere(
    (c) => c.name == value?.trim().toLowerCase(),
    orElse: () => auto,
  );

  /// Lowest release stage this channel accepts.
  ReleaseStage resolve(SemVer running) => switch (this) {
    auto => defaultChannelFor(running),
    stable => ReleaseStage.stable,
    rc => ReleaseStage.rc,
    beta => ReleaseStage.beta,
    alpha => ReleaseStage.alpha,
  };
}

/// Reads `sha256sum` output: `<64 hex>  <name>` or `<64 hex> *<name>`.
/// Lines that do not match are ignored; a name listed twice with different
/// hashes is dropped (ambiguous).
Map<String, String> parseChecksums(String text) {
  final line = RegExp(r'^([0-9a-fA-F]{64}) [ *](.+)$');
  final out = <String, String>{};
  final ambiguous = <String>{};
  for (final raw in text.split('\n')) {
    final m = line.firstMatch(raw.trimRight());
    if (m == null) continue;
    final name = m.group(2)!;
    final hash = m.group(1)!.toLowerCase();
    final known = out[name];
    if (known != null && known != hash) ambiguous.add(name);
    out[name] = hash;
  }
  ambiguous.forEach(out.remove);
  return out;
}
