#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
swift build -c release
APP="$ROOT/dist/Lino.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Engine/bin" "$APP/Contents/Resources/Engine/scripts" "$APP/Contents/Resources/Engine/Integrations" "$ROOT/dist/Lino.iconset"
swift scripts/make-icon.swift "$ROOT/dist/Lino.iconset"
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
</dict>
</plist>
PLIST
echo "Built $APP"
cmake -S "$ROOT/Runtime" -B "$ROOT/.runtime-build" -DCMAKE_BUILD_TYPE=Release -DLUQ_BUILD_PLAYER=ON -DLUQ_BUILD_TESTS=ON
cmake --build "$ROOT/.runtime-build" --config Release --parallel
ctest --test-dir "$ROOT/.runtime-build" -C Release --output-on-failure
cp "$ROOT/.runtime-build/Lino" "$APP/Contents/Resources/Engine/bin/LinoPlayer"
chmod +x "$APP/Contents/Resources/Engine/bin/LinoPlayer"
cmake -S "$ROOT/Studio" -B "$ROOT/.studio-build" -DCMAKE_BUILD_TYPE=Release
cmake --build "$ROOT/.studio-build" --config Release --parallel
ctest --test-dir "$ROOT/.studio-build" -C Release --output-on-failure
cp "$ROOT/.studio-build/LinoStudio" "$APP/Contents/Resources/Engine/bin/LinoStudio"
chmod +x "$APP/Contents/Resources/Engine/bin/LinoStudio"
codesign --force --deep --sign - --timestamp=none "$APP"
codesign --verify --deep --strict "$APP"
echo "Built and verified the single Lino app bundle"
