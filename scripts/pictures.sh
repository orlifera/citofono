#!/bin/bash
# Takes the pictures of the notch for the landing page, with invented sessions: whole into build/pictures,
# and cut for the page into site/.
#   scripts/pictures.sh        needs a Debug build, magick and cwebp, and the terminal allowed to record the screen
# The notch is Liquid Glass, which only the screen itself draws. So the real app runs on the left edge over a
# plain wall (scripts/backdrop.swift), and only that piece of the screen is photographed. The glass follows the
# appearance of the Mac, so the pictures are dark on a Mac set to dark.
set -euo pipefail
cd "$(dirname "$0")/.."
APP=build/Build/Products/Debug/Citofono.app/Contents/MacOS/Citofono
[ -x "$APP" ] || { echo "Build first: xcodegen generate && xcodebuild -project Citofono.xcodeproj -scheme Citofono -configuration Debug -derivedDataPath build build" >&2; exit 1; }
OUT=build/pictures; rm -rf "$OUT"; mkdir -p "$OUT"
DATA=$(mktemp -d); echo '{"left": true, "along": 0.5}' > "$DATA/state.json"
swiftc -O scripts/backdrop.swift -o "$DATA/backdrop"
# The notch keeps its middle here: see Notch.frame. The picture is 800 × 500 points around it, at the edge.
read -r H MID <<< "$(swift -e 'import AppKit; let s = NSScreen.screens[0].frame, largest = 78.0 + 6 * 52 + 28 + 8, room = max(0, s.height - largest - 96); print(Int(s.height), Int(s.maxY - 48 - largest / 2 - room / 2))')"
W=800; T=500
PIDS=()
trap 'for p in "${PIDS[@]:-}"; do kill "$p" 2>/dev/null || true; done; rm -rf "$DATA"' EXIT
shot() { # name, sessions, open?
  "$DATA/backdrop" 0 $((MID - T / 2)) $W $T & local wall=$!; PIDS+=("$wall")
  env CITOFONO_DATA="$DATA" CITOFONO_SAMPLE="$2" ${3:+CITOFONO_OPEN=1} "$APP" -AppleLanguages "(en)" -AppleLocale en_US & local app=$!; PIDS+=("$app")
  sleep 3
  screencapture -x -R "0,$((H - MID - T / 2)),$W,$T" "$OUT/$1.png"
  kill "$app" "$wall"; wait "$app" "$wall" 2>/dev/null || true
}
shot closed 4
shot open 4 open
shot quiet 0 open
# For the page, in pixels: the closed and the open notch cut at the same spot, so that one fades into the other.
cut() { magick "$OUT/$1.png" -crop "$2" +repage "$DATA/$1.png" 2>/dev/null && cwebp -quiet -q 86 "$DATA/$1.png" -o "site/$1.webp"; }
cut closed 800x680+0+160; cut open 800x680+0+160; cut quiet 800x440+0+280
echo "Pictures in $OUT and site/. Look at them before you publish: site/share.jpg is a picture of the top of the page, taken apart."
