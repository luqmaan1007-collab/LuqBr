#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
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
  dmg)
    APP="$(printenv LINO_APP_PATH || printenv LUQENGINE_APP_PATH || true)"
    if [[ -z "$APP" || ! -d "$APP" ]]; then
      bash "$ROOT/scripts/build-macos.sh"
      APP="$ROOT/dist/Lino.app"
    fi
    command -v hdiutil >/dev/null || { echo "DMG export requires macOS." >&2; exit 2; }
    STUDIO="$ROOT/dist/LinoStudio.app"
    if [[ ! -d "$STUDIO" ]]; then
      cmake -S "$ROOT/Studio" -B "$ROOT/.studio-build" -DCMAKE_BUILD_TYPE=Release
      cmake --build "$ROOT/.studio-build" --config Release --parallel
      mkdir -p "$STUDIO/Contents/MacOS"
      cp "$ROOT/.studio-build/LinoStudio" "$STUDIO/Contents/MacOS/LinoStudio"
      chmod +x "$STUDIO/Contents/MacOS/LinoStudio"
    fi
    PACKAGE="$OUT/Lino-DMG-Contents"
    rm -rf "$PACKAGE"
    mkdir -p "$PACKAGE"
    cp -R "$APP" "$PACKAGE/Lino.app"
    cp -R "$STUDIO" "$PACKAGE/Lino Studio.app"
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
    cp "$APK" "$OUT/LinoGame.apk"
    echo "Created $OUT/LinoGame.apk"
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
    cp "$IPA" "$OUT/LinoGame.ipa"
    echo "Created $OUT/LinoGame.ipa"
    ;;
  exe)
    need_project
    if [[ "$(uname -s)" == "MINGW"* || "$(uname -s)" == "MSYS"* || "$(uname -s)" == "CYGWIN"* ]]; then
      cmake -S "$PROJECT" -B "$OUT/windows-build" -A x64 -DCMAKE_BUILD_TYPE=Release
    elif command -v x86_64-w64-mingw32-g++ >/dev/null && command -v x86_64-w64-mingw32-gcc >/dev/null; then
      cmake -S "$PROJECT" -B "$OUT/windows-build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_C_COMPILER=x86_64-w64-mingw32-gcc -DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-g++
    elif command -v brew >/dev/null; then
      brew list mingw-w64 >/dev/null 2>&1 || brew install mingw-w64
      command -v x86_64-w64-mingw32-g++ >/dev/null || { echo "Homebrew did not install the MinGW compiler." >&2; exit 2; }
      cmake -S "$PROJECT" -B "$OUT/windows-build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_C_COMPILER=x86_64-w64-mingw32-gcc -DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-g++
    else
      echo "Windows EXE export requires a Windows build host or Homebrew to install the cross-compiler automatically." >&2
      exit 2
    fi
    cmake --build "$OUT/windows-build" --config Release --parallel
    EXE="$(find "$OUT/windows-build" -type f -name '*.exe' -print -quit)"
    [[ -n "$EXE" ]] || { echo "Build finished but no Windows executable target was produced. Add an executable target to CMakeLists.txt." >&2; exit 1; }
    cp "$EXE" "$OUT/LinoGame.exe"
    echo "Created $OUT/LinoGame.exe"
    ;;
  help|-h|--help)
    echo "Lino export targets: dmg, apk, ipa, exe"
    ;;
  *)
    echo "Unknown export target: $TARGET" >&2
    exit 2
    ;;
esac
