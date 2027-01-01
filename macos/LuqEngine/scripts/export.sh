#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PATH="/opt/homebrew/bin:/usr/local/bin:/opt/local/bin:$PATH"
export PATH
TARGET="${1:-help}"
PROJECT="${2:-}"
OUT="${3:-$ROOT/dist}"
mkdir -p "$OUT"
need_project() {
  if [[ -z "$PROJECT" || ! -d "$PROJECT" || ! -f "$PROJECT/project.lino" ]]; then
    echo "Select a valid Lino project containing project.lino." >&2
    exit 2
  fi
}
case "$TARGET" in
  macosGame)
    need_project
    command -v cmake >/dev/null || { echo "Mac game export requires CMake." >&2; exit 2; }
    [[ -f "$PROJECT/CMakeLists.txt" ]] || { echo "Mac game export requires a CMakeLists.txt game project. The editor app is never substituted for the game." >&2; exit 2; }
    NAME="${LINO_OUTPUT_NAME:-$(basename "$PROJECT")}"
    NAME="$(printf '%s' "$NAME" | tr -cd '[:alnum:] _-')"
    [[ -n "$NAME" ]] || NAME="LinoGame"
    BUILD="$OUT/.$NAME-build"
    APP="$OUT/$NAME.app"
    cmake -S "$PROJECT" -B "$BUILD" -DCMAKE_BUILD_TYPE=Release
    cmake --build "$BUILD" --config Release --parallel
    BIN="$(find "$BUILD" -type f -perm -111 ! -path '*/CMakeFiles/*' ! -name '*.dylib' ! -name '*.a' -print | head -n 1)"
    [[ -n "$BIN" ]] || { echo "CMake finished but no game executable was found." >&2; exit 1; }
    rm -rf "$APP"
    mkdir -p "$APP/Contents/MacOS"
    cp "$BIN" "$APP/Contents/MacOS/$NAME"
    cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>$NAME</string>
<key>CFBundleDisplayName</key><string>$NAME</string>
<key>CFBundleIdentifier</key><string>com.lino.games.$(printf '%s' "$NAME" | tr '[:upper:] ' '[:lower:]-')</string>
<key>CFBundleExecutable</key><string>$NAME</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
PLIST
    chmod +x "$APP/Contents/MacOS/$NAME"
    codesign --force --deep --sign - --timestamp=none "$APP"
    echo "Created standalone game app: $APP"
    ;;
  roblox)
    need_project
    command -v rojo >/dev/null || { echo "Roblox export requires Rojo. Install with: brew install rojo" >&2; exit 2; }
    [[ -f "$PROJECT/default.project.json" ]] || { echo "Roblox export requires default.project.json. Create a Roblox Luau project in Lino first." >&2; exit 2; }
    NAME="${LINO_OUTPUT_NAME:-$(basename "$PROJECT")}"
    NAME="$(printf '%s' "$NAME" | tr -cd '[:alnum:] _-')"
    [[ -n "$NAME" ]] || NAME="RobloxGame"
    rojo build "$PROJECT/default.project.json" --output "$OUT/$NAME.rbxl"
    [[ -s "$OUT/$NAME.rbxl" ]] || { echo "Rojo did not produce the binary Roblox place." >&2; exit 1; }
    echo "Created binary Roblox place: $OUT/$NAME.rbxl"
    ;;
  dmg)
    APP="$(printenv LINO_APP_PATH || printenv LUQENGINE_APP_PATH || true)"
    if [[ -z "$APP" || ! -d "$APP" ]]; then
      bash "$ROOT/scripts/build-macos.sh"
      APP="$ROOT/dist/Lino.app"
    fi
    command -v hdiutil >/dev/null || { echo "DMG export requires macOS." >&2; exit 2; }
    PACKAGE="$OUT/Lino-DMG-Contents"
    rm -rf "$PACKAGE"
    mkdir -p "$PACKAGE"
    cp -R "$APP" "$PACKAGE/Lino.app"
    hdiutil create -volname "Lino" -srcfolder "$PACKAGE" -ov -format UDZO "$OUT/Lino.dmg"
    rm -rf "$PACKAGE"
    echo "Created $OUT/Lino.dmg"
    ;;
  apk)
    need_project
    [[ -x "$PROJECT/gradlew" ]] || { echo "APK export requires an Android Gradle project with gradlew." >&2; exit 2; }
    (cd "$PROJECT" && ./gradlew --no-daemon assembleDebug)
    APK="$(find "$PROJECT" -path '*/build/outputs/apk/debug/*.apk' -print -quit)"
    [[ -n "$APK" ]] || { echo "Gradle completed but no debug APK was produced." >&2; exit 1; }
    NAME="${LINO_OUTPUT_NAME:-LinoGame}"
    cp "$APK" "$OUT/$NAME.apk"
    echo "Created $OUT/$NAME.apk"
    ;;
  ipa)
    need_project
    XCODE_PROJECT="$(find "$PROJECT" -maxdepth 3 \( -name '*.xcworkspace' -o -name '*.xcodeproj' \) -print -quit)"
    [[ -n "$XCODE_PROJECT" ]] || { echo "IPA export requires an .xcodeproj or .xcworkspace." >&2; exit 2; }
    : "${LINO_TEAM_ID:?Enter your Apple Developer Team ID in Lino's IPA signing settings.}"
    : "${LINO_SIGNING_IDENTITY:?Enter your Apple signing identity in Lino's IPA signing settings.}"
    : "${LINO_EXPORT_OPTIONS_PLIST:?Choose an Xcode ExportOptions.plist.}"
    NAME="$(basename "$XCODE_PROJECT")"
    SCHEME="$(printf '%s' "$NAME" | sed 's/\.[^.]*$//')"
    if [[ "$XCODE_PROJECT" == *.xcworkspace ]]; then
      XCODE_ARGS=(-workspace "$XCODE_PROJECT")
    else
      XCODE_ARGS=(-project "$XCODE_PROJECT")
    fi
    xcodebuild "${XCODE_ARGS[@]}" -scheme "$SCHEME" -configuration Release -destination 'generic/platform=iOS' -archivePath "$OUT/$SCHEME.xcarchive" DEVELOPMENT_TEAM="$LINO_TEAM_ID" CODE_SIGN_IDENTITY="$LINO_SIGNING_IDENTITY" -allowProvisioningUpdates archive
    xcodebuild -exportArchive -archivePath "$OUT/$SCHEME.xcarchive" -exportPath "$OUT/ipa" -exportOptionsPlist "$LINO_EXPORT_OPTIONS_PLIST" -allowProvisioningUpdates
    IPA="$(find "$OUT/ipa" -name '*.ipa' -print -quit)"
    [[ -n "$IPA" ]] || { echo "Xcode did not produce an IPA." >&2; exit 1; }
    NAME="${LINO_OUTPUT_NAME:-LinoGame}"
    cp "$IPA" "$OUT/$NAME.ipa"
    echo "Created $OUT/$NAME.ipa"
    ;;
  exe)
    need_project
    command -v cmake >/dev/null || { echo "CMake was not found. Install it with: brew install cmake (macOS) or install CMake from cmake.org on Windows." >&2; exit 2; }
    if [[ "$(uname -s)" == "MINGW"* || "$(uname -s)" == "MSYS"* || "$(uname -s)" == "CYGWIN"* ]]; then
      cmake -S "$PROJECT" -B "$OUT/windows-build" -A x64 -DCMAKE_BUILD_TYPE=Release
    elif command -v x86_64-w64-mingw32-g++ >/dev/null && command -v x86_64-w64-mingw32-gcc >/dev/null; then
      cmake -S "$PROJECT" -B "$OUT/windows-build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_C_COMPILER=x86_64-w64-mingw32-gcc -DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-g++
    elif command -v brew >/dev/null && command -v x86_64-w64-mingw32-g++ >/dev/null; then
      cmake -S "$PROJECT" -B "$OUT/windows-build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_C_COMPILER=x86_64-w64-mingw32-gcc -DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-g++
    else
      echo "Windows EXE export requires a Windows build host or Homebrew to install the cross-compiler automatically." >&2
      exit 2
    fi
    cmake --build "$OUT/windows-build" --config Release --parallel
    EXE="$(find "$OUT/windows-build" -type f -name '*.exe' -print -quit)"
    [[ -n "$EXE" ]] || { echo "Build finished but no Windows executable target was produced. Add an executable target to CMakeLists.txt." >&2; exit 1; }
    NAME="${LINO_OUTPUT_NAME:-LinoGame}"
    cp "$EXE" "$OUT/$NAME.exe"
    echo "Created $OUT/$NAME.exe"
    ;;
  help|-h|--help)
    echo "Lino export targets: macosGame, roblox, apk, ipa, exe"
    ;;
  *)
    echo "Unknown export target: $TARGET" >&2
    exit 2
    ;;
esac
