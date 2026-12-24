#!/bin/bash
# Bütün birim ve bileşen testleri. API çağrısı yapmaz.
set -euo pipefail
cd "$(dirname "$0")/../app"
swift build
swift test
