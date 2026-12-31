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
