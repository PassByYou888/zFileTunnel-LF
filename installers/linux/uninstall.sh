#!/usr/bin/env bash
set -euo pipefail

PRODUCT="zFileTunnel-LF"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${ZFT_INSTALL_DIR:-$HOME/.local/opt/$PRODUCT}"
BIN_DIR="${ZFT_BIN_DIR:-$HOME/.local/bin}"

say() { printf '[zft-uninstall] %s\n' "$*"; }
if [[ "${ZFT_UNINSTALL_SELFCOPY:-}" != "1" ]]; then
  SELF_COPY="$(mktemp "${TMPDIR:-/tmp}/zft-uninstall.XXXXXX.sh")"
  cp "$0" "$SELF_COPY"
  chmod +x "$SELF_COPY"
  export SELF_COPY
  ZFT_UNINSTALL_SELFCOPY=1 exec bash "$SELF_COPY" "$@"
fi

say "Removing $PRODUCT from $INSTALL_DIR"

for exe in zft_studio zft_server zft_cli zft_mcp zft_selftest; do
  rm -f "$BIN_DIR/$exe"
done
rm -f "$HOME/.local/share/applications/zfiletunnel.desktop"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true

case "$INSTALL_DIR" in
  "$HOME/.local/opt/"*) rm -rf "$INSTALL_DIR" ;;
  *) say "Install directory $INSTALL_DIR is outside ~/.local/opt; remove it manually if desired." ;;
esac
rm -f "$SELF_COPY" 2>/dev/null || true
say "Uninstall complete."