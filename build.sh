#!/bin/bash
# Compila DualBridge.app (app nativa macOS SwiftUI + AppKit, sin dependencias externas).
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Falta swiftc. Instala las herramientas de línea de comandos con: xcode-select --install" >&2
  exit 1
fi

APP_DIR="dist/DualBridge.app"
BIN_DIR="$APP_DIR/Contents/MacOS"
RES_DIR="$APP_DIR/Contents/Resources"

mkdir -p "$BIN_DIR" "$RES_DIR"

echo "Compilando DualBridge.app…"
swiftc -O \
  -parse-as-library \
  -o "$BIN_DIR/DualBridge" \
  src/HIDCore.swift \
  src/BridgeEngine.swift \
  src/ContentView.swift \
  src/DualBridgeApp.swift \
  -framework SwiftUI \
  -framework AppKit \
  -framework IOKit \
  -framework Foundation \
  -framework CoreGraphics

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>DualBridge</string>
  <key>CFBundleDisplayName</key>
  <string>DualBridge</string>
  <key>CFBundleIdentifier</key>
  <string>com.htsecurity.dualbridge</string>
  <key>CFBundleVersion</key>
  <string>1.0.0</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleExecutable</key>
  <string>DualBridge</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSAppSleepDisabled</key>
  <true/>
</dict>
</plist>
PLIST

echo "Listo: $(pwd)/$APP_DIR"
echo "Ábrela con: open $APP_DIR"
