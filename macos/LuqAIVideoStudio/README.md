# LuqAI Video Studio

Native macOS video editor with local AI assistant and an open-licensed video discovery marketplace.

## Editor
- Import multiple video/audio files, preview, trim, remove and arrange clips.
- Join timeline clips and export MP4 using AVFoundation.
- Generate subtitles with Apple Speech and export SRT.

## Local AI assistant
Install Ollama, then run `ollama pull qwen2.5:3b` and `ollama serve`. Open AI Assistant and connect to http://127.0.0.1:11434. The local model can control playback, import, trim, remove, transcribe and export. No paid hosted AI API is used; local inference uses your Mac's resources.

## Open footage marketplace
Searches Wikimedia Commons for videos whose metadata labels them CC0, CC BY or public domain. The result shows source, creator and license label. Open the source page to verify exact terms and attribution obligations before publishing. 4K footage is generally at least 3840 pixels wide; search results may include lower resolutions and are not guaranteed to be slow motion.

## Build
Requires macOS 14+, Swift 5.9+ and Xcode Command Line Tools. The workflow packages an unsigned development DMG; distribution requires Developer ID signing and notarization.
