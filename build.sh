#!/bin/zsh
# Builds build/ClipShelf.app. "./build.sh install" also copies it to ~/Applications and starts it.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release --product ClipShelf
APP=build/ClipShelf.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/ClipShelf "$APP/Contents/MacOS/"
cp Info.plist "$APP/Contents/"

if [ ! -f build/AppIcon.icns ]; then
  swift scripts/make_icon.swift build/icon.png
  mkdir -p build/AppIcon.iconset
  for s in 16 32 128 256 512; do
    sips -z $s $s build/icon.png --out build/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
    sips -z $((s*2)) $((s*2)) build/icon.png --out build/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
  done
  iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
fi
cp build/AppIcon.icns "$APP/Contents/Resources/"

# A stable signature keeps the Accessibility permission between builds.
IDENTITY=$(security find-identity -v -p codesigning | grep -o '"Developer ID Application[^"]*"' | head -1 | tr -d '"' || true)
codesign --force --options runtime --sign "${IDENTITY:--}" "$APP"
echo "Built $APP (signed: ${IDENTITY:-ad-hoc})"

if [ "${1:-}" = "install" ]; then
  pkill -x ClipShelf && sleep 1 || true
  rm -rf ~/Applications/ClipShelf.app
  mkdir -p ~/Applications
  cp -R "$APP" ~/Applications/
  open ~/Applications/ClipShelf.app
  echo "Installed to ~/Applications/ClipShelf.app"
fi
