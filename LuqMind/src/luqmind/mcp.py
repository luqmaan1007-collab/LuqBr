import json

from .assets import create_mesh_asset, create_roblox_scene, package_project

TOOLS = [
    {
        "name": "roblox_create_scene",
        "description": "Create a Roblox Studio scene specification from a prompt or explicit part list. The LuqMind Studio plugin can insert the returned parts into Workspace.",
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
        "description": "Package a polygon mesh as OBJ and MTL, and export GLB and BLEND too when Blender is installed.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "name": {"type": "string"},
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
            "required": ["name", "mesh"]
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
    }
]

def list_tools():
    return {"tools": TOOLS}

def call_tool(name, arguments):
    if not isinstance(arguments, dict):
        raise ValueError("Tool arguments must be an object")
    if name == "roblox_create_scene":
        result = create_roblox_scene(arguments.get("prompt", ""), arguments.get("spec"))
    elif name == "blender_create_polygon_asset":
        result = create_mesh_asset(arguments.get("name", "luqmind-mesh"), arguments.get("mesh"), arguments.get("material"))
    elif name == "project_create_zip":
        result = package_project(arguments.get("files"), arguments.get("name", "luqmind-project"))
    else:
        raise ValueError("Unknown MCP tool: " + str(name))
    return {"content": [{"type": "text", "text": json.dumps(result, ensure_ascii=False)}], "structuredContent": result, "isError": False}
