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
- Full Lino desktop app MCP control for project creation/opening, explorer/file/folder operations, scene and script creation, object/transform editing, editor navigation, preview, project packaging, build/export, Marketplace access and Output console messages.
- Live C++ Studio MCP control for active in-memory scene inspection, viewport camera, mesh operations and transform animation timeline control.
- Build and game-process stdout/stderr streamed into the mini Output terminal; the AI can launch a built game and inspect its runtime logs there.
- Build/export dependency checks with user approval prompts for missing CMake, Android SDK/Java, Xcode/iOS tooling and MinGW-w64.
- Peer-to-peer Marketplace client for searching and sharing plugin/asset ZIP packages over IPFS/Kubo without deploying a central HTTPS marketplace service.
- Creator package formats: `.lino` starter project archives, plugin ZIPs (JavaScript, JSON, C and C++) and glTF/GLB asset ZIPs.

## Live MCP behavior and limitations
The native C++ Studio publishes a project-local live-session marker and processes MCP requests on its main editor loop. MCP calls can change the active in-memory scene and editor state. The connection is limited to the selected project and requires Studio to remain open on that project.

The app bridge controls Lino's supported workflows within the configured project. It does not inject arbitrary system-wide input or control unrelated macOS apps. The live C++ viewport bridge does not yet provide screenshot streaming, native C/C++ plugin loading, full animation graph authoring or skeletal retargeting. The mini terminal receives output from builds and launched game processes.

## Peer-to-peer Marketplace behavior and limitations
The Marketplace uses a locally installed IPFS Kubo daemon and its DHT/pubsub network. Lino does not require a central HTTPS server, hosted package storage, publisher token or operator deployment. Search requests and package announcements are exchanged on the `lino-marketplace-v1` pubsub topic. Packages are pinned by publishers and downloaded by CID with SHA-256 verification.

P2P discovery is not a permanent always-available global catalogue. Search depends on online peers or metadata cached by connected peers, and a package requires at least one online seeder. There is no central moderation or verified publisher identity in this initial P2P implementation; install only packages from publishers you trust. The app communicates with the Kubo API only through loopback.

## Important
This build is ad-hoc signed and is not Apple-notarized. macOS may display a Gatekeeper warning when opening it.

## Support
Report issues in the LuqBr repository and include your macOS version and relevant build/crash logs.
