#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

version=v2.0.3
archive="sherpa-onnx-$version-osx-arm64-static-no-tts-lib"
source=https://raw.githubusercontent.com/k2-fsa/sherpa-onnx/38016c6e0622e90bf417c35e8b47e0eb805af417
runtime=https://cdn.jsdelivr.net/gh/microsoft/onnxruntime@v1.28.2
model=https://huggingface.co/ai-babai/gigaam-v4-onnx/raw/d39e2a200f596315acef7003d246b65a73e9a327

mkdir -p vendor
stage=$(mktemp -d vendor/.sherpa-download.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT

fetch() { curl -fsSL --retry 2 "$1" -o "$2"; }
verify() { echo "$1  $2" | shasum -a 256 -c; }

fetch "https://github.com/k2-fsa/sherpa-onnx/releases/download/$version/$archive.tar.bz2" "$stage/runtime.tar.bz2"
verify 02d0059b66a8fcd20d711962943b37b59b499536077e6c3a42bb64c3d750455f "$stage/runtime.tar.bz2"
tar -xf "$stage/runtime.tar.bz2" -C "$stage"

package="$stage/$archive"
mkdir -p "$package/include" "$package/licenses"
fetch "$source/sherpa-onnx/c-api/c-api.h" "$package/include/c-api.h"
verify 1f738de63a206328253ff471edda96b011fa1bd6f2a028f82967a7761abc2edd "$package/include/c-api.h"
fetch "$source/LICENSE" "$package/licenses/sherpa-onnx-LICENSE.txt"
fetch "$runtime/LICENSE" "$package/licenses/onnxruntime-LICENSE.txt"
fetch "$runtime/ThirdPartyNotices.txt" "$package/licenses/onnxruntime-ThirdPartyNotices.txt"
fetch "$model/LICENSE" "$package/licenses/GigaAM-LICENSE.txt"
fetch "$model/NOTICE" "$package/licenses/GigaAM-NOTICE.txt"
touch "$package/.$version"
if [[ -d vendor/sherpa-onnx ]]; then
    mv vendor/sherpa-onnx "$stage/previous"
fi
mv "$package" vendor/sherpa-onnx
