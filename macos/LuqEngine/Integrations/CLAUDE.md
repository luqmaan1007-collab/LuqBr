# Claude Desktop integration

Build the MCP executable:

```sh
cd macos/LuqEngine
swift build -c release
```

Add this server to Claude Desktop's MCP configuration, replacing both paths with absolute paths on your Mac:

```json
{
  "mcpServers": {
    "luqengine": {
      "command": "/absolute/path/to/LuqBr/macos/LuqEngine/.build/release/luqengine-mcp",
      "args": [],
      "cwd": "/absolute/path/to/your/game-project"
    }
  }
}
```

Restart Claude Desktop after saving. Available tools: `create_scene`, `create_cloth_config`, `inspect_project`.
