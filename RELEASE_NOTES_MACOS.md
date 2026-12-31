# Lino for macOS

**Release package:** `Lino.dmg`  
**Platform:** macOS  
**Architecture:** Apple Silicon / architecture produced by the release workflow  
**Version:** [Add version]

## About
Lino is a game-engine development application with a SwiftUI project hub and a native C++ Studio editor.

## Installation
1. Download `Lino.dmg` from the GitHub Actions artifact or GitHub Release assets.
2. Open the DMG.
3. Move `Lino.app` into Applications.
4. Open Lino from Applications.

## Included in this build
- Dashboard with project search and saved/recent project opening.
- AI Assistant package preparation for Claude Desktop (`.mcpb`) and ChatGPT Desktop / Codex (MCP ZIP).
- A live Studio MCP bridge for active scene inspection, object selection/creation/deletion, transforms, viewport camera, mesh operations and transform animation timeline control.
- Marketplace client UI for searching public plugin/asset packages and submitting packages for moderation, when connected to a deployed Marketplace HTTPS service.
- Creator package formats: `.lino` starter project archives, plugin ZIPs (JavaScript, JSON, C and C++) and glTF/GLB asset ZIPs.

## Live MCP behavior and limitations
The native C++ Studio publishes a project-local live-session marker and processes MCP requests on its main editor loop. MCP calls can change the active in-memory scene and editor state. The connection is limited to the selected project and requires Studio to remain open on that project.

The current bridge does not provide viewport screenshot streaming, arbitrary desktop input, native C/C++ plugin loading, full animation graph authoring, skeletal retargeting tools or separate game-runtime control. Animation play/stop controls the editor transform timeline.

## Marketplace deployment requirement
The Marketplace client requires a running HTTPS service URL and publisher token for uploads. This repository includes the Marketplace Node.js API and Dockerfile, but the service must be deployed and configured by the operator. Public search shows only moderator-approved packages. A source commit or local ZIP does not itself publish packages globally.

## Important
This build is ad-hoc signed and is not Apple-notarized. macOS may display a Gatekeeper warning when opening it.

## Support
Report issues in the LuqBr repository and include your macOS version and relevant build/crash logs.
