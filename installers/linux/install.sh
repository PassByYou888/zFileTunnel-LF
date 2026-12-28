#!/usr/bin/env bash
set -euo pipefail

VERSION="5.2.1"
PRODUCT="zFileTunnel-LF"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${ZFT_INSTALL_DIR:-$HOME/.local/opt/$PRODUCT}"
BIN_DIR="${ZFT_BIN_DIR:-$HOME/.local/bin}"
APP_DIR="$HOME/.local/share/applications"
DESKTOP_FILE="$APP_DIR/zfiletunnel.desktop"

say() { printf '[zft-install] %s\n' "$*"; }

if [ ! -x "$HERE/bin/zft_server" ]; then
  echo "[zft-install] ERROR: payload not found under $HERE/bin" >&2
  exit 1
fi

say "Installing $PRODUCT $VERSION to $INSTALL_DIR"
mkdir -p "$INSTALL_DIR/bin" "$INSTALL_DIR/web" "$INSTALL_DIR/docs" "$INSTALL_DIR/licenses" "$INSTALL_DIR/assets" "$INSTALL_DIR/agent-kb" "$BIN_DIR" "$APP_DIR"

for exe in zft_studio zft_server zft_cli zft_mcp zft_selftest; do
  cp -f "$HERE/bin/$exe" "$INSTALL_DIR/bin/$exe"
  chmod 0755 "$INSTALL_DIR/bin/$exe"
done
[ -d "$HERE/web" ] && cp -Rf "$HERE/web/." "$INSTALL_DIR/web/"
[ -d "$HERE/docs" ] && cp -Rf "$HERE/docs/." "$INSTALL_DIR/docs/"
[ -d "$HERE/licenses" ] && cp -Rf "$HERE/licenses/." "$INSTALL_DIR/licenses/"
[ -d "$HERE/assets" ] && cp -Rf "$HERE/assets/." "$INSTALL_DIR/assets/"
[ -d "$HERE/agent-kb" ] && cp -Rf "$HERE/agent-kb/." "$INSTALL_DIR/agent-kb/"
for f in README.md README_en.md LICENSE NOTICE THIRD_PARTY_NOTICES.md PLATFORM_COMPATIBILITY.md llms.txt deps-manifest.json mcp-config.example.json uninstall.sh; do
  [ -f "$HERE/$f" ] && cp -f "$HERE/$f" "$INSTALL_DIR/$f"
done
chmod 0755 "$INSTALL_DIR/uninstall.sh" 2>/dev/null || true

for exe in zft_studio zft_server zft_cli zft_mcp zft_selftest; do
  ln -sfn "$INSTALL_DIR/bin/$exe" "$BIN_DIR/$exe"
done

missing=""
for lib in libgtk-x11-2.0.so.0 libgdk-x11-2.0.so.0 libglib-2.0.so.0 libgdk_pixbuf-2.0.so.0 libpango-1.0.so.0 libX11.so.6; do
  if ! ldconfig -p 2>/dev/null | grep -F "$lib" >/dev/null 2>&1; then
    missing="$missing $lib"
  fi
done

if [ -z "$missing" ]; then
  cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=zFileTunnel Studio
Comment=Encrypted LingoFuse file tunnel desktop studio
Exec=$INSTALL_DIR/bin/zft_studio
Icon=$INSTALL_DIR/assets/zft_icon_256.png
Terminal=false
Categories=Network;FileTransfer;Utility;
StartupNotify=true
EOF
  chmod 0644 "$DESKTOP_FILE"
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
  say "Desktop entry installed: $DESKTOP_FILE"
else
  say "WARNING: missing GTK2 runtime libraries:$missing"
  say "zft_server, zft_cli, zft_mcp and zft_selftest can still be used."
  say "Install GTK2 with: sudo apt-get install libgtk2.0-0 libgdk-pixbuf2.0-0 libpango-1.0-0 libx11-6"
  say "(or: sudo dnf install gtk2 gdk-pixbuf2 pango libX11 / sudo pacman -S gtk2 pango libx11)"
  say "Then rerun this installer to add the desktop entry."
fi

if ! printf '%s' ":$PATH:" | grep -q ":$BIN_DIR:"; then
  say "NOTE: add $BIN_DIR to PATH to run zft_studio / zft_server / zft_cli / zft_mcp by name."
fi
say "Installation complete."
say "  GUI:      $INSTALL_DIR/bin/zft_studio"
say "  Server:   $INSTALL_DIR/bin/zft_server --root /srv/files --listen 0.0.0.0:9897 --password-file ./server.pass --web 0.0.0.0:9898"
say "  CLI:      $INSTALL_DIR/bin/zft_cli --help"
say "  MCP:      $INSTALL_DIR/bin/zft_mcp --help"
say "  Uninstall: $INSTALL_DIR/uninstall.sh"