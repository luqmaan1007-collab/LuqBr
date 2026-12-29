#!/usr/bin/env python3
import plistlib
import re
from pathlib import Path

plist_path = Path("ios/Runner/Info.plist")
with plist_path.open("rb") as handle:
    info = plistlib.load(handle)
info["CFBundleDisplayName"] = "Sino Bot"
info["CFBundleURLTypes"] = [{
    "CFBundleTypeRole": "Editor",
    "CFBundleURLSchemes": ["com.luqbr.sinobot"],
}]
with plist_path.open("wb") as handle:
    plistlib.dump(info, handle, sort_keys=False)

gradle_path = Path("android/app/build.gradle.kts")
gradle = gradle_path.read_text()
if 'manifestPlaceholders["appAuthRedirectScheme"]' not in gradle:
    match = re.search(r"defaultConfig\\s*\\{", gradle)
    if not match:
        raise SystemExit("Could not locate Android defaultConfig block")
    pos = match.end()
    gradle = gradle[:pos] + '\\n        manifestPlaceholders["appAuthRedirectScheme"] = "com.luqbr.sinobot"' + gradle[pos:]
gradle_path.write_text(gradle)

manifest_path = Path("android/app/src/main/AndroidManifest.xml")
manifest = manifest_path.read_text()
manifest = re.sub(r'android:label="[^"]+"', 'android:label="Sino Bot"', manifest, count=1)
manifest_path.write_text(manifest)
