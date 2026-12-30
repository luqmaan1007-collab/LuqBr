# ChatGPT integration for Lino

Lino provides a local Model Context Protocol (MCP) server. It lets a compatible ChatGPT client work on the selected game project by calling tools exposed by the Lino server.

## Build the MCP server

```sh
cd macos/LuqEngine
swift build -c release
```

The executable is `.build/release/luqengine-mcp`.

## MCP configuration

Replace the executable path and project path with absolute paths on your Mac:

```json
{
  "mcpServers": {
    "lino": {
      "command": "/absolute/path/to/LuqBr/macos/LuqEngine/.build/release/luqengine-mcp",
      "args": [],
      "env": {
        "LUQENGINE_WORKSPACE": "/absolute/path/to/MyGame"
      }
    }
  }
}
```

Add this server using the MCP / developer integration settings of a ChatGPT client that supports local MCP servers. Availability depends on the ChatGPT plan, client and workspace policy. If your ChatGPT client does not support local MCP servers, use a supported remote MCP host or the Lino editor's AI setup instructions.

## Tools

The server exposes:
- `inspect_project`: list project files.
- `read_file`: read a UTF-8 file.
- `write_file`: create or replace a UTF-8 file.
- `apply_patch`: replace one exact text occurrence.
- `create_scene`: create a Lino scene descriptor.
- `create_cloth_config`: create a cloth configuration.
- `create_game_project`: scaffold a new Lino project.
- `run_task`: run allowlisted CMake, Swift or Godot validation tasks.

The server can create and edit multiple files under the configured workspace. Build and test tasks are restricted to an allowlist; it does not accept arbitrary shell commands.

## Workspace scope and safety

Set `LUQENGINE_WORKSPACE` to the project folder for normal game development. This allows the assistant to manage the complete game project, including its source, scenes, assets metadata and configuration. It does not grant unrestricted control of the macOS desktop, other user files, credentials or arbitrary applications. Keep the workspace private and do not expose the MCP process to the public internet without authentication and authorization.

## Preview

The MCP server can edit project files and run supported build/validation tasks. It cannot currently click the Lino GUI, operate the SceneKit viewport or guarantee that arbitrary native gameplay code executes inside Preview. After AI edits, open the project in Lino and use Preview to test the scene controls.
