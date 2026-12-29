# Claude integration for Lino

The Claude Code plugin bundle is in ClaudePlugin and is packaged by GitHub Actions as Lino-Claude-Plugin.zip.

To install the local plugin, extract the archive and launch Claude Code with the plugin directory:

```sh
claude --plugin-dir /absolute/path/to/ClaudePlugin
```

Connect the engine MCP server with the installer:

```sh
bash /absolute/path/to/ClaudePlugin/install.sh /absolute/path/to/LuqBr
```

The installer builds the Lino MCP server and registers it with LUQENGINE_WORKSPACE set to the engine repository root. This lets Claude inspect and edit engine source, scenes, runtime code, shaders, workflows and documentation within that repository. For game-only work, point LUQENGINE_WORKSPACE at the game project instead.

The MCP server is workspace-scoped and does not provide unrestricted access to the computer. Its process execution remains allowlisted. Restart or reload Claude Code after connecting.

The plugin includes project creation and model authoring commands and the Lino Engine skill. Lino supports C++20/CMake and C#/.NET source workflows. The editor's source pane is a lightweight text editor, not a complete IDE with debugger or language-server integration.
