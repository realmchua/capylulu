#!/bin/bash
# Package build/LuluPet.app into build/LuluPet.dmg for sharing.
# Ad-hoc signed build: on other Macs, first open needs right-click > Open
# (Gatekeeper) until a Developer ID + notarization pass replaces this.
set -euo pipefail
cd "$(dirname "$0")"

if [ ! -d build/LuluPet.app ]; then
  echo "build/LuluPet.app not found — run bash build.sh first." >&2
  exit 1
fi

rm -f build/LuluPet.dmg
hdiutil create \
  -volname "LuluPet" \
  -srcfolder build/LuluPet.app \
  -ov -format UDZO \
  build/LuluPet.dmg

echo "Wrote build/LuluPet.dmg"
ls -lh build/LuluPet.dmg
