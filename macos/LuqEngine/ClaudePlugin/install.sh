#!/usr/bin/env bash
set -euo pipefail
ENGINE_ROOT="${1:-}"
if [[ -z "$ENGINE_ROOT" || ! -d "$ENGINE_ROOT/macos/LuqEngine" ]]; then
  echo "Usage: ./install.sh /absolute/path/to/LuqBr" >&2
  exit 2
fi
cd "$ENGINE_ROOT/macos/LuqEngine"
swift build -c release
claude mcp add --transport stdio lino --env "LUQENGINE_WORKSPACE=$ENGINE_ROOT" "$ENGINE_ROOT/macos/LuqEngine/.build/release/luqengine-mcp"
echo "Lino MCP connected with workspace scope: $ENGINE_ROOT"
