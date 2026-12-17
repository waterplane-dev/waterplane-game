#!/usr/bin/env bash
# Launcher icon layers: `tools/icon.sh` renders brand/icon-bg.svg and brand/icon-fg.svg with headless
# Chrome (ImageMagick's own SVG renderer drops the gradients) into res/mipmap-*dpi/ic_launcher_{background,foreground}.png.
# res/mipmap-anydpi-v26/ic_launcher.xml stacks them as an adaptive icon, so the launcher masks the
# scene itself instead of shrinking a square picture into a white disc. ic_launcher.png stays the
# legacy icon for Android 7 (API 24-25).
set -euo pipefail
cd "$(dirname "$0")/.."
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
# The SVGs are repo content (a pull request can change them): render them in a throwaway profile,
# never the owner's, with scripts off and no network.
for layer in bg fg; do
  "$CHROME" --headless --disable-gpu --hide-scrollbars --default-background-color=00000000 \
    --user-data-dir="$TMP/profile" --no-first-run --blink-settings=scriptEnabled=false \
    --proxy-server=127.0.0.1:9 --proxy-bypass-list='<-loopback>' \
    --window-size=768,768 --screenshot="$TMP/$layer.png" "file://$PWD/brand/icon-$layer.svg" 2>/dev/null
done
for d in mdpi:108 hdpi:162 xhdpi:216 xxhdpi:324 xxxhdpi:432; do
  dir="res/mipmap-${d%%:*}"; px="${d#*:}"
  magick "$TMP/bg.png" -resize ${px}x${px} -alpha off -strip "$dir/ic_launcher_background.png"
  magick "$TMP/fg.png" -resize ${px}x${px} -strip "PNG32:$dir/ic_launcher_foreground.png"
done
