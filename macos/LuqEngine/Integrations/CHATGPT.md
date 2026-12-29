# ChatGPT integration

LuqEngine exposes a local MCP server for game-project coding. Availability depends on your ChatGPT plan, workspace policy and client support for local or remote MCP connections.

Build it with:

\`\`\`sh
cd macos/LuqEngine
swift build -c release
\`\`\`

Executable: .build/release/luqengine-mcp

Register it as an MCP server with its working directory set to the game project. Set LUQENGINE_WORKSPACE to explicitly constrain the workspace root. Do not expose a local filesystem server to the public internet without authentication and authorization.

Tools include inspect_project, read_file, write_file, apply_patch, create_scene, create_cloth_config, create_game_project and run_task. The assistant can edit project code and data, scaffold a game, run allowlisted builds/tests, inspect errors and iterate. Game-specific assets and complete cross-platform runtime execution remain engine/project work.
