# Lino for Windows

**Release package:** `Lino.exe`  
**Platform:** Windows x64  
**Version:** [Add version]

## Installation and first launch
1. Download `Lino.exe` from the GitHub Release assets.
2. Run `Lino.exe`.
3. On first launch, Lino extracts its embedded components into the user's Local AppData folder and starts Lino Studio.

## Included in this build
- Native Lino Studio editor and player components.
- Project format based on a required `project.lino` manifest.
- Creator package formats for `.lino` starter archives, ZIP plugins with JavaScript/JSON/C/C++ source, and glTF/GLB asset ZIPs.
- Marketplace API source for global plugin and asset catalogue deployment.

## AI integration status
The native live Studio MCP bridge is implemented in the shared C++ editor and Swift MCP server source. The packaged desktop AI setup flow and Marketplace UI currently ship through the macOS SwiftUI application. A native Windows AI setup UI/package flow has not yet been added.

## Marketplace deployment requirement
The Marketplace API must be deployed as an HTTPS service with persistent storage, publisher tokens and a moderator token. Public search and downloads expose only approved packages. The Windows editor does not yet include the Marketplace client UI.

## Important
This is a Windows x64 build. Windows SmartScreen may display a warning if the executable is not signed with a trusted code-signing certificate.

## Support
Report issues in the LuqBr repository and include your Windows version and relevant build log.
