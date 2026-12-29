# Claude Desktop integration

Build the MCP executable:

\`\`\`sh
cd macos/LuqEngine
swift build -c release
\`\`\`

Add the local stdio server to Claude Desktop's MCP configuration, replacing paths with absolute paths:

\`\`\`json
{
  "mcpServers": {
    "luqengine": {
      "command": "/absolute/path/to/LuqBr/macos/LuqEngine/.build/release/luqengine-mcp",
      "args": [],
      "cwd": "/absolute/path/to/your/game-project"
    }
  }
}
\`\`\`

Set LUQENGINE_WORKSPACE in the server environment to explicitly constrain the workspace. Restart Claude Desktop after saving.

The server provides project listing, file read/write/patch, scene and cloth creation, game-project scaffolding, and allowlisted build/test tasks. It can iteratively create and modify a game's source project, but LuqEngine still needs complete scene execution and unified platform exports.
