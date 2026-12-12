#!/bin/bash
# Compila DualBridge.app (app nativa macOS SwiftUI + AppKit, sin bibliotecas de terceros).
# chiaki-ng no se incluye: hay que instalarlo aparte. La app lo lanza como programa externo.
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

# Generar icono .icns si es posible
ICON_PNG="assets/icon_1024.png"
if [ ! -f "$ICON_PNG" ] && [ -f "scripts/gen_icon.swift" ]; then
  mkdir -p assets
  swiftc -parse-as-library -o dist/gen_icon scripts/gen_icon.swift -framework SwiftUI -framework AppKit
  ./dist/gen_icon "$ICON_PNG"
fi

if [ -f "$ICON_PNG" ] && command -v sips >/dev/null 2>&1 && command -v iconutil >/dev/null 2>&1; then
  ICONSET="dist/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for sz in 16 32 128 256 512; do
    sips -z "$sz" "$sz" "$ICON_PNG" --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null
    sz2=$((sz * 2))
    sips -z "$sz2" "$sz2" "$ICON_PNG" --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$RES_DIR/AppIcon.icns"
fi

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
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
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
