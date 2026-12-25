# LuqBot

LuqBot is the assistant identity for the LuqMind runtime.

## Mesh learning

The learned polygon generator is trained by `LuqMind/training/train_mesh.py` on licensed OBJ meshes. Add at least eight usable OBJ assets to `LuqMind/training/mesh_dataset/`, then run the GitHub Actions workflow named **LuqBot model training**. Download the `luqbot-learned-mesh-checkpoint` artifact and set `LUQBOT_MESH_MODEL_PATH` to the extracted folder on the backend.

This is a real learned OBJ-token Transformer, not a procedural primitive generator. The current first stage learns vertex and face text from OBJ data. It does not yet learn UVs, PBR texture maps, rigging, or strong semantic prompt alignment. Photorealism remains the target, not a verified property of this checkpoint. The next stages are UV/topology learning, texture/PBR training on licensed textured assets, and Blender rendering tests.

## MCP plugin format

A compatible plugin ZIP must contain a root-level `manifest.json`:

```json
{
  "manifest_version": 1,
  "id": "my-custom-plugin",
  "name": "My Custom MCP",
  "version": "1.0.0",
  "description": "A connected MCP service",
  "type": "mcp",
  "server": {}
}
```

Install it in **MCP & Plugins**, then enter its MCP endpoint URL and optional bearer token. Remote tools are discovered using `initialize` and `tools/list`, and invoked with `tools/call`. HTTPS is required for remote endpoints. OAuth protected-resource metadata is discovered when the server returns an authentication challenge. The operator must still complete the provider's authorization flow and supply an access token.

Plugin ZIP code is not executed by the gateway. The manifest is declarative. The built-in catalog includes the LuqBot mesh generator, Roblox Studio bridge, GitHub MCP connector, Blender MCP connector and a custom MCP connector.

## Permissions

Luau execution is denied unless the server operator enables it or the signed-in user grants `execute_luau` once or always. The UI offers **once**, **always**, and **deny** choices. Execution requires the configured isolated Docker Luau runtime. This does not bypass Roblox Studio's own security prompts or plugin permissions.

## HTML artifacts and downloads

The Files page contains an isolated HTML preview and a source download. Mesh generation returns a downloadable ZIP containing the OBJ mesh and material data, plus GLB/BLEND exports when Blender is installed.
