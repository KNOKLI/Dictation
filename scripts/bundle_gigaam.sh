#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

destination="${1:?Укажи папку модели внутри приложения}"
cache=vendor/gigaam-v4
installed="$HOME/Library/Application Support/Dictation/Models/GigaAM-v4"
# Версия и контрольные суммы совпадают с SpeechModel.swift.
remote=https://huggingface.co/ai-babai/gigaam-v4-onnx/resolve/d39e2a200f596315acef7003d246b65a73e9a327/ctc-e2e

verify() (
    cd "$1" || exit 1
    shasum -a 256 -c <<'HASHES'
0f61ec8ca69517cb68e24531c5000053b80ab84cf7071cc294571edfae493462  model.int8.onnx
c6a37fab667d53c37e66835c90083808daa116c3993c5e93ce518b5a3896de6e  tokens.txt
HASHES
)

if verify "$cache" >/dev/null 2>&1; then
    model_directory="$cache"
elif verify "$installed" >/dev/null 2>&1; then
    model_directory="$installed"
else
    mkdir -p vendor
    staging=$(mktemp -d vendor/.gigaam-download.XXXXXXXX)
    trap 'rm -rf "$staging"' EXIT
    for file in model.int8.onnx tokens.txt; do
        curl -fsSL --retry 2 "$remote/$file" -o "$staging/$file"
    done
    verify "$staging"
    mkdir -p "$cache"
    mv "$staging/model.int8.onnx" "$staging/tokens.txt" "$cache/"
    model_directory="$cache"
fi

mkdir -p "$destination"
install -m 644 "$model_directory/model.int8.onnx" "$model_directory/tokens.txt" "$destination/"
verify "$destination"
