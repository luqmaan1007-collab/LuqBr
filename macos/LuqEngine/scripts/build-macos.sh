#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
swift build -c release
APP="$ROOT/dist/LuqEngine.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Engine/bin" "$APP/Contents/Resources/Engine/scripts" "$APP/Contents/Resources/Engine/Integrations"
cp ".build/release/LuqEngine" "$APP/Contents/MacOS/LuqEngine"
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
<key>CFBundleName</key><string>LuqEngine</string>
<key>CFBundleDisplayName</key><string>LuqEngine</string>
<key>CFBundleIdentifier</key><string>com.luqbr.luqengine</string>
<key>CFBundleExecutable</key><string>LuqEngine</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
echo "Built $APP"
