#!/usr/bin/env bash
# Android frame timing in the emulator: scrolling and page changes.
#
#   bash tool/perf/android_frames.sh --label current --runs 5 \
#     --out tool/perf/out/android-frames-current.json
#
# Runs after tool/perf/android_start.sh, which leaves the APK installed.
# Per run: start the app, wait for the first-frame mark plus a few seconds
# for the station list, then
#   - scroll: six swipes up and down the list;
#   - page change: tap the four bottom navigation entries in turn.
# Flutter draws into its own surface, so `dumpsys gfxinfo` sees no frames.
# Frame times come from `dumpsys SurfaceFlinger --latency` for the app's
# surface layer instead: the ring buffer (about 128 frames) is cleared
# before each gesture and dumped after it. tool/perf/sf_latency.mjs turns
# the dumps of a phase into total frames, janky frames and the 50th/90th/
# 95th/99th percentile frame time. The emulator renders with SwiftShader
# (no GPU) and shows only a few frames per second: values compare builds,
# they are not phone values. presentedFrames counts the buffers shown,
# totalFrames the frame times that could be measured from them.
# Navigation entries are found by their accessibility label through
# `uiautomator dump`; without a hit the bottom row is tapped at four evenly
# spaced points. Needs adb, jq, node, a booted emulator and the installed app.

set -euo pipefail

label="current"
runs=5
out="tool/perf/out/android-frames.json"
package="de.linefm.app"
activity=".MainActivity"
here="$(cd "$(dirname "$0")" && pwd)"
while [ $# -gt 0 ]; do
  case "$1" in
    --label) label="$2"; shift 2 ;;
    --runs) runs="$2"; shift 2 ;;
    --out) out="$2"; shift 2 ;;
    --package) package="$2"; shift 2 ;;
    --activity) activity="$2"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
mkdir -p "$(dirname "$out")"
# Raw SurfaceFlinger output per run and phase, kept as evidence next to the JSON.
raw="$(dirname "$out")/android-frames-raw"
mkdir -p "$raw"

if ! command -v adb >/dev/null 2>&1; then
  sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
  if [ -z "$sdk" ] || [ ! -x "$sdk/platform-tools/adb" ]; then
    echo "adb not found: put it on PATH or set ANDROID_HOME" >&2
    exit 2
  fi
  export PATH="$sdk/platform-tools:$PATH"
fi
adb wait-for-device

size="$(adb shell wm size | tr -d '\r' | awk -F': ' '/size/ { v = $2 } END { print v }')"
width="${size%x*}"
height="${size#*x}"
cx=$((width / 2))

first_frame_seen() {
  adb logcat -d -s flutter:I 2>/dev/null | grep -q 'LINEFM_PERF first-frame '
}

# Centre points "x y" of the bottom navigation entries, one per line.
nav_points() {
  local xml
  xml="$(adb exec-out uiautomator dump /dev/tty 2>/dev/null | tr -d '\r' || true)"
  local hits
  hits="$(printf '%s' "$xml" | grep -oE 'content-desc="(Stations|Player|History|Favorites|Sender|Verlauf|Favoriten)[^"]*"[^>]*bounds="\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]"' |
    sed -E 's/.*bounds="\[([0-9]+),([0-9]+)\]\[([0-9]+),([0-9]+)\]"/\1 \2 \3 \4/' |
    awk -v h="$height" '{ y = int(($2 + $4) / 2); if (y > h * 0.75) print int(($1 + $3) / 2), y }' | head -n 4)"
  if [ "$(printf '%s\n' "$hits" | grep -c .)" -ge 2 ]; then
    printf '%s\n' "$hits"
    return
  fi
  local y=$((height - height * 6 / 100))
  for i in 0 1 2 3; do echo "$(((2 * i + 1) * width / 8)) $y"; done
}

# Taps "Got it" on the one-time storage notice. The dialog is modal: while
# it is open, swipes and taps reach nothing and the app draws no frames.
dismiss_notice() {
  local xml b
  xml="$(adb exec-out uiautomator dump /dev/tty 2>/dev/null | tr -d '\r' || true)"
  b="$(printf '%s' "$xml" | grep -oE '(content-desc|text)="(Got it|Verstanden)"[^>]*bounds="\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]"' |
    sed -E 's/.*bounds="\[([0-9]+),([0-9]+)\]\[([0-9]+),([0-9]+)\]"/\1 \2 \3 \4/' | head -n 1 || true)"
  [ -n "$b" ] || return 0
  local x1 y1 x2 y2
  read -r x1 y1 x2 y2 <<<"$b"
  adb shell input tap $(((x1 + x2) / 2)) $(((y1 + y2) / 2)) </dev/null
  sleep 2
}

# Name of the layer Flutter draws into: the SurfaceView of the activity,
# not its background layer (the BLAST child where present). The name comes from the device and goes back
# into the device shell, so only names of the expected form
# "SurfaceView[<package>/<activity>]..." made of a strict character set
# are accepted; anything else ends the measurement.
surface_layer() {
  local pkg_re act_re
  pkg_re="$(printf '%s' "$package" | sed 's/[.]/[.]/g')"
  act_re="$(printf '%s' "$package$activity" | sed 's/[.]/[.]/g')"
  adb shell dumpsys SurfaceFlinger --list | tr -d '\r' |
    grep -v 'Background' |
    grep -E "^SurfaceView\[${pkg_re}/${act_re}\]" |
    grep -E '^[][A-Za-z0-9_.$/()#@:, -]+$' |
    # With BLAST (Android 12+) the buffers go to the "(BLAST)" child layer;
    # the parent container shows no frames. Sort it first.
    awk '{ print (index($0, "(BLAST)") ? 0 : 1) "	" $0 }' | sort -s -k1,1 | cut -f2- |
    head -n 1 || true
}

# Quotes "$1" for the device shell: single quotes, embedded ' as '\''.
shell_quote() {
  local sq="'" esc="'\\''"
  printf "'%s'" "${1//$sq/$esc}"
}

# Clears the frame ring of the layer, runs the gesture "$@", dumps the ring.
# Callers inside a read loop pass </dev/null: adb shell reads stdin.
gesture() {
  local q
  q="$(shell_quote "$layer")"
  adb shell dumpsys SurfaceFlinger --latency-clear "$q" >/dev/null
  "$@"
  adb shell dumpsys SurfaceFlinger --latency "$q" | tr -d '\r'
}

# A fast swipe (fling) followed by the settle time of the scroll animation.
swipe() {
  adb shell input swipe "$cx" "$1" "$cx" "$2" 300
  sleep 2
}

tap() {
  adb shell input tap "$1" "$2"
  sleep 3
}

results='[]'
for i in $(seq 1 "$runs"); do
  adb shell am force-stop "$package"
  sleep 2
  adb logcat -c
  adb shell am start -W -n "$package/$package$activity" >/dev/null
  for _ in $(seq 1 200); do first_frame_seen && break; sleep 0.2; done
  sleep 5
  dismiss_notice

  adb shell dumpsys SurfaceFlinger --list | tr -d '\r' >"$raw/$label-run$i-layers.txt"
  layer="$(surface_layer)"
  # Evidence of what the measurement acts on: screen and view tree.
  adb exec-out screencap -p >"$raw/$label-run$i-start.png" || true
  adb exec-out uiautomator dump /dev/tty 2>/dev/null | tr -d '\r' >"$raw/$label-run$i-start.xml" || true
  if [ -z "$layer" ]; then
    echo "no valid SurfaceFlinger layer SurfaceView[$package/$package$activity] found" >&2
    exit 1
  fi

  scroll_dump=""
  for _ in 1 2 3; do
    scroll_dump+="$(gesture swipe $((height * 70 / 100)) $((height * 30 / 100)))"$'\n'
    scroll_dump+="$(gesture swipe $((height * 30 / 100)) $((height * 70 / 100)))"$'\n'
  done
  printf '%s' "$scroll_dump" >"$raw/$label-run$i-scroll.txt"
  adb exec-out screencap -p >"$raw/$label-run$i-after-scroll.png" || true
  scroll="$(printf '%s' "$scroll_dump" | node "$here/sf_latency.mjs")"

  points="$(nav_points)"
  printf '%s
' "$points" >"$raw/$label-run$i-nav-points.txt"
  pages_dump=""
  while read -r x y; do
    [ -n "$x" ] || continue
    pages_dump+="$(gesture tap "$x" "$y" </dev/null)"$'\n'
  done <<<"$points"
  printf '%s' "$pages_dump" >"$raw/$label-run$i-pages.txt"
  adb exec-out screencap -p >"$raw/$label-run$i-after-pages.png" || true
  pages="$(printf '%s' "$pages_dump" | node "$here/sf_latency.mjs")"

  echo "Run $i: scroll $scroll | page change $pages"
  results="$(jq -c --argjson run "$i" --arg layer "$layer" --argjson scroll "$scroll" --argjson pages "$pages" \
    '. + [{run: $run, layer: $layer, scroll: $scroll, pageChange: $pages}]' <<<"$results")"
done

jq -n --arg label "$label" --arg commit "${GITHUB_SHA:-unknown}" --arg ref "${BUILD_REF:-}" \
  --arg run "${GITHUB_SERVER_URL:-}/${GITHUB_REPOSITORY:-}/actions/runs/${GITHUB_RUN_ID:-}" \
  --arg size "$size" --argjson runs "$runs" --argjson results "$results" \
  '{tool: "tool/perf/android_frames.sh", label: $label,
    environment: {commit: $commit, builtFrom: $ref, runUrl: $run, screen: $size, emulator: true},
    runs: $runs, results: $results}' >"$out"
echo "android-frames: $out"
