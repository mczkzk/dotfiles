#!/bin/bash
# Draws a local HTML or SVG file as a PNG with headless Chrome, keeping transparency.
#   bash shot.sh IN.html OUT.png WIDTH HEIGHT [SCALE]
# SCALE 2 (the default) is for sheets to look at; use 1 for a final icon, so that 1024 means 1024 px.
set -euo pipefail
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
[ -x "$chrome" ] || { echo "Google Chrome not found: draw the file another way (Playwright, a browser tool)" >&2; exit 1; }
in=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
"$chrome" --headless=new --disable-gpu --hide-scrollbars --default-background-color=00000000 \
  --force-device-scale-factor="${5:-2}" --window-size="$3,$4" --screenshot="$2" "file://$in" 2>/dev/null
echo "$2"
