#!/bin/bash
# Bütün birim ve bileşen testleri. API çağrısı yapmaz.
set -euo pipefail
cd "$(dirname "$0")/../app"
# macOS 27 SDK'sındaki SwiftUI makroları yalnızca tam Xcode ile gelir; Command Line Tools'ta 26 SDK'sı kullanılır.
if [ "$(uname -s)" = Darwin ] && [ "$(xcode-select -p)" = /Library/Developer/CommandLineTools ] && [ -d /Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk ]; then
  export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
fi
swift build
# Command Line Tools'ta SwiftPM test makrolarının eklentisini her zaman bulamıyor; yolu açıkça verilir.
PLUGINS=/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
if [ -n "${SDKROOT:-}" ] && [ -d "$PLUGINS" ]; then
  swift test -Xswiftc -plugin-path -Xswiftc "$PLUGINS"
else
  swift test
fi
