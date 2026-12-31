# Lino AI Assistant connections

The Lino editor's AI Assistant creates connection packages for the selected project. The MCP executable is included in the macOS app bundle at `Contents/Resources/Engine/bin/luqengine-mcp`.

## Claude Desktop

Choose Claude Desktop in Lino's AI Assistant and download `Lino-Claude-Desktop.mcpb`. Claude Desktop Extensions are now distributed as MCP Bundles (`.mcpb`); the older `.dxt` suffix has been superseded.

1. Open the downloaded `.mcpb` with Claude Desktop.
2. Install the Lino Studio extension.
3. Set the project directory to the folder containing `project.lino`.
4. Check the Lino connection under Claude's connectors.

## ChatGPT Desktop and Codex

Choose ChatGPT / Codex and download `Lino-ChatGPT-Codex-MCP.zip`.

1. Extract the ZIP to a permanent folder.
2. In ChatGPT Desktop, open Settings → MCP servers → Add server and add the included local STDIO server.
3. Use the included `mcp-config.json` as a reference for the executable and project paths.
4. For Codex, merge the included `config.toml` section into `~/.codex/config.toml`.
5. Restart the MCP connection and verify that Lino appears in the MCP server list.

ChatGPT Desktop and Codex share the Codex MCP configuration. ChatGPT web does not read local Codex configuration files.

## Current tool scope

The current MCP server provides workspace-scoped project inspection, file read/write/patch, active-scene read/create/update/delete, cloth configuration creation, game scaffolding and allowlisted build/test tasks. The C++ Studio receives live main-scene changes through a file watcher and reloads the serialized scene into its active viewport. This is file-backed synchronization, not direct in-memory control of gizmos, mesh editing, animation timeline or play/stop. Do not describe those unavailable controls as finished.

## Project requirement

The selected folder must contain a valid root `project.lino`. The MCP server is launched with `LUQENGINE_WORKSPACE` set to that project folder. Access is limited to the configured workspace and the server's allowlisted operations.
