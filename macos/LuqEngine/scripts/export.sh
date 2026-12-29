#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="$1"
if [[ -z "$TARGET" ]]; then TARGET=help; fi
PROJECT=""
if [[ $# -ge 2 ]]; then PROJECT="$2"; fi
OUT="$ROOT/dist"
if [[ $# -ge 3 && -n "$3" ]]; then OUT="$3"; fi
mkdir -p "$OUT"
need_project() {
  if [[ -z "$PROJECT" || ! -d "$PROJECT" ]]; then
    echo "Choose a valid game project in LuqEngine before exporting '$TARGET'." >&2
    exit 2
  fi
}
case "$TARGET" in
  dmg)
    APP="$(printenv LUQENGINE_APP_PATH || true)"
    if [[ -z "$APP" || ! -d "$APP" ]]; then
      if [[ -d "$ROOT/dist/LuqEngine.app" ]]; then
        APP="$ROOT/dist/LuqEngine.app"
      elif [[ -f "$ROOT/Package.swift" ]]; then
        bash "$ROOT/scripts/build-macos.sh"
        APP="$ROOT/dist/LuqEngine.app"
      else
        echo "The running LuqEngine app bundle could not be located." >&2
        exit 2
      fi
    fi
    hdiutil create -volname "LuqEngine" -srcfolder "$APP" -ov -format UDZO "$OUT/LuqEngine.dmg"
    echo "Created $OUT/LuqEngine.dmg"
    ;;
  apk)
    need_project
    [[ -x "$PROJECT/gradlew" ]] || { echo "The selected project needs an executable Gradle wrapper (gradlew)." >&2; exit 2; }
    (cd "$PROJECT" && ./gradlew --no-daemon assembleRelease)
    find "$PROJECT" -path '*/build/outputs/apk/release/*.apk' -exec cp {} "$OUT/" \;
    compgen -G "$OUT/*.apk" >/dev/null || { echo "Gradle completed but no release APK was found." >&2; exit 1; }
    ;;
  ipa)
    need_project
    XCODE_PROJECT="$(find "$PROJECT" -maxdepth 3 \( -name '*.xcworkspace' -o -name '*.xcodeproj' \) -print -quit)"
    [[ -n "$XCODE_PROJECT" ]] || { echo "The selected project needs an .xcodeproj or .xcworkspace." >&2; exit 2; }
    NAME="$(basename "$XCODE_PROJECT")"
    SCHEME="$(printf '%s' "$NAME" | sed 's/\.[^.]*$//')"
    xcodebuild -project "$XCODE_PROJECT" -scheme "$SCHEME" -configuration Release -destination 'generic/platform=iOS' -archivePath "$OUT/$SCHEME.xcarchive" archive
    xcodebuild -exportArchive -archivePath "$OUT/$SCHEME.xcarchive" -exportPath "$OUT/ipa" -exportOptionsPlist "$PROJECT/ExportOptions.plist"
    ;;
  exe)
    need_project
    cmake -S "$PROJECT" -B "$OUT/windows-build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Windows
    cmake --build "$OUT/windows-build" --config Release
    echo "Validate and sign the Windows executable on Windows."
    ;;
  help|-h|--help)
    echo "Export targets: dmg, apk, ipa, exe. Select targets and output folders in LuqEngine."
    ;;
  *)
    echo "Unknown export target: $TARGET" >&2
    exit 2
    ;;
esac
