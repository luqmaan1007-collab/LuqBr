# LuqEngine

LuqEngine is an experimental, lightweight native macOS 3D engine foundation built with Swift, SwiftUI and Metal. It is designed to grow toward high-fidelity games while keeping the editor small and native.

## Current foundation

- Native macOS editor shell with scene and asset panels.
- Metal-backed real-time viewport and a procedural animated preview.
- MCP server over stdio with tools to create scene files, create cloth setup configurations, and inspect a project directory.
- Cloth configuration includes wrinkle intensity, micro-fold scale, wind and self-collision settings as data for the developing simulation pipeline.
- GitHub Actions builds the editor and MCP executable on Apple Silicon macOS runners.

This is an early engine foundation, not yet a complete AAA engine. Production-quality physically based rendering, skeletal animation, collision-grade cloth, import pipelines, audio, physics, profiling and packaging are planned engine milestones.

## Requirements

- macOS 13 or later
- Xcode Command Line Tools / Swift 5.9+
- Apple Silicon recommended; Intel Mac may work with a compatible Swift toolchain

## Build

```sh
cd macos/LuqEngine
swift build -c release
```

Run the editor:

```sh
swift run -c release LuqEngine
```

Run the MCP server from a game project directory:

```sh
swift run -c release luqengine-mcp
```

The MCP server uses newline-delimited JSON-RPC over stdin/stdout. Keep stdout reserved for protocol messages.

## AI integrations

See [ChatGPT MCP setup](Integrations/CHATGPT.md) and [Claude Desktop setup](Integrations/CLAUDE.md). The server is a local stdio MCP server; each AI client must be configured to launch the built executable. No API key is required for MCP tools. Model-provider API keys are not stored by LuqEngine.

## Project format

Scene files use the `.luqscene` extension and JSON data. Cloth setup files use `.cloth.json`. Both formats are intentionally inspectable and version-control friendly.
