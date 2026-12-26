#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/PrismBuild.XXXXXXXX")"
trap 'rm -rf "$scratch"' EXIT
for arch in arm64 x86_64; do
  swiftc -swift-version 5 -target "$arch-apple-macos13.0" -module-cache-path "${PRISM_MODULE_CACHE:-$scratch/cache}" -O -whole-module-optimization src/*.swift -o "$scratch/$arch"
done
lipo -create "$scratch/arm64" "$scratch/x86_64" -output "$scratch/prism-mcp"
codesign --force --sign - --timestamp=none "$scratch/prism-mcp"
codesign --verify --all-architectures --strict "$scratch/prism-mcp"
mkdir -p plugins/prompt-prism/bin
install -m 755 "$scratch/prism-mcp" plugins/prompt-prism/bin/prism-mcp
lipo -archs plugins/prompt-prism/bin/prism-mcp
