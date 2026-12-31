# Lino for macOS

**Release package:** `Lino.dmg`  
**Platform:** macOS  
**Architecture:** Apple Silicon / architecture produced by the release workflow  
**Version:** [Add version]

## About

Lino is a game-engine development application with a SwiftUI project hub and a separate native C++ Studio editor.

## Installation

1. Download `Lino.dmg` from the GitHub Actions artifact or GitHub Release assets.
2. Open the DMG.
3. Move `Lino.app` into Applications.
4. Open Lino from Applications.

## Included in this build

- Dashboard with a search field that filters saved/recent projects by project name or path.
- Create, open and import project entry points.
- AI Assistant package preparation for Claude Desktop (`.mcpb`) and ChatGPT Desktop / Codex (MCP ZIP).
- Project package format using a `project.lino` manifest.
- Documented creator formats for `.lino` starter project archives, plugin ZIPs (JavaScript, JSON, C and C++) and glTF/GLB asset ZIPs.

## AI connection limitations

The current MCP server is workspace-scoped. It reads and edits project files and the serialized main scene. When C++ Studio is open on the same project, its file watcher reloads scene changes. This is file-backed synchronization, not direct in-memory control of the active editor. Viewport inspection, gizmo manipulation, mesh editing, animation timeline and play/stop APIs are not yet available through MCP. The downloaded packages must not be described as providing unrestricted control of the desktop.

## Creator marketplace status

The package formats and authoring instructions are documented. The global searchable catalogue, publisher authentication, moderation, package hosting and in-app publishing/install workflow are not part of this release. Only packages actually accepted into a deployed public catalogue may be shown as globally published.

## Important

This build is ad-hoc signed and is not Apple-notarized. macOS may display a Gatekeeper warning when opening it.

## Support

Report issues in the LuqBr repository and include your macOS version and the relevant build or crash log.
