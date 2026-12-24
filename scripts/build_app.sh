#!/bin/bash
# Kulaktan.app paketini dist/ altında oluşturur. Xcode gerekmez, Command Line Tools yeter.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f app/vendor/engine/decoder.onnx ] || ./scripts/fetch_engine.sh
(cd app && swift build -c release --product CNApp)
APP=dist/Kulaktan.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/engine"
cp app/.build/release/CNApp "$APP/Contents/MacOS/Kulaktan"
strip -x "$APP/Contents/MacOS/Kulaktan"
cp app/Resources/Info.plist "$APP/Contents/Info.plist"
[ -f app/Resources/AppIcon.icns ] && cp app/Resources/AppIcon.icns "$APP/Contents/Resources/"
cp app/vendor/engine/{text,sound,decoder}.onnx app/vendor/engine/vocab.json app/vendor/engine/libonnxruntime.dylib "$APP/Contents/Resources/engine/"
codesign --force --sign - "$APP/Contents/Resources/engine/libonnxruntime.dylib"
codesign --force --sign - "$APP"
du -sh "$APP"
