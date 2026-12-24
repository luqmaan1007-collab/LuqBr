#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
APP_NAME="Storage Sentinel"
APP="$ROOT/dist/$APP_NAME.app"
mkdir -p "$ROOT/dist" "$APP/Contents/MacOS"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
swiftc -O -parse-as-library -target arm64-apple-macos13.0 -sdk "$SDK" -framework SwiftUI -framework AppKit -framework Foundation "$ROOT/macos/StorageSentinel/Sources/StorageSentinel/main.swift" -o "$APP/Contents/MacOS/StorageSentinel"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>StorageSentinel</string>
<key>CFBundleIdentifier</key><string>com.luqbr.storagesentinel</string>
<key>CFBundleName</key><string>Storage Sentinel</string>
<key>CFBundleDisplayName</key><string>Storage Sentinel</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
/usr/bin/codesign --force --deep --sign - "$APP"
hdiutil create -volname "$APP_NAME" -srcfolder "$APP" -ov -format UDZO "$ROOT/dist/StorageSentinel.dmg"
echo "Built $ROOT/dist/StorageSentinel.dmg"
