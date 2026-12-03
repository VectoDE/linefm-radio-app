#!/usr/bin/env bash
# Generates all app icons and brand assets from assets/branding/source/main_600.png.
# Source: https://cdn.linefm.de/images/icons/main.png (approved by the owner, 600x600, opaque).
# Visually unchanged: upscaling only (Lanczos), layer separation for Android and
# platform-specific crops. Requires ImageMagick 7 (`magick`).
# Run from the repo root: bash tool/generate_icons.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

SRC="assets/branding/source/main_600.png"
W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT

# Brand colours of the source: area left/right of the diagonal.
C_LEFT="rgb(71,71,118)"   # #474776
C_RIGHT="rgb(75,75,125)"  # #4B4B7D
# Diagonal in source coordinates (600 px): x(y) = X0 + SLOPE * y
X0=264.69
X600=338.31

# 1. Area (background layer) as an exact rebuild of the source at 600 px.
magick -size 600x600 "xc:$C_RIGHT" -fill "$C_LEFT" \
  -draw "polygon 0,0 $X0,0 $X600,600 0,600" "$W/bg600.png"

# 2. Wordmark as alpha mask: source = area + white * alpha.
magick "$SRC" -alpha off -channel R -separate "$W/oR.png"
magick "$W/bg600.png" -channel R -separate "$W/bR.png"
magick "$W/oR.png" "$W/bR.png" -fx "clamp((u-v)/(1-v))" -level 4%,100% \
  -depth 16 "$W/alpha600.png"

# Helper functions -----------------------------------------------------------

# fg N SCALE OUT : white wordmark on a transparent NxN canvas, source centre = canvas centre,
# scale SCALE = pixels per source pixel.
fg() {
  local n="$1" scale="$2" out="$3" side
  side="$(awk -v s="$scale" 'BEGIN{printf "%d", 600*s+0.5}')"
  magick "$W/alpha600.png" -filter Lanczos -resize "${side}x${side}!" \
    -background black -gravity center -extent "${n}x${n}" "$W/fgmask.png"
  magick -size "${n}x${n}" xc:white "$W/fgmask.png" -alpha off \
    -compose CopyOpacity -composite -strip "$out"
}

# rs SIZE OUT : square from the 1024 full area, Lanczos.
rs() { magick assets/branding/icon_1024.png -filter Lanczos -resize "${1}x${1}" -strip -define png:color-type=2 "$2"; }

# sm SIZE OUT : smallest sizes (<= 32 px), full logo. Best source (600 px instead of the
# upscaled 1024 area), Lanczos, subtle unsharp against the blur of the
# strong downscale (radius 0.5, amount 0.8, no threshold; no halo). Visually
# unchanged, only sharper.
sm() { magick "$SRC" -filter Lanczos -resize "${1}x${1}" -unsharp 0x0.5+0.8+0   -alpha off -strip -define png:color-type=2 "$2"; }

# 3. Full area 1024 (pure upscale of the source).
mkdir -p assets/branding
magick "$SRC" -filter Lanczos -resize 1024x1024 -alpha off -strip -define png:color-type=2 assets/branding/icon_1024.png

# Layers 1024 for reuse (wordmark 1:1, area).
fg 1024 "$(awk 'BEGIN{printf "%.6f", 1024/600}')" assets/branding/icon_foreground_1024.png
magick -size 1024x1024 "xc:$C_RIGHT" -fill "$C_LEFT" \
  -draw "polygon 0,0 $(awk -v a="$X0" 'BEGIN{printf "%.3f", a*1024/600}'),0 $(awk -v a="$X600" 'BEGIN{printf "%.3f", a*1024/600}'),1024 0,1024" \
  -strip assets/branding/icon_background_1024.png

# Play-Store-Icon (512, opak).
rs 512 assets/branding/play_store_512.png
# The same icon goes into the Play listing folders (32 bit with alpha, as Play requires).
for loc in de-DE en-US; do
  magick assets/branding/play_store_512.png -strip "PNG32:fastlane/metadata/android/$loc/images/icon.png"
done

# 4. Android -----------------------------------------------------------------
RES=android/app/src/main/res
declare -A LEG=([mdpi]=48 [hdpi]=72 [xhdpi]=96 [xxhdpi]=144 [xxxhdpi]=192)
declare -A DENS=([mdpi]=1 [hdpi]=1.5 [xhdpi]=2 [xxhdpi]=3 [xxxhdpi]=4)
for d in mdpi hdpi xhdpi xxhdpi xxxhdpi; do
  mkdir -p "$RES/mipmap-$d" "$RES/drawable-$d"
  s="${LEG[$d]}"
  rs "$s" "$RES/mipmap-$d/ic_launcher.png"
  # Runde Variante (Kreismaske, Aussenseite transparent)
  magick -size "${s}x${s}" xc:black -fill white \
    -draw "circle $(awk -v s="$s" 'BEGIN{printf "%.2f,%.2f %.2f,%.2f", s/2,s/2,s/2,0}')" "$W/rmask.png"
  magick "$RES/mipmap-$d/ic_launcher.png" "$W/rmask.png" -alpha off \
    -compose CopyOpacity -composite -strip "$RES/mipmap-$d/ic_launcher_round.png"
  # Adaptive foreground: 108dp canvas, wordmark 1:1 to the source (radius 30.8dp < 33dp safe zone)
  px="$(awk -v k="${DENS[$d]}" 'BEGIN{printf "%d", 108*k}')"
  fg "$px" "$(awk -v p="$px" 'BEGIN{printf "%.6f", p/600}')" "$RES/drawable-$d/ic_launcher_foreground.png"
  # Benachrichtigungs-Icon: weiss, transparent, 24dp
  np="$(awk -v k="${DENS[$d]}" 'BEGIN{printf "%d", 24*k}')"
  magick "$W/alpha600.png" -trim +repage -filter Lanczos \
    -resize "$(awk -v n="$np" 'BEGIN{printf "%dx", n-2*int(n/12)}')" \
    -background black -gravity center -extent "${np}x${np}" "$W/nmask.png"
  magick -size "${np}x${np}" xc:white "$W/nmask.png" -alpha off \
    -compose CopyOpacity -composite -strip "$RES/drawable-$d/ic_stat_linefm.png"
done

mkdir -p "$RES/mipmap-anydpi-v26" "$RES/drawable"
# Adaptive background layer as a vector: area from the source, 108dp viewport (factor 0.18).
X0_DP="$(awk -v a="$X0" 'BEGIN{printf "%.2f", a*0.18}')"
X1_DP="$(awk -v a="$X600" 'BEGIN{printf "%.2f", a*0.18}')"
cat > "$RES/drawable/ic_launcher_background.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <path
        android:fillColor="#4B4B7D"
        android:pathData="M0,0h108v108h-108z" />
    <path
        android:fillColor="#474776"
        android:pathData="M0,0L$X0_DP,0L$X1_DP,108L0,108z" />
</vector>
EOF
for n in ic_launcher ic_launcher_round; do
cat > "$RES/mipmap-anydpi-v26/$n.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
EOF
done

# 5. iOS (no alpha) ----------------------------------------------------------
IOS=ios/Runner/Assets.xcassets/AppIcon.appiconset
for f in "$IOS"/Icon-App-*.png; do
  b="$(basename "$f" .png)"; spec="${b#Icon-App-}"
  size="${spec%%@*}"; scale="${spec##*@}"; scale="${scale%x}"
  px="$(awk -v s="${size%%x*}" -v k="$scale" 'BEGIN{printf "%d", s*k+0.5}')"
  magick assets/branding/icon_1024.png -filter Lanczos -resize "${px}x${px}" \
    -background "$C_RIGHT" -alpha remove -alpha off -strip -define png:color-type=2 "$f"
done

# 5b. iOS launch image: icon as a circle (like the Android splash), 112 pt, transparent on #0F1221
# (Hintergrund setzt LaunchScreen.storyboard).
LI=ios/Runner/Assets.xcassets/LaunchImage.imageset
for k in 1 2 3; do
  px=$((112*k))
  magick -size "${px}x${px}" xc:black -fill white     -draw "circle $(awk -v "s=$px" 'BEGIN{printf "%.2f,%.2f %.2f,%.2f", s/2,s/2,s/2,0}')" "$W/lmask.png"
  magick assets/branding/icon_1024.png -filter Lanczos -resize "${px}x${px}" "$W/lmask.png" -alpha off     -compose CopyOpacity -composite -strip "$W/li.png"
  if [ "$k" = 1 ]; then out="$LI/LaunchImage.png"; else out="$LI/LaunchImage@${k}x.png"; fi
  cp "$W/li.png" "$out"
done

# 6. macOS: Rundrechteck-Zuschnitt (824 px im 1024er Raster, Radius 185) -----
MAC=macos/Runner/Assets.xcassets/AppIcon.appiconset
magick -size 824x824 xc:black -fill white -draw "roundrectangle 0,0 823,823 185,185" "$W/mmask.png"
magick assets/branding/icon_1024.png -filter Lanczos -resize 824x824 "$W/mmask.png" -alpha off \
  -compose CopyOpacity -composite "$W/mac824.png"
magick "$W/mac824.png" -background none -gravity center -extent 1024x1024 "$W/mac1024.png"
for n in 64 128 256 512 1024; do
  magick "$W/mac1024.png" -filter Lanczos -resize "${n}x${n}" -strip "$MAC/app_icon_$n.png"
done
# 16 and 32 px: same sharpening as sm, same shape (824/1024 rounded rectangle, radius 185/824).
for n in 16 32; do
  inner=$(awk -v "n=$n" 'BEGIN{printf "%d", n*824/1024+0.5}')
  magick "$SRC" -filter Lanczos -resize "${inner}x${inner}" -unsharp 0x0.5+0.8+0 "$W/macs_img.png"
  magick "$W/mmask.png" -filter Lanczos -resize "${inner}x${inner}" "$W/macs_mask.png"
  magick "$W/macs_img.png" \( "$W/macs_mask.png" -colorspace gray \) -alpha off -compose CopyOpacity -composite -compose Over -background none -gravity center -extent "${n}x${n}" -strip -define png:color-type=6 "$MAC/app_icon_$n.png"
done

# 7. Windows: sizes 16 to 256; <= 32 px sharpened from the 600 source (sm), larger via rs.
ICO_LIST=()
for n in 16 20 24 32 40 48 64 128 256; do
  if [ "$n" -le 32 ]; then sm "$n" "$W/ico_$n.png"; else rs "$n" "$W/ico_$n.png"; fi
  ICO_LIST+=("$W/ico_$n.png")
done
magick "${ICO_LIST[@]}" windows/runner/resources/app_icon.ico

# 8. Linux (hicolor-Struktur, APPLICATION_ID de.linefm.app) ------------------
for n in 16 24 32 48 64 128 256 512; do
  d="linux/assets/icons/hicolor/${n}x${n}/apps"; mkdir -p "$d"
  if [ "$n" -le 32 ]; then sm "$n" "$d/de.linefm.app.png"; else rs "$n" "$d/de.linefm.app.png"; fi
done

# 9. Web ---------------------------------------------------------------------
mkdir -p web/icons
rs 48 web/favicon.png
sm 16 web/icons/favicon-16.png
sm 32 web/icons/favicon-32.png
rs 192 web/icons/Icon-192.png
rs 512 web/icons/Icon-512.png
rs 192 web/icons/Icon-maskable-192.png   # Wortmarkenradius 28,5 % < 40 % Safe-Zone
rs 512 web/icons/Icon-maskable-512.png
rs 180 web/icons/apple-touch-icon.png

# Share images (Open Graph, Twitter) per page and language: tool/media/generate.mjs
# renders them into web/social/.

# 10. Social preview 1280x640: source is docs/assets/social-preview.svg, rendered with headless Edge
# (command in the SVG header). Upload is only possible in the browser, by the owner.

# 11. Android TV banner 320x180 (xhdpi): app icon plus wordmark on the brand
# background (Google Play requires the banner for the leanback launcher).
magick -size 320x180 "xc:#0F1221"   \( assets/branding/icon_1024.png -resize 112x112 \) -geometry +28+34 -composite   -font assets/fonts/Syncopate-Bold.ttf -pointsize 30 -fill white -gravity west   -annotate +160-6 "LINEFM"   -font assets/fonts/Poppins-SemiBold.ttf -pointsize 15 -fill "#A8ACC0"   -annotate +161+26 "Radio" -depth 8 "PNG24:$RES/drawable-xhdpi/tv_banner.png"

echo "Icons erzeugt."
