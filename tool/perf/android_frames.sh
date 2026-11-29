#!/usr/bin/env bash
# Android frame timing in the emulator: scrolling and page changes.
#
#   bash tool/perf/android_frames.sh --label current --runs 5 \
#     --out tool/perf/out/android-frames-current.json
#
# Runs after tool/perf/android_start.sh, which leaves the APK installed.
# Per run: start the app, wait for the first-frame mark plus a few seconds
# for the station list, then
#   - scroll: reset `dumpsys gfxinfo`, six swipes up and down the list, dump;
#   - page change: reset, tap the four bottom navigation entries in turn, dump.
# Numbers per phase come from tool/perf/gfxinfo.mjs (total frames, janky
# frames, 50th/90th/95th/99th percentile frame time). The emulator renders
# with SwiftShader (no GPU): values compare builds, they are not phone values.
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

dump() {
  adb shell dumpsys gfxinfo "$package" | tr -d '\r' | node "$here/gfxinfo.mjs"
}

results='[]'
for i in $(seq 1 "$runs"); do
  adb shell am force-stop "$package"
  sleep 2
  adb logcat -c
  adb shell am start -W -n "$package/$package$activity" >/dev/null
  for _ in $(seq 1 200); do first_frame_seen && break; sleep 0.2; done
  sleep 5

  adb shell dumpsys gfxinfo "$package" reset >/dev/null
  for _ in 1 2 3; do
    adb shell input swipe "$cx" $((height * 70 / 100)) "$cx" $((height * 30 / 100)) 250
    sleep 0.6
    adb shell input swipe "$cx" $((height * 30 / 100)) "$cx" $((height * 70 / 100)) 250
    sleep 0.6
  done
  scroll="$(dump)"

  points="$(nav_points)"
  adb shell dumpsys gfxinfo "$package" reset >/dev/null
  while read -r x y; do
    [ -n "$x" ] || continue
    adb shell input tap "$x" "$y"
    sleep 1.2
  done <<<"$points"
  pages="$(dump)"

  echo "Run $i: scroll $scroll | page change $pages"
  results="$(jq -c --argjson run "$i" --argjson scroll "$scroll" --argjson pages "$pages" \
    '. + [{run: $run, scroll: $scroll, pageChange: $pages}]' <<<"$results")"
done

jq -n --arg label "$label" --arg commit "${GITHUB_SHA:-unknown}" --arg ref "${BUILD_REF:-}" \
  --arg run "${GITHUB_SERVER_URL:-}/${GITHUB_REPOSITORY:-}/actions/runs/${GITHUB_RUN_ID:-}" \
  --arg size "$size" --argjson runs "$runs" --argjson results "$results" \
  '{tool: "tool/perf/android_frames.sh", label: $label,
    environment: {commit: $commit, builtFrom: $ref, runUrl: $run, screen: $size, emulator: true},
    runs: $runs, results: $results}' >"$out"
echo "android-frames: $out"
