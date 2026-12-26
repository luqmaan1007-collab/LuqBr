import base64
import json
import os
import secrets
import subprocess
import zipfile

from .assets import asset_directory, create_mesh_asset, create_roblox_scene, package_project
from .documents import create_document_asset
from .artifact_review import review_code, review_file, review_obj, review_glb, BLOCKED_OUTPUT_EXTENSIONS
from .sandbox import MiniSandbox
from .workspace import workspace_root, write_file, read_file, list_files, validate_project, package_workspace
from .plugins import plugin_tools, run_plugin
from .plugin_registry import remote_tools, call_remote_tool, status as plugin_status
from .roblox_permissions import permission_status, execute_luau
from .test_runner import run_project_tests
from .sound import generate_sound_effect
from .data_analysis import analyze_csv_text

TOOLS = [
    {"name":"project_write_file","description":"Create or replace one text file inside the isolated workspace. Every write is automatically reviewed for corruption and supported syntax; blocked installer and model-training formats are rejected.","inputSchema":{"type":"object","properties":{"path":{"type":"string"},"content":{"type":"string"}},"required":["path","content"]}},
    {"name":"project_read_file","description":"Read a text file from the current project workspace.","inputSchema":{"type":"object","properties":{"path":{"type":"string"}},"required":["path"]}},
    {"name":"project_list_files","description":"List all files currently in the project workspace.","inputSchema":{"type":"object","properties":{}}},
    {"name":"project_validate","description":"Statically validate Python syntax and discover test files. Does not execute project code or tests.","inputSchema":{"type":"object","properties":{}}},
    {"name":"project_test","description":"Execute discovered Python unittest tests inside a network-disabled Docker sandbox. Reports unavailable rather than running code on the host if the sandbox is not configured.","inputSchema":{"type":"object","properties":{}}},
    {"name":"artifact_review","description":"Review code, text files, OBJ meshes or GLB models for corruption, invalid syntax, malformed geometry and blocked output types. Provide UTF-8 content for text artifacts.","inputSchema":{"type":"object","properties":{"filename":{"type":"string"},"content":{"type":"string"}},"required":["filename","content"]}},
    {"name":"code_review","description":"Dedicated code reviewer. Checks supported source formats for corruption and Python/JSON/XML syntax errors before delivery.","inputSchema":{"type":"object","properties":{"filename":{"type":"string"},"content":{"type":"string"}},"required":["filename","content"]}},
    {"name":"file_review","description":"Dedicated file reviewer. Checks binary signatures, PDF/Excel/ZIP integrity and blocked artifact extensions. Supply base64 file bytes.","inputSchema":{"type":"object","properties":{"filename":{"type":"string"},"content_base64":{"type":"string"}},"required":["filename","content_base64"]}},
    {"name":"3d_model_review","description":"Dedicated 3D model reviewer. Validates OBJ geometry or GLB binary headers and structure. Supply OBJ UTF-8 text or GLB base64 bytes.","inputSchema":{"type":"object","properties":{"filename":{"type":"string"},"content":{"type":"string"},"content_base64":{"type":"string"}},"required":["filename"]}},
    {"name":"project_create_document","description":"Create a reviewed PDF document from text or an XLSX spreadsheet from rows. Output is bounded to 8 MB and can be downloaded directly.","inputSchema":{"type":"object","properties":{"name":{"type":"string"},"format":{"type":"string","enum":["pdf","xlsx"]},"content":{"type":"string"},"rows":{"type":"array","items":{"type":"array"}}},"required":["name","format"]}},
    {"name":"roblox_permission_status","description":"Inspect operator-granted Roblox execution and Studio bridge permissions. This tool cannot grant permissions.","inputSchema":{"type":"object","properties":{}}},
    {"name":"roblox_execute_luau","description":"Execute Luau in a network-disabled, resource-limited Docker sandbox only when the server operator has granted execute_luau. This does not execute code inside Roblox Studio.","inputSchema":{"type":"object","properties":{"source":{"type":"string"}},"required":["source"]}},
    {"name":"project_package_zip","description":"Package all supported text files in the current project workspace into a downloadable ZIP after review.","inputSchema":{"type":"object","properties":{"name":{"type":"string"}}}},
    {"name":"roblox_create_scene","description":"Create a Roblox Studio scene specification and a Luau Studio importer plugin. The returned ZIP can be used to insert generated parts into Workspace.","inputSchema":{"type":"object","properties":{"prompt":{"type":"string"},"spec":{"type":"object"}},"required":["prompt"]}},
    {"name":"learned_mesh_generate","description":"Generate a learned OBJ mesh using the trained LuqBot mesh Transformer, review its geometry, and package OBJ/MTL plus GLB/BLEND exports when Blender is installed. No procedural geometry fallback is allowed. Requires a trained checkpoint.","inputSchema":{"type":"object","properties":{"prompt":{"type":"string"},"name":{"type":"string"}},"required":["prompt"]}},
    {"name":"sandbox_exec","description":"Run a restricted workspace command (help, pwd, ls, cat, write, mkdir, rm). It is not a general shell and cannot execute arbitrary programs.","inputSchema":{"type":"object","properties":{"command":{"type":"string"}},"required":["command"]}},
    {"name":"docker_terminal","description":"Run shell commands inside a resource-limited Docker container with networking disabled, read-only container filesystem, dropped capabilities, and access only to this project workspace.","inputSchema":{"type":"object","properties":{"command":{"type":"string"}},"required":["command"]}},
    {"name":"data_analyze_csv","description":"Analyze CSV data supplied by the user. Return row and column counts, missing values, numeric summaries, categorical distributions, sample rows and chart-ready series.","inputSchema":{"type":"object","properties":{"csv_text":{"type":"string"}},"required":["csv_text"]}},
    {"name":"sound_effect_generate","description":"Generate a short original offline WAV sound effect. Returns a playable audio data URL payload as base64.","inputSchema":{"type":"object","properties":{"prompt":{"type":"string"},"duration":{"type":"number"}},"required":["prompt"]}},
    {"name":"project_create_zip","description":"Create a downloadable ZIP from explicitly supplied supported text files.","inputSchema":{"type":"object","properties":{"name":{"type":"string"},"files":{"type":"object","additionalProperties":{"type":"string"}}},"required":["files"]}}
]

def list_tools():
    tools = TOOLS + plugin_tools() + remote_tools()
    plugins = plugin_status().get("plugins", [])
    roblox_connected = any(item.get("id") == "roblox-studio-bridge" and item.get("connected") for item in plugins)
    if not roblox_connected:
        tools = [item for item in tools if not item.get("name", "").lower().startswith("roblox_")]
    return {"tools": tools}

def call_tool(name, arguments, identity="mcp-default"):
    if not isinstance(arguments, dict):
        raise ValueError("Tool arguments must be an object")
    if name.lower().startswith("roblox_"):
        plugins = plugin_status().get("plugins", [])
        if not any(item.get("id") == "roblox-studio-bridge" and item.get("connected") for item in plugins):
            raise ValueError("Connect the Roblox Studio Bridge before using Roblox tools.")
    root = workspace_root(os.getenv("LUQMIND_PROJECT_DIR", "artifacts/projects"), identity)
    if name == "project_write_file":
        filename = str(arguments.get("path", ""))
        result = write_file(root, filename, arguments.get("content"))
        review = review_code(filename, arguments.get("content"))
        result["review"] = review
        if not review["passed"]:
            raise ValueError("Code/file review failed: " + json.dumps(review["issues"], ensure_ascii=False))
    elif name == "artifact_review":
        filename = str(arguments.get("filename", ""))
        content = arguments.get("content", "")
        result = review_obj(content) if filename.lower().endswith(".obj") else review_code(filename, content)
        if not result["passed"]:
            raise ValueError("Artifact review failed: " + json.dumps(result["issues"], ensure_ascii=False))
    elif name == "code_review":
        result = review_code(str(arguments.get("filename", "")), arguments.get("content", ""))
    elif name == "file_review":
        raw = base64.b64decode(arguments.get("content_base64", ""), validate=True)
        result = review_file(str(arguments.get("filename", "")), raw)
    elif name == "3d_model_review":
        filename = str(arguments.get("filename", ""))
        if filename.lower().endswith(".glb"):
            raw = base64.b64decode(arguments.get("content_base64", ""), validate=True)
            result = review_glb(raw)
        else:
            result = review_obj(arguments.get("content", ""))
    
    elif name == "project_create_document":
        result = create_document_asset(arguments.get("name", "LuqBot-Document"), arguments.get("format", ""), arguments.get("content", ""), arguments.get("rows"))
    elif name == "project_read_file":
        result = read_file(root, arguments.get("path", ""))
    elif name == "project_list_files":
        result = list_files(root)
    elif name == "project_validate":
        result = validate_project(root)
    elif name == "project_test":
        result = run_project_tests(root)
    elif name == "roblox_permission_status":
        result = permission_status()
    elif name == "roblox_execute_luau":
        result = execute_luau(arguments.get("source", ""), identity)
    elif name == "project_package_zip":
        result = package_project(package_workspace(root), arguments.get("name", "luqmind-project"))
    elif name == "roblox_create_scene":
        result = create_roblox_scene(arguments.get("prompt", ""), arguments.get("spec"))
    elif name == "learned_mesh_generate":
        from .learned_mesh import generate_learned_mesh
        prompt = arguments.get("prompt", "")
        generated = generate_learned_mesh(prompt)
        mesh_review = review_obj(generated.get("obj", ""))
        if not mesh_review["passed"]:
            raise ValueError("3D model review rejected the learned mesh: " + json.dumps(mesh_review["issues"]))
        package = create_mesh_asset(arguments.get("name", "luqbot-learned-mesh"), {"vertices": generated["vertices"], "faces": generated["faces"]}, prompt=prompt)
        artifacts = []
        obj_id = secrets.token_hex(16)
        obj_name = str(arguments.get("name", "luqbot-learned-mesh")).replace("/", "-") + ".obj"
        obj_path = asset_directory() / (obj_id + ".obj")
        obj_path.write_text(generated.get("obj", ""), encoding="utf-8")
        artifacts.append({"filename": obj_name, "name": obj_name, "download": "/v1/artifacts/" + obj_id + "/" + obj_name, "format": "OBJ"})
        archive_path = asset_directory() / (package["id"] + ".zip")
        with zipfile.ZipFile(archive_path, "r") as archive:
            for member in archive.namelist():
                if member.lower().endswith(".glb"):
                    glb_data = archive.read(member)
                    glb_review = review_glb(glb_data)
                    if not glb_review["passed"]:
                        raise ValueError("GLB file review rejected the Blender export: " + json.dumps(glb_review["issues"]))
                    glb_id = secrets.token_hex(16)
                    glb_name = member.rsplit("/", 1)[-1]
                    (asset_directory() / (glb_id + ".glb")).write_bytes(glb_data)
                    artifacts.append({"filename": glb_name, "name": glb_name, "download": "/v1/artifacts/" + glb_id + "/" + glb_name, "format": "GLB", "review": glb_review})
        result = {**generated, "review": mesh_review, "package": package, "download": package.get("download"), "filename": generated.get("filename", "model.obj"), "artifacts": artifacts}
    elif name == "sandbox_exec":
        sandbox = MiniSandbox(os.getenv("LUQMIND_SANDBOX_DIR", "artifacts/sandbox"), identity)
        result = sandbox.execute(arguments.get("command", ""))
    elif name == "docker_terminal":
        command = arguments.get("command", "")
        if not isinstance(command, str) or not command.strip() or len(command) > 4000:
            raise ValueError("Docker command must contain 1 to 4000 characters.")
        image = os.getenv("LUQMIND_DOCKER_IMAGE", "python:3.12-alpine")
        docker_command = ["docker", "run", "--rm", "--network", "none", "--memory", "512m", "--cpus", "1", "--pids-limit", "128", "--read-only", "--tmpfs", "/tmp:rw,noexec,nosuid,size=64m", "--cap-drop", "ALL", "--security-opt", "no-new-privileges", "-v", str(root) + ":/workspace:rw", "-w", "/workspace", image, "sh", "-lc", command]
        try:
            run = subprocess.run(docker_command, capture_output=True, text=True, timeout=120, check=False)
        except FileNotFoundError:
            raise RuntimeError("Docker is not installed or the Docker daemon is unavailable on this gateway.") from None
        except subprocess.TimeoutExpired:
            raise RuntimeError("Docker command exceeded the 120 second limit.") from None
        result = {"exit_code": run.returncode, "stdout": run.stdout[-12000:], "stderr": run.stderr[-12000:], "network": "disabled", "workspace_only": True}
    elif name == "data_analyze_csv":
        result = analyze_csv_text(arguments.get("csv_text", ""))
    elif name == "sound_effect_generate":
        result = generate_sound_effect(arguments.get("prompt", ""), arguments.get("duration", 3.5))
    elif name == "project_create_zip":
        result = package_project(arguments.get("files"), arguments.get("name", "luqmind-project"))
    elif name.startswith("remote_"):
        result = call_remote_tool(name, arguments)
    elif name in {tool["name"] for tool in plugin_tools()}:
        result = run_plugin(name, arguments)
    else:
        raise ValueError("Unknown MCP tool: " + str(name))
    return {"content": [{"type": "text", "text": json.dumps(result, ensure_ascii=False)}], "structuredContent": result, "isError": False}
