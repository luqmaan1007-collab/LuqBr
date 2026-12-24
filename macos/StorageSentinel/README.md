# Storage Sentinel — Apple Silicon

Native SwiftUI diagnostic app for macOS 13+ / Apple Silicon (arm64).

## What it inspects
- Startup-volume capacity metadata and alternate macOS available-capacity measures.
- APFS volume/container information using read-only `diskutil info` and `diskutil apfs list -plist`.
- User Trash (`~/.Trash`) item count and approximate file sizes.
- Common iCloud Drive / File Provider directory presence as clues for files that reappear.
- Approximate sizes for common user folders and /Applications.
- Findings with severity, explanation, and safe next steps. Exportable text report.

## Data protection
The app is diagnostic-only. It does not delete, move, rename, modify, repair, change permissions, empty Trash, remove APFS snapshots, or execute privileged commands. The user must review any suggested action independently and back up data before using macOS repair utilities.

Folder-size figures are estimates, not a forensic APFS accounting. Hidden items, permissions, package internals, snapshots, shared blocks and cloud placeholders can make totals differ. App bundle sizes alone do not account for all storage.

## Build
On a Mac with Xcode command line tools:
`bash macos/StorageSentinel/scripts/build-dmg.sh`

GitHub Actions builds an arm64 DMG and uploads it as an artifact. The app is ad-hoc signed for testing, not Developer ID signed or notarized; right-click → Open may be required.
