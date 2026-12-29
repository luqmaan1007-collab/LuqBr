# ChatGPT integration

LuqEngine exposes a local MCP server. ChatGPT MCP availability depends on the user's ChatGPT plan, workspace policy and client support for local/remote MCP connections.

Build the server:

```sh
cd macos/LuqEngine
swift build -c release
```

Executable path:

```
<repo>/macos/LuqEngine/.build/release/luqengine-mcp
```

If your ChatGPT MCP client supports local stdio servers, register that executable as an MCP server and set its working directory to your game project. If your ChatGPT client only accepts remote MCP servers, expose a secured remote MCP endpoint separately; do not expose an unauthenticated local filesystem tool to the internet.

Available tools: `create_scene`, `create_cloth_config`, `inspect_project`.
