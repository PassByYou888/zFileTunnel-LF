#!/usr/bin/env bash
# Build zFileTunnel-LF Linux x86_64 installer tarball from built binaries.
# Usage: bash installers/linux/build_linux_package.sh [out_dir]
set -euo pipefail

VERSION="5.1.0"
PRODUCT="zFileTunnel-LF"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="${1:-$REPO_ROOT/installers/dist}"
BIN_SRC="${ZFT_BIN_SRC:-$REPO_ROOT/Binary}"
if [ ! -x "$BIN_SRC/zft_studio" ] && [ -x "$REPO_ROOT/out/zft_studio" ]; then
  BIN_SRC="$REPO_ROOT/out"
fi
PKG_NAME="${PRODUCT}_v${VERSION}_linux-x86_64"
STAGE_ROOT="$(mktemp -d)"
STAGE="$STAGE_ROOT/$PKG_NAME"

cleanup() { rm -rf "$STAGE_ROOT"; }
trap cleanup EXIT

for exe in zft_studio zft_server zft_cli zft_mcp zft_selftest; do
  if [ ! -x "$BIN_SRC/$exe" ]; then
    echo "Missing executable: $BIN_SRC/$exe (build first)" >&2
    exit 1
  fi
done

mkdir -p "$STAGE/bin" "$STAGE/web" "$STAGE/docs" "$STAGE/licenses" "$STAGE/assets" "$STAGE/agent-kb" "$OUT_DIR"
for exe in zft_studio zft_server zft_cli zft_mcp zft_selftest; do
  cp -f "$BIN_SRC/$exe" "$STAGE/bin/$exe"
  chmod 0755 "$STAGE/bin/$exe"
done
cp -Rf "$REPO_ROOT/web/." "$STAGE/web/"
cp -Rf "$REPO_ROOT/docs/." "$STAGE/docs/"
cp -Rf "$REPO_ROOT/LICENSES/." "$STAGE/licenses/"
[ -d "$REPO_ROOT/assets" ] && cp -Rf "$REPO_ROOT/assets/." "$STAGE/assets/"
[ -d "$REPO_ROOT/agent-kb" ] && cp -Rf "$REPO_ROOT/agent-kb/." "$STAGE/agent-kb/"
for f in README.md README_en.md LICENSE NOTICE THIRD_PARTY_NOTICES.md PLATFORM_COMPATIBILITY.md llms.txt; do
  [ -f "$REPO_ROOT/$f" ] && cp -f "$REPO_ROOT/$f" "$STAGE/$f"
done
cp -f "$REPO_ROOT/installers/deps-manifest.json" "$STAGE/deps-manifest.json"
cp -f "$REPO_ROOT/installers/mcp-config.example.json" "$STAGE/mcp-config.example.json"
cp -f "$REPO_ROOT/installers/linux/install.sh" "$STAGE/install.sh"
cp -f "$REPO_ROOT/installers/linux/uninstall.sh" "$STAGE/uninstall.sh"
chmod 0755 "$STAGE/install.sh" "$STAGE/uninstall.sh"

TARBALL="$OUT_DIR/${PKG_NAME}.tar.gz"
tar -C "$STAGE_ROOT" -czf "$TARBALL" "$PKG_NAME"
(cd "$OUT_DIR" && sha256sum "$(basename "$TARBALL")" > "SHA256SUMS-linux-v${VERSION}.txt")
echo "Built $TARBALL"
ls -lh "$TARBALL"