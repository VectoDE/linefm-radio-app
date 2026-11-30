/// Failures of the desktop updater. Nothing is installed after any of them.
library;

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
