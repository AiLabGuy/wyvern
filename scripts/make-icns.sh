#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Wyvern Contributors
# SPDX-License-Identifier: MIT

# Builds build/AppIcon.icns, the default app icon, from the macOS squircle master
# assets/icon/wyvern-wings-icon-macos-1024.png (white wing outlines on a dark gradient,
# CC-BY-4.0, see ASSETS.md). Every slot is scaled from that 1024 px master.
# The earlier wyvern-head renders in assets/icon stay as the source of the alternate icons.

set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "make-icns.sh requires macOS (Darwin) because it uses iconutil. This host is $(uname -s)." >&2
  exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MASTER="$ROOT/assets/icon/wyvern-wings-icon-macos-1024.png"
SET="$ROOT/build/AppIcon.iconset"
if [[ ! -f "$MASTER" ]]; then
  echo "missing ${MASTER}" >&2
  exit 1
fi
rm -rf "$SET"
mkdir -p "$SET"

render() {
  sips -s format png -z "$1" "$1" "$MASTER" --out "$SET/$2" >/dev/null
}

render 16 icon_16x16.png
render 32 icon_16x16@2x.png
render 32 icon_32x32.png
render 64 icon_32x32@2x.png
render 128 icon_128x128.png
render 256 icon_128x128@2x.png
render 256 icon_256x256.png
render 512 icon_256x256@2x.png
render 512 icon_512x512.png
cp "$MASTER" "$SET/icon_512x512@2x.png"

iconutil -c icns "$SET" -o "$ROOT/build/AppIcon.icns"
echo "Wrote build/AppIcon.icns"
