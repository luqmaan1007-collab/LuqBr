#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
swift build -c release
APP="$ROOT/dist/Lino.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Engine/bin" "$APP/Contents/Resources/Engine/scripts" "$APP/Contents/Resources/Engine/Integrations" "$ROOT/dist/Lino.iconset"
swift scripts/make-icon.swift Resources/LinoIcon.svg "$ROOT/dist/Lino.iconset"
iconutil -c icns "$ROOT/dist/Lino.iconset" -o "$APP/Contents/Resources/Lino.icns"
rm -rf "$ROOT/dist/Lino.iconset"
cp ".build/release/Lino" "$APP/Contents/MacOS/Lino"
cp ".build/release/luqengine-mcp" "$APP/Contents/Resources/Engine/bin/luqengine-mcp"
cp scripts/export.sh scripts/build-macos.sh "$APP/Contents/Resources/Engine/scripts/"
cp -R Integrations/. "$APP/Contents/Resources/Engine/Integrations/"
cp README.md "$APP/Contents/Resources/Engine/README.md"
chmod +x "$APP/Contents/Resources/Engine/bin/luqengine-mcp" "$APP/Contents/Resources/Engine/scripts/"*.sh
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
<key>CFBundleName</key><string>Lino</string>
<key>CFBundleDisplayName</key><string>Lino</string>
<key>CFBundleIdentifier</key><string>com.luqbr.lino</string>
<key>CFBundleExecutable</key><string>Lino</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>Lino</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>CFBundleDocumentTypes</key>
<array>
<dict>
<key>CFBundleTypeName</key><string>Lino Project</string>
<key>CFBundleTypeRole</key><string>Editor</string>
<key>LSHandlerRank</key><string>Owner</string>
<key>LSItemContentTypes</key><array><string>com.luqbr.lino-project</string></array>
</dict>
</array>
<key>UTExportedTypeDeclarations</key>
<array>
<dict>
<key>UTTypeIdentifier</key><string>com.luqbr.lino-project</string>
<key>UTTypeDescription</key><string>Lino Game Project Manifest</string>
<key>UTTypeConformsTo</key><array><string>public.json</string><string>public.data</string></array>
<key>UTTypeTagSpecification</key>
<dict><key>public.filename-extension</key><array><string>lino</string></array><key>public.mime-type</key><string>application/vnd.lino.project+json</string></dict>
</dict>
</array>
</dict>
</plist>
PLIST
echo "Built $APP"

cmake -S "$ROOT/Studio" -B "$ROOT/.studio-build" -DCMAKE_BUILD_TYPE=Release
cmake --build "$ROOT/.studio-build" --config Release --parallel
STUDIO="$ROOT/dist/LinoStudio.app"
rm -rf "$STUDIO"
mkdir -p "$STUDIO/Contents/MacOS"
cp "$ROOT/.studio-build/LinoStudio" "$STUDIO/Contents/MacOS/LinoStudio"
cat > "$STUDIO/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
<key>CFBundleName</key><string>Lino Studio</string>
<key>CFBundleDisplayName</key><string>Lino Studio</string>
<key>CFBundleIdentifier</key><string>com.luqbr.linostudio</string>
<key>CFBundleExecutable</key><string>LinoStudio</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
chmod +x "$STUDIO/Contents/MacOS/LinoStudio"
echo "Built $STUDIO"
