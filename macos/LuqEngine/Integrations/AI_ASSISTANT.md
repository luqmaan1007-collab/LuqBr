# Lino AI assistant connections

Open **AI Assistant** from the editor toolbar while a valid Lino project is open. The project root must contain a valid `project.lino` manifest. The app creates a project-scoped package in `~/Downloads/Lino AI Connections`.

## Claude Desktop
Choose **Claude Desktop** and download `Lino-Claude-Desktop.mcpb`.
1. Open the downloaded MCP bundle with Claude Desktop.
2. Install the Lino Studio extension.
3. Set its project directory to the folder containing `project.lino`.
4. Enable the Lino connector and verify that the tools appear in Claude.

## ChatGPT Desktop and Codex
Choose **ChatGPT / Codex** and download `Lino-ChatGPT-Codex-MCP.zip`.
1. Extract the ZIP to a permanent folder.
2. Follow the included README and use `mcp-config.json` for the local server configuration.
3. For Codex, merge the included `config.toml` example into `~/.codex/config.toml`; do not overwrite unrelated settings.
4. Restart the MCP connection and verify that Lino appears in the MCP tool list.

ChatGPT web does not read local Codex configuration files. Local MCP support depends on the desktop client's current MCP settings and version.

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
This is a first live editor API, not unrestricted desktop control. It does not provide viewport screenshots/streaming, arbitrary mouse/keyboard injection, native C/C++ plugin loading, animation graph authoring, skeletal animation retargeting commands or a separate playable game-runtime control API. Animation play/stop refers to the editor's transform timeline, not a game runtime.

## Marketplace
Lino includes a Marketplace client for searching published plugin and asset packages and submitting ZIPs for moderation. It requires a deployed Lino Marketplace HTTPS endpoint. Enter the endpoint in the Marketplace window. Publishing additionally requires a publisher bearer token provisioned by the marketplace operator.

The repository includes a Node.js service and Dockerfile in `Marketplace/`. Deploy it with persistent storage, HTTPS, publisher tokens and a moderator token. Uploads enter `pending_review`; only approved packages are returned by public search and downloads. The service is not automatically deployed by a GitHub Actions build.

## Package requirement
The selected workspace must contain a valid `project.lino`. The MCP server uses `LUQENGINE_WORKSPACE` to scope file access and blocks path traversal and protected directories.
