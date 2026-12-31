# Lino AI assistant connections

Open **AI Assistant** from the editor toolbar while a valid Lino project is open. The project root must contain a valid `project.lino` manifest. The app creates a project-scoped package in `~/Downloads/Lino AI Connections`.

## Claude Desktop — install the .mcpb extension

Choose **Claude Desktop** in Lino's **AI Assistant** panel and create the Claude Desktop package. The downloaded file is named `Lino-Claude-Desktop.mcpb`.

**What is an .mcpb file?** It is a packaged Claude Desktop extension. The `.mcpb` suffix is the correct file extension; keep it unchanged. It is not a ZIP to extract, a browser extension, an app to double-click, or text to paste into a chat.

1. In Lino, open **AI Assistant** and choose **Claude Desktop**. Generate the connection package and note the folder shown by Lino (normally `~/Downloads/Lino AI Connections`).
2. Open **Claude Desktop**. Do not double-click the .mcpb file in Finder.
3. Open **Claude → Settings → Extensions**.
4. Open **Advanced** and click **Install Extension**. Depending on the Claude Desktop release, the install action may be shown directly in the Extensions page.
5. In the file picker, navigate to the Lino AI Connections folder, select `Lino-Claude-Desktop.mcpb`, and confirm.
6. If Claude asks for permission to install or enable the extension, review the prompt and approve it.
7. If Claude asks for the extension's workspace, select the exact Lino game project folder whose top level contains `project.lino`. Do not select only the parent folder containing several projects.
8. Enable the Lino extension in **Settings → Extensions**. Open a new Claude chat and check the tools menu for Lino tools.

**If macOS asks which app should open .mcpb:** cancel the dialog. The file is installed from inside Claude Desktop using **Settings → Extensions → Advanced → Install Extension**. Do not rename the file to .zip or unpack it.

**If Install Extension is missing:** update Claude Desktop to a version that supports desktop extensions, then reopen Settings → Extensions. If the option is still unavailable, the installed Claude Desktop build or account may not expose local extension installation; do not try to import the .mcpb as an MCP JSON config.

## ChatGPT Desktop and Codex — use the MCP ZIP
Choose **ChatGPT / Codex** and generate/download `Lino-ChatGPT-Codex-MCP.zip`. This ZIP is a local MCP server package, not a Claude extension.

1. Extract the ZIP to a permanent folder; do not run the ZIP itself.
2. Read the included README and use `mcp-config.json` for clients that accept JSON MCP server configuration.
3. For Codex, merge the included `config.toml` example into `~/.codex/config.toml`; do not overwrite unrelated settings.
4. Restart or reload the MCP connection and verify that Lino appears in the MCP tool list.

ChatGPT web cannot access an MCP executable or configuration file stored only on your Mac. Local MCP support depends on the desktop client's current MCP settings and version.

## Full Lino app control

The MCP server exposes an `app_control` tool that sends commands to the running SwiftUI Lino app through project-local IPC. It can:
- Inspect the active project, files, scene objects, selected file/object, preview and busy state.
- Create/open projects inside the configured workspace, refresh the explorer, open/create/delete/rename files and create folders.
- Save the active file, create scenes/scripts, edit the game design brief and package the project.
- Select scene objects, add objects and set transforms.
- Start/stop viewport preview and launch a built game executable.
- Start macOS builds and platform exports. Lino runs its native dependency checks and presents the same install/approval prompts used by the UI.
- Open the dashboard, Marketplace, AI Assistant, Build/Export panels, Output console and Inspector, and switch editor tabs.
- Write messages to the Output console.

Keep the Lino app open on the configured project. App commands operate on the selected project and are processed on the app's main thread. Project file paths are checked against the workspace; path traversal and symlink escapes are blocked.

## Live editor control
The native C++ Studio writes a project-local live-session marker and polls a request queue from its main editor loop. The MCP server sends commands through local project IPC and receives responses from that running editor process. Commands execute on the editor's main thread rather than modifying only a scene file.

The `live_studio` tool supports:
- `inspect`: inspect the active in-memory scene, selected object, mesh statistics, animation state and camera.
- `viewport`: read viewport dimensions and camera state.
- `camera`: set the active viewport camera position and target.
- `select`, `create`, `delete`: select and manage primitive scene objects in memory.
- `transform`: set object position, rotation and scale.
- `mesh_edit`: subdivide, extrude, inset, bevel and generate planar UVs on the selected mesh.
- `animation`: add transform keys, seek, play and stop the editor's transform animation timeline.

Keep Lino Studio open on the same project while using these tools. If Studio is closed, live commands fail with a disconnected-session error. File/project tools remain available separately.

## Current limitations
The integration provides broad control of Lino's supported app workflows and editor APIs. It does not inject arbitrary system-wide mouse/keyboard events or access unrelated macOS apps and private system data. The live C++ viewport bridge does not yet provide screenshot streaming, native C/C++ plugin loading, full animation graph authoring or skeletal animation retargeting. The editor transform timeline is separate from the built game runtime.

## Peer-to-peer Marketplace
The Marketplace uses a local IPFS Kubo node; Lino does not require a deployed HTTPS marketplace server or central package host.
1. Install IPFS Kubo on the computer and start the daemon with its default local API at `http://127.0.0.1:5001`.
2. Open Lino Marketplace and select **Reconnect**. Kubo must have internet access and DHT/pubsub enabled.
3. Search sends a query over the `lino-marketplace-v1` IPFS pubsub topic. Online Lino peers respond with package metadata and content identifiers.
4. Publishing adds the ZIP to the local IPFS node, pins it, and announces its CID and SHA-256 hash to peers. Keep the publisher's device online to seed the package.
5. Downloads are fetched by CID from the IPFS network and SHA-256 checked before saving.

Search is peer-based, not a permanent global catalogue: it can find packages advertised by peers currently online and metadata cached by connected peers. A package is downloadable only while at least one peer can provide its IPFS content. This implementation does not have a central moderator; publisher metadata is not an identity proof or a safety review. Only install packages from publishers you trust. The app rejects downloads whose SHA-256 does not match the announcement.

The local Kubo API is restricted in the Lino UI to loopback addresses. No public API endpoint, HTTPS deployment, publisher token or marketplace hosting account is required.

## Package requirement
The selected workspace must contain a valid `project.lino`. The MCP server uses `LUQENGINE_WORKSPACE` to scope file access and blocks path traversal and protected directories.
