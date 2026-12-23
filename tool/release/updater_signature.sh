#!/usr/bin/env bash
# Ed25519 signature of SHA256SUMS.txt for the desktop updater.
#
#   tool/release/updater_signature.sh sign <file> <signature-out>
#       Signs <file> with the private key from the environment variable
#       UPDATER_ED25519_PRIVATE_KEY and writes the raw 64-byte signature.
#   tool/release/updater_signature.sh verify <file> <signature> [public-key]
#       Verifies the raw signature with OpenSSL. The public key (raw 32 bytes,
#       base64) defaults to the key pinned in lib/core/update/update_policy.dart,
#       so the workflow checks against exactly the key the app trusts.
#   tool/release/updater_signature.sh pubkey
#       Prints the public key (base64) that belongs to the private key in
#       UPDATER_ED25519_PRIVATE_KEY.
#
# Accepted private key formats (detected automatically):
#   - base64 of the raw 32-byte seed (recommended, the format in the docs)
#   - base64 of 64 bytes seed || public key (libsodium/NaCl secret key)
#   - base64 of the 48-byte PKCS#8 DER encoding
#   - PEM-encoded PKCS#8 private key (openssl genpkey -algorithm ed25519)
# The key only ever lands in a mode 600 file in a private temporary folder
# that is removed on exit; it is never printed. Needs OpenSSL 3, perl and od.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
policy="$here/../../lib/core/update/update_policy.dart"
# DER prefixes for Ed25519 (RFC 8410): PKCS#8 private key and SPKI public key.
pkcs8_prefix='302e020100300506032b657004220420'
spki_prefix='302a300506032b6570032100'

die() {
  echo "updater_signature: $*" >&2
  exit 1
}

umask 077
work="$(mktemp -d)"
chmod 700 "$work"
trap 'rm -rf "$work"' EXIT

hex_to_stdout() { # <public hex constant or public key hex>
  perl -e 'print pack("H*", $ARGV[0])' "$1"
}

hex_to_der() { # <hex> <out>; only for public data
  hex_to_stdout "$1" > "$2"
}

bin_to_hex() { # <file>
  od -An -v -tx1 "$1" | tr -d '[:space:]'
}

# Writes the private key as PEM to $work/key.pem.
private_key_pem() {
  local raw="${UPDATER_ED25519_PRIVATE_KEY:-}"
  [ -n "$raw" ] || die "UPDATER_ED25519_PRIVATE_KEY is empty"
  umask 077
  if printf '%s' "$raw" | grep -q -- '-----BEGIN PRIVATE KEY-----'; then
    printf '%s\n' "$raw" > "$work/key.pem"
  else
    printf '%s' "$raw" | tr -d ' \r\n\t' | base64 -d > "$work/key.bin" 2> /dev/null \
      || die "private key is neither PEM nor valid base64"
    # Only the constant PKCS#8 prefix goes through argv; the secret bytes
    # are copied file to file and never appear in a process argument.
    local size
    size="$(wc -c < "$work/key.bin" | tr -d ' ')"
    case "$size" in
      32 | 64) { hex_to_stdout "$pkcs8_prefix"; head -c 32 "$work/key.bin"; } > "$work/key.der" ;;
      48) cp "$work/key.bin" "$work/key.der" ;;
      *) die "private key has $size bytes, expected 32 (seed), 64 or 48 (PKCS#8 DER)" ;;
    esac
    openssl pkey -inform DER -in "$work/key.der" -out "$work/key.pem" 2> /dev/null \
      || die "private key is not a valid Ed25519 key"
  fi
  openssl pkey -in "$work/key.pem" -noout -text 2> /dev/null | grep -q '^ED25519 Private-Key' \
    || die "private key is not an Ed25519 key"
}

# Raw public key (base64) of $work/key.pem.
public_key_of_private() {
  openssl pkey -in "$work/key.pem" -pubout -outform DER | tail -c 32 | base64 -w0
}

pinned_public_keys() {
  sed -n "/updateSigningPublicKeysBase64/,/];/s/^ *'\([A-Za-z0-9+/=]\{44\}\)',$/\1/p" "$policy"
}

verify_with() { # <file> <signature> <base64 public key>
  printf '%s' "$3" | base64 -d > "$work/pub.bin" 2> /dev/null || die "public key is not base64"
  [ "$(wc -c < "$work/pub.bin" | tr -d ' ')" = 32 ] || die "public key is not 32 bytes"
  hex_to_der "$spki_prefix$(bin_to_hex "$work/pub.bin")" "$work/pub.der"
  openssl pkey -pubin -inform DER -in "$work/pub.der" -out "$work/pub.pem"
  openssl pkeyutl -verify -pubin -inkey "$work/pub.pem" -rawin -in "$1" -sigfile "$2" > /dev/null 2>&1
}

cmd="${1:-}"
case "$cmd" in
  sign)
    [ $# -eq 3 ] || die "usage: sign <file> <signature-out>"
    private_key_pem
    openssl pkeyutl -sign -rawin -inkey "$work/key.pem" -in "$2" -out "$3"
    [ "$(wc -c < "$3" | tr -d ' ')" = 64 ] || die "signature is not 64 bytes"
    ;;
  pubkey)
    private_key_pem
    public_key_of_private
    echo
    ;;
  verify)
    [ $# -ge 3 ] || die "usage: verify <file> <signature> [public-key]"
    [ "$(wc -c < "$3" | tr -d ' ')" = 64 ] || die "signature is not 64 bytes"
    if [ $# -ge 4 ]; then keys="$4"; else keys="$(pinned_public_keys)"; fi
    [ -n "$keys" ] || die "no public key given and none found in $policy"
    for key in $keys; do
      if verify_with "$2" "$3" "$key"; then
        echo "Ed25519 signature OK ($key)"
        exit 0
      fi
    done
    die "signature does not verify against: ${keys//$'\n'/ }"
    ;;
  *)
    die "usage: updater_signature.sh sign|verify|pubkey ..."
    ;;
esac
