# Storage Sentinel (Apple Silicon)

A native SwiftUI macOS utility for read-only storage and Trash diagnostics.

## What it does
- Reads startup-volume total and available capacity using Foundation volume resource values.
- Shows the macOS important-usage estimate when available.
- Measures app bundle sizes in `/Applications` and `~/Applications`.
- Counts visible items in the current user's `~/.Trash`.
- Provides shortcuts to Storage Settings, Trash, and Full Disk Access settings.

## Safety guarantees
This version does **not** delete, move, empty, repair, or rewrite any files. It does not run shell commands, request administrator privileges, or request Full Disk Access automatically. It does not inspect other users' Trash or external-volume Trash.

App bundle sizes are not total application data: shared containers, caches, documents, APFS snapshots, local backups and macOS system data may be stored elsewhere. The app deliberately does not claim that adding app bundle sizes should equal used disk space.

## Build locally
Requires macOS 13+ and Xcode command-line tools:

```sh
cd macos/StorageSentinel
swift build -c release
```

## DMG
GitHub Actions workflow `.github/workflows/macos-storage-sentinel.yml` builds an arm64 app bundle and uploads a DMG artifact. The app is ad-hoc signed, not Developer ID notarized; Gatekeeper may require the user to approve opening it.
