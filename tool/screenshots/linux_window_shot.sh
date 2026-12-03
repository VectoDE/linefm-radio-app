#!/usr/bin/env bash
# Captures the app window of the Linux desktop build the way Flathub asks: the real
# window with the native title bar, rounded corners and shadow, no wallpaper, no
# editing. Used by integration_test/screenshots_test.dart in the Linux capture job of
# .github/workflows/screenshots.yml (Xvfb, openbox for the title bar, picom for the
# shadow).
#
#   bash tool/screenshots/linux_window_shot.sh OUT.png
#
# The window is set to 1000x700 (Flathub: 1000x700 or smaller, 2000x1400 for HiDPI).
# The shadow is only visible against a background, so the same area is captured on a
# black and on a white root window and the transparency is computed from the
# difference; the result is the window and its shadow on a transparent background.
# Needs: xdotool, xwininfo (x11-utils), xsetroot (x11-xserver-utils), ImageMagick.
set -euo pipefail

out="${1:?usage: linux_window_shot.sh OUT.png}"
margin=60
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

id="$(xdotool search --onlyvisible --name 'LINEFM' | head -n 1)"
test -n "$id" || { echo "::error::LINEFM window not found" >&2; exit 1; }

xdotool windowsize "$id" 1000 700
xdotool windowmove "$id" 100 100
sleep 1

# Frame (title bar and borders included) in root coordinates.
info="$(xwininfo -id "$id" -frame)"
x="$(sed -n 's/.*Absolute upper-left X: *//p' <<<"$info")"
y="$(sed -n 's/.*Absolute upper-left Y: *//p' <<<"$info")"
w="$(sed -n 's/.*Width: *//p' <<<"$info")"
h="$(sed -n 's/.*Height: *//p' <<<"$info")"
geometry="$((w + 2 * margin))x$((h + 2 * margin))+$((x - margin))+$((y - margin))"

magick_bin="$(command -v magick || command -v convert)"
capture() { # background colour, file
  xsetroot -solid "$1"
  sleep 0.6
  if command -v import >/dev/null; then
    import -window root -crop "$geometry" +repage "$2"
  else
    "$magick_bin" import -window root -crop "$geometry" +repage "$2"
  fi
}
capture black "$tmp/black.png"
capture white "$tmp/white.png"

# alpha = 1 - (white - black) / 255; colour = the black capture (shadow and window are
# dark or opaque where alpha is below 1, so the black capture is the colour).
"$magick_bin" "$tmp/white.png" "$tmp/black.png" -compose Difference -composite \
  -colorspace Gray -negate "$tmp/alpha.png"
"$magick_bin" "$tmp/black.png" -alpha set \( "$tmp/alpha.png" -alpha off \) \
  -compose CopyOpacity -composite -depth 8 "$out"
echo "Window screenshot: $out ($geometry)"
