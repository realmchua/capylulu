#!/bin/bash
# Build LuluPet.app on a Mac with Xcode Command Line Tools only (no Xcode project).
# Usage: ./build.sh   ->  build/LuluPet.app
set -euo pipefail
cd "$(dirname "$0")"

APP="build/LuluPet.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -target arm64-apple-macos13.0 \
  -o "$APP/Contents/MacOS/LuluPet" \
  Sources/LuluPet/*.swift

cp Info.plist "$APP/Contents/Info.plist"
cp Resources/*.png "$APP/Contents/Resources/"

# App icon: build AppIcon.icns from the Lulu head art (macOS tools only).
if [ -f Resources/icon_1024.png ] && command -v iconutil >/dev/null 2>&1; then
  ICONSET="$(mktemp -d)/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for spec in 16:icon_16x16 32:icon_16x16@2x 32:icon_32x32 64:icon_32x32@2x \
              128:icon_128x128 256:icon_128x128@2x 256:icon_256x256 \
              512:icon_256x256@2x 512:icon_512x512 1024:icon_512x512@2x; do
    sips -z "${spec%%:*}" "${spec%%:*}" Resources/icon_1024.png \
      --out "$ICONSET/${spec##*:}.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
fi

# Ad-hoc signature so macOS treats it as one stable identity for the
# Input Monitoring grant. (A Developer ID signature comes later, if ever.)
codesign --force --deep --sign - "$APP"

echo "Built: $APP"
echo "Run:   open $APP"
echo "First run: grant Input Monitoring in System Settings > Privacy & Security"
echo "           > Input Monitoring, then toggle Stop/Start Sync from the menu bar."
