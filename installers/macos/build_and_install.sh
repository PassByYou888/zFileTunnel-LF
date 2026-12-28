#!/usr/bin/env bash
# zFileTunnel-LF macOS L3 source build + user-level install helper.
# Requires Xcode Command Line Tools, Lazarus 4.2+ (Cocoa widgetset) and FPC 3.2.2+.
set -euo pipefail

VERSION="5.2.2"
PRODUCT="zFileTunnel-LF"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INSTALL_DIR="${ZFT_INSTALL_DIR:-$HOME/.local/opt/$PRODUCT}"

say() { printf '[zft-macos] %s\n' "$*"; }

if [ "$(uname -s)" != "Darwin" ]; then
  echo "[zft-macos] ERROR: this helper must run on macOS (Darwin)." >&2
  exit 1
fi

if ! command -v lazbuild >/dev/null 2>&1; then
  echo "[zft-macos] lazbuild not found. Install Lazarus (e.g. brew install --cask lazarus) and retry." >&2
  exit 1
fi

say "Building console tools (FPC)..."
mkdir -p "$REPO_ROOT/build-macos"
for demo in zft_cli zft_server zft_selftest zft_mcp; do
  lazbuild --build-all --bm=Release "$REPO_ROOT/demos/$demo/$demo.lpi"
done
say "Building LCL Cocoa studio..."
lazbuild --build-all --bm=Release "$REPO_ROOT/demos/zft_studio/zft_studio.lpi"

SRC_BIN="${ZFT_BUILD_BIN:-$REPO_ROOT/Binary}"
if [ ! -x "$SRC_BIN/zft_studio" ]; then
  SRC_BIN="$HOME/.lazarus/bin"
fi
if [ ! -x "$SRC_BIN/zft_studio" ]; then
  echo "[zft-macos] ERROR: built zft_studio not found (looked in $REPO_ROOT/Binary). Check lazbuild output paths." >&2
  exit 1
fi

say "Installing $PRODUCT $VERSION to $INSTALL_DIR"
mkdir -p "$INSTALL_DIR/bin" "$INSTALL_DIR/web" "$INSTALL_DIR/docs" "$INSTALL_DIR/licenses" "$INSTALL_DIR/assets" "$INSTALL_DIR/agent-kb"
for exe in zft_studio zft_server zft_cli zft_mcp zft_selftest; do
  cp -f "$SRC_BIN/$exe" "$INSTALL_DIR/bin/$exe"
  chmod 0755 "$INSTALL_DIR/bin/$exe"
done
[ -d "$REPO_ROOT/web" ] && cp -Rf "$REPO_ROOT/web/." "$INSTALL_DIR/web/"
[ -d "$REPO_ROOT/docs" ] && cp -Rf "$REPO_ROOT/docs/." "$INSTALL_DIR/docs/"
[ -d "$REPO_ROOT/LICENSES" ] && cp -Rf "$REPO_ROOT/LICENSES/." "$INSTALL_DIR/licenses/"
[ -d "$REPO_ROOT/assets" ] && cp -Rf "$REPO_ROOT/assets/." "$INSTALL_DIR/assets/"
[ -d "$REPO_ROOT/agent-kb" ] && cp -Rf "$REPO_ROOT/agent-kb/." "$INSTALL_DIR/agent-kb/"
for f in README.md README_en.md LICENSE NOTICE THIRD_PARTY_NOTICES.md PLATFORM_COMPATIBILITY.md llms.txt installers/deps-manifest.json installers/mcp-config.example.json; do
  [ -f "$REPO_ROOT/$f" ] && cp -f "$REPO_ROOT/$f" "$INSTALL_DIR/$(basename "$f")"
done

APP_BUNDLE="$INSTALL_DIR/zFileTunnel Studio.app"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp -f "$SRC_BIN/zft_studio" "$APP_BUNDLE/Contents/MacOS/zft_studio"
chmod 0755 "$APP_BUNDLE/Contents/MacOS/zft_studio"
[ -f "$REPO_ROOT/assets/zft.icns" ] && cp -f "$REPO_ROOT/assets/zft.icns" "$APP_BUNDLE/Contents/Resources/zft.icns"
cat > "$APP_BUNDLE/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>zFileTunnel Studio</string>
  <key>CFBundleDisplayName</key><string>zFileTunnel Studio</string>
  <key>CFBundleIdentifier</key><string>net.zpascal.zfiletunnel.studio</string>
  <key>CFBundleVersion</key><string>5.2.2</string>
  <key>CFBundleShortVersionString</key><string>5.2.2</string>
  <key>CFBundleExecutable</key><string>zft_studio</string>
  <key>CFBundleIconFile</key><string>zft</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
</dict>
</plist>
PLIST

cat > "$INSTALL_DIR/Uninstall.command" <<EOF
#!/usr/bin/env bash
set -euo pipefail
rm -rf "$INSTALL_DIR"
echo "Removed $INSTALL_DIR"
EOF
chmod 0755 "$INSTALL_DIR/Uninstall.command"
say "Configuration sample: $INSTALL_DIR/mcp-config.example.json"
say "Agent knowledge base: $INSTALL_DIR/agent-kb/"
say "App bundle: $APP_BUNDLE"
say "Launch the studio with: $INSTALL_DIR/zFileTunnel Studio.app/Contents/MacOS/zft_studio"
say "Note: macOS support is L3 source-level; run zft_selftest before production use."