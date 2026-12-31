# LuqAI Video Studio

A native macOS video editor with local-first speech transcription and no paid AI API dependency.

## Features
- Import multiple video and audio files.
- Preview media with native AVKit playback.
- Arrange clips in a multi-clip timeline.
- Trim the selected clip with start/end controls.
- Join timeline clips and export MP4 using AVFoundation.
- Generate subtitles with Apple's Speech framework, preferring on-device recognition when supported.
- Export generated subtitles as SRT.
- Native SwiftUI interface.

## Build
Requires macOS 14 or newer and Xcode Command Line Tools.

```bash
cd macos/LuqAIVideoStudio
swift build -c release
```

The GitHub Actions workflow builds an unsigned macOS application and packages it as a DMG. The DMG is an unsigned development build; Gatekeeper may require right-click > Open. No cloud AI API key is required. Speech recognition availability and offline language support depend on macOS and the selected language.
