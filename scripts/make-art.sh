#!/usr/bin/env bash
# Turn the approved Z-Image masters in assets/ (see assets/ASSET-REGISTER.md) into app and store files.
# Re-run after replacing a master. Needs ImageMagick (with WebP).
set -euo pipefail
cd "$(dirname "$0")/.."
A=assets; ART=app/img/art; RES=mobile/android/app/src/main/res
HERO=$A/images/20261126-1444-guitar-image-01_raw.png
FEATURE=$A/images/20261126-1449-guitar-image-01_raw.png
ICON=$A/icons/20261126-1454-guitar-image-01_raw.png
BASIC=$A/icons/20261126-1453-guitar-icon-01_cutout.png
MEDIUM=$A/icons/20261126-1454-guitar-icon-01_cutout.png
EXPERT=$A/icons/20261126-1448-guitar-icon-01_cutout.png
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$ART"

# In-app art (WebP keeps the bundle small).
convert "$HERO" -resize 720x720 -quality 82 "$ART/hero.webp"
for pair in "basic:$BASIC" "medium:$MEDIUM" "expert:$EXPERT"; do
  name=${pair%%:*}; src=${pair#*:}
  # Trim the empty margin, pad to a square with 8 % air, then 192 px.
  convert "$src" -trim +repage -background none -gravity center \
    -extent "%[fx:max(w,h)*1.16]x%[fx:max(w,h)*1.16]" "$TMP/$name.png" 2>/dev/null || \
  convert "$src" -trim +repage "$TMP/$name.png"
  S=$(identify -format '%[fx:round(max(w,h)*1.16)]' "$TMP/$name.png")
  convert "$TMP/$name.png" -background none -gravity center -extent "${S}x${S}" -resize 192x192 -quality 88 "$ART/level-$name.webp"
done

# Icon: the model drew a rounded tile with white corners, so cut 48 px from every side first.
convert "$ICON" -crop 928x928+48+48 +repage "$TMP/icon.png"
BG=$(convert "$TMP/icon.png" -format '%[hex:p{4,4}]' info:)
convert "$TMP/icon.png" -resize 512x512 app/img/icon-512.png
convert "$TMP/icon.png" -resize 192x192 app/img/icon-192.png
convert "$TMP/icon.png" -resize 180x180 app/img/apple-touch-icon.png
# Maskable: shrink the art onto its own background so the safe zone keeps the whole pick.
convert -size 512x512 "xc:#$BG" \( "$TMP/icon.png" -resize 400x400 \) -gravity center -composite app/img/icon-maskable-512.png
convert "$TMP/icon.png" -resize 512x512 store-assets/icon-512.png

# Android launcher: legacy square icons and adaptive layers (foreground art at 66 % of the layer, solid background).
for d in mdpi:48:108 hdpi:72:162 xhdpi:96:216 xxhdpi:144:324 xxxhdpi:192:432; do
  IFS=: read -r n s a <<<"$d"
  convert "$TMP/icon.png" -resize "${s}x${s}" "$RES/mipmap-$n/ic_launcher.png"
  fg=$(( a * 66 / 100 ))
  convert -size "${a}x${a}" xc:none \( "$TMP/icon.png" -resize "${fg}x${fg}" \) -gravity center -composite "$RES/mipmap-$n/ic_launcher_foreground.png"
  convert -size "${a}x${a}" "xc:#$BG" "$RES/mipmap-$n/ic_launcher_background.png"
done
echo "Art written. Icon background #$BG"
