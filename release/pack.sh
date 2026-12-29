#!/usr/bin/env bash
# Packs dist/Immersive-Keep-Outfit-<version>.zip.
set -euo pipefail
cd "$(dirname "$0")/.."
name="Immersive-Keep-Outfit-$(cat release/VERSION)"
out="$PWD/dist/$name"
rm -rf dist
mkdir -p "$out"
cp -r scripts README.md CHANGELOG.md LICENSE "$out/"
(cd dist/"$name" && zip -qr "../$name.zip" .)
rm -r "$out"
unzip -l "dist/$name.zip"
