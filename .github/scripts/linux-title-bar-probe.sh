#!/usr/bin/env bash
# Checks the custom title bar of the Linux release build.
#
# X11 (Xvfb with the Openbox window manager, which decorates every window that
# asks for it): the window must not ask for a system decoration
# (_MOTIF_WM_HINTS decorations 0, _NET_FRAME_EXTENTS 0), a drag on the bar moves
# the window, a drag at the bottom-right corner resizes it and a double-click on
# the bar maximizes it. Mouse input comes from xdotool (XTest), so it travels
# the same way as a real mouse.
#
# Wayland (Weston, headless backend): the app runs as a native Wayland client
# (GDK_BACKEND=wayland) and the screenshot shows whether a second decoration
# (GTK client-side header bar) is drawn above the custom bar.
#
# Usage: linux-title-bar-probe.sh <bundle binary> <output folder>
set -uo pipefail

bin=$1
out=$2
mkdir -p "$out"
log="$out/linux-title-bar-probe.txt"
echo "Linux title bar probe, $(date -u +%FT%TZ)" > "$log"
failures=0

check() {
  local name=$1 ok=$2 detail=$3
  if [ "$ok" = 1 ]; then echo "PASS $name - $detail" | tee -a "$log"
  else echo "FAIL $name - $detail" | tee -a "$log"; failures=$((failures + 1)); fi
}

geometry() {
  # Prints "x y w h" of the window in root coordinates.
  local g
  g=$(xdotool getwindowgeometry --shell "$1")
  eval "$g"
  echo "$X $Y $WIDTH $HEIGHT"
}

# ------------------------------------------------------------------- X11
export DISPLAY=:98
Xvfb :98 -screen 0 1280x900x24 &
xvfb_pid=$!
sleep 2
openbox &
wm_pid=$!
sleep 2

GDK_BACKEND=x11 "$bin" &
app_pid=$!
win=""
for _ in $(seq 1 60); do
  win=$(xdotool search --onlyvisible --name 'LINEFM' 2>/dev/null | head -n 1)
  [ -n "$win" ] && break
  sleep 1
done
if [ -z "$win" ]; then
  check 'X11 window found' 0 'no visible window named LINEFM'
else
  sleep 8
  # The first match can be a short-lived window; take the main window by its title.
  win=$(xdotool search --onlyvisible --name '^LINEFM \| Radio$' 2>/dev/null | tail -n 1)
  echo "window id: $win" | tee -a "$log"
  # Leave room right and below the window for the drag and resize checks.
  xdotool windowsize "$win" 900 600
  xdotool windowmove "$win" 100 80
  sleep 1
  import -window root "$out/x11-01-start.png"

  hints=$(xprop -id "$win" _MOTIF_WM_HINTS 2>&1)
  extents=$(xprop -id "$win" _NET_FRAME_EXTENTS 2>&1)
  echo "_MOTIF_WM_HINTS: $hints" | tee -a "$log"
  echo "_NET_FRAME_EXTENTS: $extents" | tee -a "$log"
  # Third field of _MOTIF_WM_HINTS is the decorations flag.
  deco=$(echo "$hints" | awk -F'= ' 'NF > 1 { split($2, v, ", *"); print v[3] }')
  ok=0; [ "$deco" = 0 ] || [ "$deco" = 0x0 ] && ok=1
  check 'X11 no system decoration requested' "$ok" "decorations=$deco"
  ok=0; echo "$extents" | grep -Eq '= *0, *0, *0, *0' && ok=1
  check 'X11 window manager frame is empty' "$ok" "$extents"

  read -r x0 y0 _ _ < <(geometry "$win")
  # Drag the bar (20 px below the top edge, 300 px from the left).
  xdotool mousemove $((x0 + 300)) $((y0 + 20)) mousedown 1
  for i in $(seq 1 20); do
    xdotool mousemove $((x0 + 300 + i * 6)) $((y0 + 20 + i * 4)); sleep 0.03
  done
  xdotool mouseup 1
  sleep 1
  read -r x1 y1 w1 h1 < <(geometry "$win")
  ok=0; [ $((x1 - x0)) -ge 100 ] && [ $((y1 - y0)) -ge 60 ] && ok=1
  check 'X11 drag on the bar moves the window' "$ok" "($x0,$y0) -> ($x1,$y1)"
  import -window root "$out/x11-02-after-drag.png"

  # Drag the bottom-right corner (inside the 6 px resize handle).
  xdotool mousemove $((x1 + w1 - 3)) $((y1 + h1 - 3)) mousedown 1
  for i in $(seq 1 20); do
    xdotool mousemove $((x1 + w1 - 3 + i * 4)) $((y1 + h1 - 3 + i * 3)); sleep 0.03
  done
  xdotool mouseup 1
  sleep 1
  read -r x2 y2 w2 h2 < <(geometry "$win")
  ok=0; [ $((w2 - w1)) -ge 50 ] && [ $((h2 - h1)) -ge 40 ] && ok=1
  check 'X11 drag at the corner resizes the window' "$ok" "${w1}x${h1} -> ${w2}x${h2}"
  import -window root "$out/x11-03-after-resize.png"

  xdotool mousemove $((x2 + 300)) $((y2 + 20)) click --repeat 2 --delay 80 1
  sleep 2
  state=$(xprop -id "$win" _NET_WM_STATE 2>&1)
  ok=0; echo "$state" | grep -q '_NET_WM_STATE_MAXIMIZED_VERT' && ok=1
  check 'X11 double-click on the bar maximizes' "$ok" "$state"
  import -window root "$out/x11-04-maximized.png"
fi
kill "$app_pid" "$wm_pid" "$xvfb_pid" 2>/dev/null || true
wait 2>/dev/null || true

# --------------------------------------------------------------- Wayland
export XDG_RUNTIME_DIR="$out/xdg-runtime"
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
weston --backend=headless --renderer=pixman --width=1280 --height=900 \
  --socket=wayland-probe --debug --idle-time=0 > "$out/weston.log" 2>&1 &
weston_pid=$!
sleep 3
WAYLAND_DISPLAY=wayland-probe GDK_BACKEND=wayland "$bin" > "$out/wayland-app.log" 2>&1 &
app_pid=$!
sleep 15
alive=0; kill -0 "$app_pid" 2>/dev/null && alive=1
check 'Wayland app runs as a native client' "$alive" 'GDK_BACKEND=wayland under Weston'
(cd "$out" && WAYLAND_DISPLAY=wayland-probe weston-screenshooter) >> "$log" 2>&1
shot=''
for candidate in "$out"/wayland-screenshot-*.png; do
  [ -e "$candidate" ] || continue
  if [ -z "$shot" ] || [ "$candidate" -nt "$shot" ]; then shot=$candidate; fi
done
if [ -n "$shot" ]; then
  mv "$shot" "$out/wayland-01-start.png"
  check 'Wayland screenshot' 1 'wayland-01-start.png (check for a single bar)'
else
  check 'Wayland screenshot' 0 'weston-screenshooter wrote no file'
fi
kill "$app_pid" "$weston_pid" 2>/dev/null || true
wait 2>/dev/null || true
rm -rf "$XDG_RUNTIME_DIR"

echo "Failures: $failures" | tee -a "$log"
[ "$failures" -eq 0 ]
