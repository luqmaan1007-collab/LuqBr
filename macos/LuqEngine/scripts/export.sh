#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${1:-help}"
PROJECT="${2:-}"
OUT="${3:-$ROOT/dist}"
mkdir -p "$OUT"

usage() {
  cat <<'HELP'
LuqEngine export targets

  ./scripts/export.sh dmg
  ./scripts/export.sh apk /path/to/android-game-project
  ./scripts/export.sh ipa /path/to/ios-xcode-project
  ./scripts/export.sh exe /path/to/windows-cmake-project

DMG packages the native LuqEngine macOS editor.
APK expects an Android Gradle game project with gradlew.
IPA expects an Xcode project/workspace and an installed signing identity/profile.
EXE expects a CMake project with a Windows-capable C++ runtime. A macOS cross compiler
such as MinGW may create an unsigned Windows executable; final validation should run on Windows.
This Swift/Metal editor target is macOS-only today. These exporters do not magically
translate its Swift renderer into Android, iOS or Windows binaries.
HELP
}
need_project() {
  if [[ -z "$PROJECT" || ! -d "$PROJECT" ]]; then
    echo "A valid project directory is required for target '$TARGET'." >&2
    usage
    exit 2
  fi
}

case "$TARGET" in
  dmg)
    bash "$ROOT/scripts/build-macos.sh"
    if ! command -v hdiutil >/dev/null 2>&1; then echo "hdiutil is required to create a DMG" >&2; exit 1; fi
    hdiutil create -volname "LuqEngine" -srcfolder "$ROOT/dist/LuqEngine.app" -ov -format UDZO "$OUT/LuqEngine.dmg"
    echo "Created $OUT/LuqEngine.dmg"
    ;;
  apk)
    need_project
    [[ -x "$PROJECT/gradlew" ]] || { echo "Expected executable gradlew in $PROJECT" >&2; exit 2; }
    (cd "$PROJECT" && ./gradlew --no-daemon assembleRelease)
    mkdir -p "$OUT"
    find "$PROJECT" -path '*/build/outputs/apk/release/*.apk' -exec cp {} "$OUT/" \;
    compgen -G "$OUT/*.apk" >/dev/null || { echo "Gradle completed but no release APK was found." >&2; exit 1; }
    ;;
  ipa)
    need_project
    XCODE_PROJECT="$(find "$PROJECT" -maxdepth 3 \( -name '*.xcworkspace' -o -name '*.xcodeproj' \) -print -quit)"
    [[ -n "$XCODE_PROJECT" ]] || { echo "Expected an .xcodeproj or .xcworkspace in $PROJECT" >&2; exit 2; }
    NAME="$(basename "$XCODE_PROJECT")"
    SCHEME="${NAME%.*}"
    xcodebuild -project "$XCODE_PROJECT" -scheme "$SCHEME" -configuration Release -destination 'generic/platform=iOS' -archivePath "$OUT/$SCHEME.xcarchive" archive
    xcodebuild -exportArchive -archivePath "$OUT/$SCHEME.xcarchive" -exportPath "$OUT/ipa" -exportOptionsPlist "$PROJECT/ExportOptions.plist"
    ;;
  exe)
    need_project
    command -v cmake >/dev/null 2>&1 || { echo "CMake is required." >&2; exit 2; }
    cmake -S "$PROJECT" -B "$OUT/windows-build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Windows
    cmake --build "$OUT/windows-build" --config Release
    echo "Windows build completed. Run final validation and signing on Windows."
    ;;
  help|-h|--help) usage ;;
  *) echo "Unknown export target: $TARGET" >&2; usage; exit 2 ;;
esac
