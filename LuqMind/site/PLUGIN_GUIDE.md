# LuqMind plugin development

Plugins extend LuqMind with explicitly registered tools. The gateway exposes MCP JSON-RPC at POST /mcp and built-in tools for Roblox scene generation, polygon mesh assets, ZIP packaging and a restricted offline sandbox.

## Supported integration formats

- MCP server tools using JSON-RPC 2.0: initialize, tools/list and tools/call.
- Reviewed Python modules integrated into the LuqMind server with a fixed dispatch entry and validated JSON Schema.
- Opt-in creative providers for image, video, speech, translation, fonts, CAD and advanced 3D generation. Keep provider credentials in server secrets, never in the GitHub Pages app.

## MCP tool contract

A tool definition has a stable name, description and JSON Schema input schema:

```json
{
  "name": "my_plugin_generate",
  "description": "Generate a project asset",
  "inputSchema": {
    "type": "object",
    "properties": {"prompt": {"type": "string", "maxLength": 4000}},
    "required": ["prompt"],
    "additionalProperties": false
  }
}
```

Validate arguments, impose time and output limits, return structured JSON, and dispatch by exact registered tool name. Never load and execute arbitrary uploaded Python files.

## Python implementation pattern

```python
def run(arguments):
    prompt = arguments.get("prompt")
    if not isinstance(prompt, str) or not prompt.strip() or len(prompt) > 4000:
        raise ValueError("prompt must be 1-4000 characters")
    return {"status": "ok", "asset": build_asset(prompt)}
```

Register the module in the reviewed server tool registry and write tests for valid, invalid and oversized inputs.

## Creative plugin guidance

- 3D: accept validated vertices/faces or provider-generated meshes; validate face indices, polygon count, dimensions and file size. Export OBJ/MTL and GLB; use Blender for materials, UVs, rigging and animation.
- Roblox: emit Luau scripts, scene manifests and a Studio importer plugin. Do not claim to control a user's Studio session unless a separately installed local bridge is connected and authorized.
- Art/image: connect an image provider and return an image URL or downloadable file. The current text checkpoint does not synthesize images.
- Video/animation: connect a video or 3D animation provider and return MP4 or glTF animation files. No video model is bundled in this gateway.
- Fonts/design: add font pairing, layout and typography tools; verify font licenses before bundling fonts.
- Asia and multilingual workflows: add locale-aware translation, CJK typography/font fallback, Japanese/Chinese/Korean segmentation and market-specific localization as required. Asia is diverse; explicitly select target languages and markets.

## Security

Treat prompts, uploaded files and plugin results as untrusted. Keep secrets server-side. Require consent before external provider calls or file delivery. Apply quotas, authentication, rate limits, file scanning, timeouts and audit logs. The offline sandbox intentionally has no network, shell or arbitrary process execution.
