import json
import os

from .assets import create_mesh_asset, create_roblox_scene, package_project
from .sandbox import MiniSandbox
from .plugins import plugin_tools, run_plugin

TOOLS = [
    {
        "name": "roblox_create_scene",
        "description": "Create a Roblox Studio scene specification and a Luau Studio importer plugin. The returned ZIP can be used to insert generated parts into Workspace.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "prompt": {"type": "string", "description": "Describe the Roblox scene"},
                "spec": {"type": "object", "description": "Optional explicit scene with a parts array"}
            },
            "required": ["prompt"]
        }
    },
    {
        "name": "blender_create_polygon_asset",
        "description": "Generate a polygon mesh from a prompt or explicit vertices and faces. Export OBJ and MTL, and GLB and BLEND too when Blender is installed.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "name": {"type": "string"},
                "prompt": {"type": "string"},
                "preset": {"type": "string"},
                "mesh": {
                    "type": "object",
                    "properties": {
                        "vertices": {"type": "array", "items": {"type": "array", "items": {"type": "number"}}},
                        "faces": {"type": "array", "items": {"type": "array", "items": {"type": "integer"}}}
                    },
                    "required": ["vertices", "faces"]
                },
                "material": {"type": "object"}
            },
            "required": ["name"]
        }
    },
    {
        "name": "project_create_zip",
        "description": "Create a downloadable ZIP from text files generated for a game, app, or project.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "name": {"type": "string"},
                "files": {"type": "object", "additionalProperties": {"type": "string"}}
            },
            "required": ["files"]
        }
    },
    {
        "name": "sandbox_exec",
        "description": "Run a restricted command inside an isolated offline workspace. No shell, internet, host filesystem, or arbitrary process execution.",
        "inputSchema": {
            "type": "object",
            "properties": {"command": {"type": "string"}},
            "required": ["command"]
        }
    }
]

def list_tools():
    return {"tools": TOOLS + plugin_tools()}

def call_tool(name, arguments):
    if not isinstance(arguments, dict):
        raise ValueError("Tool arguments must be an object")
    if name == "roblox_create_scene":
        result = create_roblox_scene(arguments.get("prompt", ""), arguments.get("spec"))
    elif name == "blender_create_polygon_asset":
        result = create_mesh_asset(arguments.get("name", "luqmind-mesh"), arguments.get("mesh"), arguments.get("material"), arguments.get("prompt", ""), arguments.get("preset"))
    elif name == "sandbox_exec":
        sandbox = MiniSandbox(os.getenv("LUQMIND_SANDBOX_DIR", "artifacts/sandbox"), arguments.get("identity", "mcp-default"))
        result = sandbox.execute(arguments.get("command", ""))
    elif name == "project_create_zip":
        result = package_project(arguments.get("files"), arguments.get("name", "luqmind-project"))
    elif name in {tool["name"] for tool in plugin_tools()}:
        result = run_plugin(name, arguments)
    else:
        raise ValueError("Unknown MCP tool: " + str(name))
    return {"content": [{"type": "text", "text": json.dumps(result, ensure_ascii=False)}], "structuredContent": result, "isError": False}
