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

## What the current MCP integration can do

The MCP server is limited to the configured project folder. It can inspect project files, read/write/patch text files, read/create/update/delete objects in `Scenes/Main.luqscene`, create cloth configuration files, scaffold projects and run an allowlisted set of build/test tasks. When the separate C++ Studio is open on the same project, its file watcher reloads serialized scene changes.

## What it cannot do yet

This is not yet a Roblox-style live editor integration. It does not expose a native in-memory API for direct viewport inspection, gizmo manipulation, mesh editing, animation timeline, runtime play/stop or live console control. It does not grant unrestricted access to the computer. Do not claim these features are available until the Studio-side API and MCP tools have been implemented and tested.

## Package requirement

The selected workspace must contain a valid `project.lino`. The MCP server uses `LUQENGINE_WORKSPACE` to scope file access and blocks path traversal and protected directories.
