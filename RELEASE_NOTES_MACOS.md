# Lino for macOS

**Release package:** `Lino.dmg`  
**Platform:** macOS  
**Architecture:** Apple Silicon / architecture produced by the release workflow  
**Version:** [Add version]

## About

Lino is a game-engine development application that brings the Lino editor and its
bundled engine components together in one macOS app.

## Installation

1. Download `Lino.dmg` from the GitHub Release assets.
2. Open the DMG.
3. Move `Lino.app` into Applications.
4. Open Lino from Applications.

## Important

This build is ad-hoc signed and is not Apple-notarized. macOS may display a
Gatekeeper warning when opening it. This release does not claim Apple notarization.

## Release notes

- One macOS app bundle: `Lino.app`.
- The C++ Studio component is packaged inside the app bundle.
- The GitHub Actions release artifact is the DMG installer.

## Support

Report issues in the LuqBr repository and include your macOS version and the
relevant build or crash log.


## AI Assistant package centre

The macOS editor now includes an AI Assistant entry that creates a project-scoped Claude Desktop MCP Bundle (`.mcpb`) or a ChatGPT Desktop / Codex MCP ZIP using the MCP executable bundled inside `Lino.app`. The generated packages include setup instructions and use the selected project's `project.lino` folder. Claude's current Desktop Extension format is `.mcpb`; `.dxt` is the older suffix.

The current MCP tools remain workspace-scoped file and project tools. Native live control of the separate C++ Studio process, in-memory scene editing and viewport/playback APIs are not yet implemented. The global creator marketplace and publishing backend are also not included in this build. See `macos/LuqEngine/CREATOR_PACKAGES.md` and `macos/LuqEngine/Integrations/AI_ASSISTANT.md`.
