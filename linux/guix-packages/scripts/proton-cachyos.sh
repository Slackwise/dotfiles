#!/usr/bin/env bash
# Install the latest proton-cachyos (x86-64-v3 build) for Steam.
# Usage: proton-cachyos.sh [compatibilitytools.d dir]
set -euo pipefail

dest="${1:-$HOME/.local/share/Steam/compatibilitytools.d}"
api=https://api.github.com/repos/CachyOS/proton-cachyos/releases/latest
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

url="$(curl -fsSL "$api" |
  jq -r '.assets[] | select(.name | endswith("-slr-x86_64_v3.tar.xz")) | .browser_download_url')"
[ -n "$url" ] || { echo "no x86_64_v3 asset found" >&2; exit 1; }

cd "$tmp"
curl -fSLO "$url"
curl -fSLO "${url%.tar.xz}.sha512sum"
sha512sum -c "$(basename "${url%.tar.xz}").sha512sum"
mkdir -p "$dest"
tar -xf "$(basename "$url")" -C "$dest"
echo "Installed into $dest; restart Steam and pick it in Compatibility."
