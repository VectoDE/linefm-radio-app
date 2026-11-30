#!/usr/bin/env bash
# Builds LINEFM Radio locally on Linux or macOS.
#
# Usage:   tool/build.sh <target> [--open] [--port <number>]
# Targets: linux | macos | web | apk | aab   (windows is built by tool/build.ps1)
# Without --open it only builds. With --open the result is started afterwards.
# Exit code: 0 done, 1 prerequisite missing or build failed, 2 invalid input.
# No admin rights are needed and nothing is installed.
# Guide: docs/BUILD-AND-RUN.md
set -euo pipefail

usage() {
  cat <<'TEXT'

Build LINEFM Radio (Linux and macOS)

Usage:
  tool/build.sh <target> [--open] [--port <number>]

Targets:
  linux   App for Linux (folder with linefm_radio), Linux only
  macos   App for macOS (LINEFM Radio.app), on a Mac only
  web     Web version (folder build/web)
  apk     Android installation file
  aab     Android App Bundle (for the Play Store only)

Without --open it only builds. With --open the result is started afterwards.
Windows is built by tool/build.ps1.
Guide: docs/BUILD-AND-RUN.md

TEXT
}

fail() {
  printf '\nbuild: ERROR: %s\n' "$1" >&2
  exit "${2:-1}"
}

step() {
  printf '\n==> %s\n' "$1"
}

has() {
  command -v "$1" >/dev/null 2>&1
}

target=""
open_after=0
port=8090

while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --open)
      open_after=1
      ;;
    --port)
      [ "$#" -ge 2 ] || fail "--port needs a number." 2
      port="$2"
      shift
      ;;
    -*)
      usage
      fail "Unknown option: $1" 2
      ;;
    *)
      [ -z "$target" ] || fail "Only one target is allowed." 2
      target="$1"
      ;;
  esac
  shift
done

if [ -z "$target" ]; then
  usage
  fail "The target is missing. Example: tool/build.sh web" 2
fi
case "$port" in
  ''|*[!0-9]*) fail "--port must be a number." 2 ;;
esac

target="$(printf '%s' "$target" | tr '[:upper:]' '[:lower:]')"
os="$(uname -s)"

case "$target" in
  windows) fail "This script does not build the windows target. Use tool/build.ps1 on Windows." 2 ;;
  linux|macos|web|apk|aab) ;;
  *) usage; fail "Unknown target \"$target\". Allowed: linux, macos, web, apk, aab." 2 ;;
esac

if [ "$target" = "linux" ] && [ "$os" != "Linux" ]; then
  fail "Linux programs can only be built on a Linux machine. This is: $os." 1
fi
if [ "$target" = "macos" ] && [ "$os" != "Darwin" ]; then
  fail "macOS programs can only be built on a Mac. This is: $os." 1
fi

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[ -f "$repo/pubspec.yaml" ] || fail "pubspec.yaml not found under $repo. The script must be in the project's tool folder." 1
cd "$repo"

step "Checking prerequisites"
has flutter || fail "Flutter was not found. Install Flutter 3.50.0 (https://docs.flutter.dev/get-started/install), add flutter/bin to the PATH and open a new terminal." 1
has git || printf 'Note: Git was not found. Flutter needs Git.\n' >&2

case "$target" in
  linux)
    for tool_name in clang cmake ninja pkg-config; do
      has "$tool_name" || fail "\"$tool_name\" is missing. On Debian/Ubuntu: sudo apt-get install clang cmake ninja-build pkg-config libgtk-3-dev libx11-dev libxi-dev libmpv-dev libayatana-appindicator3-dev libkeybinder-3.0-dev libcurl4-openssl-dev" 1
    done
    if has pkg-config; then
      pkg-config --exists gtk+-3.0 || fail "GTK 3 (development package) is missing. On Debian/Ubuntu: sudo apt-get install libgtk-3-dev libx11-dev libxi-dev libmpv-dev libayatana-appindicator3-dev libkeybinder-3.0-dev libcurl4-openssl-dev" 1
    fi
    ;;
  macos)
    has xcodebuild || fail "Xcode was not found. Install Xcode from the App Store and start it once to accept the license." 1
    has pod || fail "CocoaPods is missing. Install it with: brew install cocoapods" 1
    ;;
  apk|aab)
    if [ -z "${JAVA_HOME:-}" ] && ! has java; then
      printf 'Note: Java (JDK 17) was not found. The Android build needs it. Check with: flutter doctor\n' >&2
    fi
    ;;
  web)
    if [ "$open_after" -eq 1 ] && ! has python3; then
      fail "python3 was not found. It starts the local web server (--open). Install Python 3 or build without --open." 1
    fi
    ;;
esac

define_args=()
commit="$(git -C "$repo" rev-parse --short HEAD 2>/dev/null || true)"
# config/app.yaml and config/features.yaml (YAML with comments) are
# validated and written as build values to config/app.json.
if [ -f "$repo/config/app.yaml" ] || [ -f "$repo/config/features.yaml" ]; then
  echo "config/app.yaml or features.yaml found, build values are being generated."
  (cd "$repo" && dart run tool/check_config.dart --defines config/app.json) ||
    fail "Configuration in config/ is invalid, see the messages above." 1
fi
if [ -f "$repo/config/app.json" ]; then
  echo "config/app.json found, it is used for the build."
  define_args=(--dart-define-from-file=config/app.json)
else
  echo "No config/app.json, the app builds with default values."
fi
# Local builds show "development version" with the short commit ID.
if [ -n "$commit" ]; then define_args+=(--dart-define=APP_COMMIT="$commit"); fi

port_free() {
  # Free if nothing can connect to the port.
  if has python3; then
    python3 - "$1" <<'PY'
import socket, sys
s = socket.socket()
s.settimeout(0.3)
try:
    s.connect(("127.0.0.1", int(sys.argv[1])))
except OSError:
    sys.exit(0)
sys.exit(1)
PY
  else
    return 0
  fi
}

web_port="$port"
if [ "$target" = "web" ]; then
  attempts=0
  while ! port_free "$web_port"; do
    web_port=$((web_port + 1))
    attempts=$((attempts + 1))
    [ "$attempts" -lt 50 ] || fail "No free port found from $port. Choose a different starting number with --port." 1
  done
fi

step "Fetching packages (flutter pub get)"
flutter pub get || fail "flutter pub get failed. The message is above. Help: docs/BUILD-AND-RUN.md, section \"Wenn etwas schiefgeht\"." 1

start_time=$SECONDS
result=""

case "$target" in
  linux)
    step "Building Linux"
    flutter build linux --release ${define_args[@]+"${define_args[@]}"} || fail "flutter build linux failed. The message is above." 1
    result="$repo/build/linux/x64/release/bundle/linefm_radio"
    ;;
  macos)
    step "Building macOS"
    dart tool/copyright_xcconfig.dart || fail "Writing the copyright years failed. The message is above." 1
    flutter build macos --release ${define_args[@]+"${define_args[@]}"} || fail "flutter build macos failed. The message is above." 1
    result="$repo/build/macos/Build/Products/Release/LINEFM Radio.app"
    ;;
  apk)
    step "Building Android APK"
    flutter build apk --release ${define_args[@]+"${define_args[@]}"} || fail "flutter build apk failed. The message is above." 1
    result="$repo/build/app/outputs/flutter-apk/app-release.apk"
    ;;
  aab)
    step "Building Android App Bundle"
    flutter build appbundle --release ${define_args[@]+"${define_args[@]}"} || fail "flutter build appbundle failed. The message is above." 1
    result="$repo/build/app/outputs/bundle/release/app-release.aab"
    ;;
  web)
    step "Building web"
    # Map unfilled legal-text placeholders to themselves, otherwise flutter build web warns
    # (loop instead of mapfile, because macOS only ships Bash 3.2).
    web_defines=()
    while IFS= read -r arg; do web_defines+=("$arg"); done < <(bash "$repo/tool/web_define_passthrough.sh")
    flutter build web --release --wasm --no-web-resources-cdn ${define_args[@]+"${define_args[@]}"} ${web_defines[@]+"${web_defines[@]}"} || fail "flutter build web failed. The message is above." 1
    # As in CI: start the tools outside the package, otherwise "dart run"
    # additionally builds the project's native asset hooks (on Linux that needs GTK).
    tmp="$(mktemp -d)"
    cp tool/fetch_font_fallback.dart tool/web_postbuild.dart tool/copyright_config.dart "$tmp/"
    step "Fetching fallback fonts (needs internet)"
    dart run "$tmp/fetch_font_fallback.dart" build/web || fail "Fetching fallback fonts failed. Is the internet reachable?" 1
    step "Post-processing the web files"
    dart run "$tmp/web_postbuild.dart" build/web --targets none --no-precompress --base-url "http://localhost:$web_port" || fail "Post-processing (web_postbuild) failed. The message is above." 1
    rm -rf "$tmp"
    result="$repo/build/web/index.html"
    ;;
esac

[ -e "$result" ] || fail "The build reported success, but the expected file is missing: $result" 1

printf '\nDONE after %s seconds.\n' "$((SECONDS - start_time))"
printf 'Result: %s\n' "$result"

open_folder() {
  if [ "$os" = "Darwin" ]; then
    open "$1"
  elif has xdg-open; then
    xdg-open "$1" >/dev/null 2>&1 || true
  else
    printf 'Folder: %s\n' "$1"
  fi
}

if [ "$open_after" -eq 0 ]; then
  case "$target" in
    linux) echo "Start: ./build/linux/x64/release/bundle/linefm_radio (the whole bundle folder belongs together)." ;;
    macos) echo "Start: open \"build/macos/Build/Products/Release/LINEFM Radio.app\"" ;;
    web)   echo "View: run again with --open or: python3 -m http.server $web_port --directory build/web" ;;
    apk)   echo "Copy the APK to the phone and open it there." ;;
    aab)   echo "The App Bundle is meant for the Play Store only, not for installing." ;;
  esac
  exit 0
fi

step "Opening the result"
case "$target" in
  linux)
    (cd "$(dirname "$result")" && ./linefm_radio >/dev/null 2>&1 &)
    echo "The app was started."
    ;;
  macos)
    open "$result"
    ;;
  apk|aab)
    open_folder "$(dirname "$result")"
    ;;
  web)
    address="http://localhost:$web_port"
    echo "Server running at $address . Press Ctrl+C to stop."
    open_folder "$address"
    exec python3 -m http.server "$web_port" --bind 127.0.0.1 --directory build/web
    ;;
esac
exit 0
