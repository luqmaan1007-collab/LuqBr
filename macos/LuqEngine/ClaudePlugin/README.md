# Lino Claude Plugin

This Claude Code plugin provides Lino engine guidance and commands. Install the plugin directory through Claude Code's plugin system, then connect the Lino MCP server from the repository's `macos/LuqEngine/.build/release/luqengine-mcp` executable.

The MCP workspace should point at the Lino repository when developing the engine, or at an individual game project when building a game. The server is intentionally workspace-scoped; it does not grant unrestricted access to the user's entire computer.

Build the MCP server with Swift 5.9 or later:

```sh
cd macos/LuqEngine
swift build -c release
```

Add the MCP server to Claude Code:

```sh
claude mcp add --transport stdio lino --env LUQENGINE_WORKSPACE=/absolute/path/to/LuqBr /absolute/path/to/LuqBr/macos/LuqEngine/.build/release/luqengine-mcp
```

Restart Claude Code or reload its MCP connections. The engine tool server exposes project inspection, scene and cloth creation, file read/write/patch, game scaffolding, and allowlisted build/test tasks.

Lino projects contain a root `project.lino` JSON package manifest with package identifier, version, engine and entry scene. The editor supports C++20/CMake and C#/.NET source projects. Use the plugin skill for project conventions and safe build workflows.
