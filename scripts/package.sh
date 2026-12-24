#!/bin/bash
# Paylaşılabilir disk görüntüsü üretir: dist/Kulaktan-<sürüm>.dmg. Kurulu dist/Kulaktan.app'e dokunmaz.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" app/Resources/Info.plist)
OUT=dist/Kulaktan-$VERSION.dmg
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
APP="$STAGE/Kulaktan.app" ./scripts/build_app.sh
codesign --verify --deep --strict "$STAGE/Kulaktan.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -ov -fs HFS+ -format UDZO -volname "Kulaktan $VERSION" -srcfolder "$STAGE" "$OUT"
hdiutil verify -quiet "$OUT"
du -h "$OUT"
shasum -a 256 "$OUT"
