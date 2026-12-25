# LuqMind plugin development

LuqMind exposes built-in actions through its MCP JSON-RPC endpoint at `/mcp`. The current built-ins include Roblox scene packaging, polygon mesh export, ZIP packaging and a restricted offline sandbox.

## Enable local Python plugins

1. Create a Python file in a private plugin directory.
2. Export a `PLUGIN` dictionary with a unique lowercase tool name, description and JSON Schema `inputSchema`.
3. Implement `run(arguments, context)` and return a JSON-serializable dictionary.
4. Test input validation and filesystem boundaries.
5. Set `LUQMIND_ENABLE_LOCAL_PLUGINS=1` and optionally `LUQMIND_PLUGIN_DIR=/absolute/path/to/plugins`.
6. Restart LuqMind, then call MCP `tools/list` to see the registered plugin.

Example:

```python
PLUGIN = {
    "name": "example_uppercase",
    "description": "Uppercase text.",
    "inputSchema": {
        "type": "object",
        "properties": {"text": {"type": "string", "maxLength": 4000}},
        "required": ["text"],
        "additionalProperties": False
    }
}

def run(arguments, context):
    text = arguments["text"]
    if not isinstance(text, str) or len(text) > 4000:
        raise ValueError("Invalid text")
    return {"result": text.upper()}
```

## Security contract

A Python plugin is executable code with the same operating-system permissions as the LuqMind server. Only install code you reviewed and trust. Do not expose a writable plugin directory to untrusted users. Plugins should validate every input, avoid shell execution, avoid network access unless explicitly designed and approved, use a dedicated workspace, cap output sizes, and never return secrets. The built-in sandbox is separate and does not provide shell or internet access.

## Supported creative workflows

- Polygon mesh generation: OBJ and MTL; GLB and BLEND are added when Blender is installed.
- Roblox Studio: download the scene ZIP and run the included Luau importer plugin in Studio.
- Game/app design: use the chat model to draft project structure, scripts, UI, typography systems and animation plans; package generated text files as ZIP.
- Audio/video/image generation: no media synthesis model is bundled in this prototype. Connect a real media-generation backend through a reviewed plugin before advertising generated media as available.
