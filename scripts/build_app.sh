#!/bin/bash
# Kulaktan.app paketini dist/ altında (ya da APP=yol ile verilen yerde) oluşturur. Xcode gerekmez, Command Line Tools yeter.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f app/vendor/engine/decoder.onnx ] || ./scripts/fetch_engine.sh
# macOS 27 SDK'sındaki SwiftUI makroları yalnızca tam Xcode ile gelir; Command Line Tools'ta 26 SDK'sı kullanılır.
if [ "$(uname -s)" = Darwin ] && [ "$(xcode-select -p)" = /Library/Developer/CommandLineTools ] && [ -d /Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk ]; then
  export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
fi
(cd app && swift build -c release --product CNApp)
APP=${APP:-dist/Kulaktan.app}
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/engine"
cp app/.build/release/CNApp "$APP/Contents/MacOS/Kulaktan"
strip -x "$APP/Contents/MacOS/Kulaktan"
cp app/Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f app/Resources/AppIcon.icns ]; then cp app/Resources/AppIcon.icns "$APP/Contents/Resources/"; fi
cp -R app/Resources/Lisanslar "$APP/Contents/Resources/"
cp app/vendor/engine/{text,sound,decoder}.onnx app/vendor/engine/vocab.json app/vendor/engine/libonnxruntime.dylib "$APP/Contents/Resources/engine/"
codesign --force --sign - "$APP/Contents/Resources/engine/libonnxruntime.dylib"
codesign --force --sign - "$APP"
du -sh "$APP"
