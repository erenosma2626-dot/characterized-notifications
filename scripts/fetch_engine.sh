#!/bin/bash
# Ses motorunu app/vendor/engine altına kurar: ONNX Runtime + EMA Lightning'in ONNX sürümü.
# Bir kez çalıştırmak yeter. Python yalnızca çeviri sırasında kullanılır, uygulamaya girmez.
set -euo pipefail
cd "$(dirname "$0")/.."
# Resmi sürüm kullanım kaydını Microsoft'a yollar (ADR-0009)
export ORT_DISABLE_TELEMETRY=1
VERSION=1.32.0
OUT=app/vendor/engine
mkdir -p "$OUT" .venvs
case "$(uname -s)" in
  Darwin) PKG=onnxruntime-osx-arm64-$VERSION; LIB=libonnxruntime.dylib ;;
  *)      PKG=onnxruntime-linux-x64-$VERSION; LIB=libonnxruntime.so ;;
esac
if [ ! -f "$OUT/$LIB" ]; then
  TMP=$(mktemp -d)
  curl -fsSL --retry 5 --retry-all-errors -o "$TMP/ort.tgz" "https://github.com/microsoft/onnxruntime/releases/download/v$VERSION/$PKG.tgz"
  tar xzf "$TMP/ort.tgz" -C "$TMP"
  cp -L "$TMP/$PKG/lib/$LIB" "$OUT/$LIB"
  rm -rf "$TMP"
fi
if [ ! -f "$OUT/decoder.onnx" ]; then
  uv venv -q --allow-existing --python 3.13 .venvs/export
  uv pip install -q --python .venvs/export/bin/python torch ema-lightning==1.1.2 onnx onnxruntime==$VERSION
  .venvs/export/bin/python evals/tts/export_onnx.py "$OUT"
fi
du -sh "$OUT"
