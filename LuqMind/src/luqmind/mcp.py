import base64
import json
import os
import secrets
import subprocess
import zipfile
from pathlib import Path

from .assets import asset_directory, create_roblox_scene, package_project
from .documents import create_document_asset
from .artifact_review import review_code, review_file, review_obj, review_glb, BLOCKED_OUTPUT_EXTENSIONS, BINARY_ONLY_OUTPUT_EXTENSIONS
from .sandbox import MiniSandbox
from .workspace import workspace_root, write_file, read_file, list_files, validate_project, package_workspace
from .plugins import plugin_tools, run_plugin
from .plugin_registry import remote_tools, call_remote_tool, status as plugin_status
from .roblox_permissions import permission_status, execute_luau
from .test_runner import run_project_tests
from .browser_testing import run_browser_test
from .three_d_review import review_3d_with_qwen
from .sound import generate_sound_effect
from .data_analysis import analyze_csv_text
from .learned_mesh import generate_mesh_from_local_model
from .animation_controller import generate_animation
from .qwen_tool_review import review_tool_output

TOOLS = [
    {"name":"project_write_file","description":"Create or replace one text file inside the isolated workspace. Every write is reviewed for corruption and supported syntax, saved as a downloadable artifact, and returned with a direct download link; blocked installer and model-training formats are rejected.","inputSchema":{"type":"object","properties":{"path":{"type":"string"},"content":{"type":"string"}},"required":["path","content"]}},
    {"name":"project_read_file","description":"Read a text file from the current project workspace.","inputSchema":{"type":"object","properties":{"path":{"type":"string"}},"required":["path"]}},
    {"name":"project_list_files","description":"List all files currently in the project workspace.","inputSchema":{"type":"object","properties":{}}},
    {"name":"project_validate","description":"Statically validate Python syntax and discover test files. Does not execute project code or tests.","inputSchema":{"type":"object","properties":{}}},
    {"name":"project_test","description":"Execute discovered Python unittest tests inside a network-disabled Docker sandbox. Reports unavailable rather than running code on the host if the sandbox is not configured.","inputSchema":{"type":"object","properties":{}}},
    {"name":"project_browser_test","description":"Open a generated HTML page or game in isolated Chromium inside Docker, report browser errors and HTTP status, and capture a downloadable screenshot of the tested result.","inputSchema":{"type":"object","properties":{"path":{"type":"string"}}}},
    {"name":"artifact_review","description":"Review code, text files, OBJ meshes or GLB models for corruption, invalid syntax, malformed geometry and blocked output types. Provide UTF-8 content for text artifacts.","inputSchema":{"type":"object","properties":{"filename":{"type":"string"},"content":{"type":"string"},"content_base64":{"type":"string"}},"required":["filename"]}},
    {"name":"code_review","description":"Dedicated code reviewer. Checks supported source formats for corruption and Python/JSON/XML syntax errors before delivery.","inputSchema":{"type":"object","properties":{"filename":{"type":"string"},"content":{"type":"string"}},"required":["filename","content"]}},
    {"name":"file_review","description":"Dedicated file reviewer. Checks binary signatures, PDF/Excel/ZIP integrity and blocked artifact extensions. Supply base64 file bytes.","inputSchema":{"type":"object","properties":{"filename":{"type":"string"},"content_base64":{"type":"string"}},"required":["filename","content_base64"]}},
    {"name":"3d_model_review","description":"Dedicated 3D model reviewer. Validates OBJ geometry or GLB binary headers and structure. Supply OBJ UTF-8 text or GLB base64 bytes.","inputSchema":{"type":"object","properties":{"filename":{"type":"string"},"content":{"type":"string"},"content_base64":{"type":"string"}},"required":["filename"]}},
    {"name":"project_create_document","description":"Create a reviewed PDF, XLSX, DOCX or PPTX document. Output is bounded to 8 MB and can be downloaded directly.","inputSchema":{"type":"object","properties":{"name":{"type":"string"},"format":{"type":"string","enum":["pdf","xlsx","docx","pptx"]},"content":{"type":"string"},"rows":{"type":"array","items":{"type":"array"}}},"required":["name","format"]}},
    {"name":"roblox_permission_status","description":"Inspect operator-granted Roblox execution and Studio bridge permissions. This tool cannot grant permissions.","inputSchema":{"type":"object","properties":{}}},
    {"name":"roblox_execute_luau","description":"Execute Luau in a network-disabled, resource-limited Docker sandbox only when the server operator has granted execute_luau. This does not execute code inside Roblox Studio.","inputSchema":{"type":"object","properties":{"source":{"type":"string"}},"required":["source"]}},
    {"name":"project_package_zip","description":"Package all supported text files in the current project workspace into a downloadable ZIP after review.","inputSchema":{"type":"object","properties":{"name":{"type":"string"}}}},
    {"name":"roblox_create_scene","description":"Create a Roblox Studio scene specification and a Luau Studio importer plugin. The returned ZIP can be used to insert generated parts into Workspace.","inputSchema":{"type":"object","properties":{"prompt":{"type":"string"},"spec":{"type":"object"}},"required":["prompt"]}},
    {"name":"animation_generate","description":"Create an animated scene for games and apps. LuqMind supplies a Blender Python scene script with keyframed motion; this tool runs it in a network-disabled Docker sandbox and exports an animated GLB, rendered MP4 preview, PNG review frame and editable BLEND project. Qwen privately reviews the representative frame. The GLB is intended for compatible game engines and app runtimes.","inputSchema":{"type":"object","properties":{"prompt":{"type":"string"},"scene_script":{"type":"string","description":"Complete Blender Python script. It must import bpy, create the scene objects, and add real keyframes to at least one object."},"duration":{"type":"number"},"fps":{"type":"integer"},"name":{"type":"string"}},"required":["prompt","scene_script"]}},
    {"name":"three_d_generate","description":"Generate a 3D asset using the existing local ONNX model stored in the 3d model library. LuqMind discovers the model automatically, runs CPU inference without an external 3D API, validates OBJ geometry, renders a Blender preview in Docker, and requires Qwen-VL visual review against the user's prompt. Returns model files, review screenshots, and a ZIP.","inputSchema":{"type":"object","properties":{"prompt":{"type":"string"},"name":{"type":"string"}},"required":["prompt"]}},
    {"name":"artifact_create_text_file","description":"Create a downloadable UTF-8 file in any supported text/source format after code/file review. HTML files include an isolated preview. Installer, executable, disk-image, app-package and model-checkpoint formats are blocked.","inputSchema":{"type":"object","properties":{"filename":{"type":"string"},"content":{"type":"string"}},"required":["filename","content"]}},
    {"name":"artifact_create_binary_file","description":"Create a downloadable binary artifact from base64 bytes after file signature and container review. Installer, executable, disk-image, app-package and model-checkpoint formats are blocked; output is limited to 20 MB.","inputSchema":{"type":"object","properties":{"filename":{"type":"string"},"content_base64":{"type":"string"}},"required":["filename","content_base64"]}},
    {"name":"sandbox_exec","description":"Run a restricted workspace command (help, pwd, ls, cat, write, mkdir, rm). It is not a general shell and cannot execute arbitrary programs.","inputSchema":{"type":"object","properties":{"command":{"type":"string"}},"required":["command"]}},
    {"name":"docker_terminal","description":"Run shell commands inside an isolated, network-disabled Docker container with access only to this project workspace. Select Python, Node.js, Rust or Go runtime.","inputSchema":{"type":"object","properties":{"command":{"type":"string"},"runtime":{"type":"string","enum":["python","node","rust","go"]}},"required":["command"]}},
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
        content = arguments.get("content")
        extension = Path(filename).suffix.lower()
        if extension == ".obj":
            review = review_obj(content if isinstance(content, str) else "")
        elif extension in BINARY_ONLY_OUTPUT_EXTENSIONS:
            raise ValueError("Binary file types must use their dedicated reviewed artifact generator.")
        else:
            review = review_code(filename, content)
        if not review["passed"]:
            raise ValueError("Code/file/3D review rejected the write before it reached disk: " + json.dumps(review["issues"], ensure_ascii=False))
        result = write_file(root, filename, content)
        result["review"] = review
        artifact_id = secrets.token_hex(16)
        artifact_name = Path(filename).name
        artifact_extension = Path(artifact_name).suffix.lower() or ".txt"
        if not Path(artifact_name).suffix:
            artifact_name += ".txt"
        artifact_bytes = content.encode("utf-8")
        (asset_directory() / (artifact_id + artifact_extension)).write_bytes(artifact_bytes)
        result.update({"filename": artifact_name, "name": artifact_name, "bytes": len(artifact_bytes), "download": "/v1/artifacts/" + artifact_id + "/" + artifact_name})
        if filename.lower().endswith((".html", ".htm")):
            result["preview_html"] = content
    elif name == "artifact_review":
        filename = str(arguments.get("filename", ""))
        content = arguments.get("content", "")
        extension = Path(filename).suffix.lower()
        if extension == ".obj":
            result = review_obj(content)
        elif extension == ".glb":
            result = review_glb(base64.b64decode(arguments.get("content_base64", ""), validate=True))
        elif arguments.get("content_base64"):
            result = review_file(filename, base64.b64decode(arguments["content_base64"], validate=True))
        else:
            result = review_code(filename, content)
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
    elif name == "project_browser_test":
        result = run_browser_test(root, arguments.get("path", "index.html"))
    elif name == "roblox_permission_status":
        result = permission_status()
    elif name == "roblox_execute_luau":
        result = execute_luau(arguments.get("source", ""), identity)
    elif name == "project_package_zip":
        result = package_project(package_workspace(root), arguments.get("name", "luqmind-project"))
    elif name == "roblox_create_scene":
        result = create_roblox_scene(arguments.get("prompt", ""), arguments.get("spec"))
    elif name == "animation_generate":
        result = generate_animation(arguments.get("prompt", ""), arguments.get("scene_script", ""), arguments.get("duration", 5.0), arguments.get("fps", 24), arguments.get("name", "luqmind-animation"))
    elif name == "three_d_generate":
        prompt = str(arguments.get("prompt", "")).strip()
        if not prompt or len(prompt) > 8000:
            raise ValueError("A 3D generation prompt between 1 and 8000 characters is required.")
        generated = generate_mesh_from_local_model(prompt)
        if not isinstance(generated, dict):
            raise RuntimeError("The local 3D ONNX model returned no structured asset data.")
        candidates = []
        data_items = generated.get("data")
        if isinstance(data_items, list):
            candidates.extend(item for item in data_items if isinstance(item, dict))
        candidates.append(generated)
        files = {}
        for item in candidates:
            obj_text = item.get("obj") or item.get("obj_text") or item.get("model_obj")
            if isinstance(obj_text, str) and obj_text.strip():
                files[str(item.get("filename") or "model.obj")] = obj_text.encode("utf-8")
            glb_encoded = item.get("glb_base64") or item.get("model_base64") or item.get("b64_json")
            if isinstance(glb_encoded, str) and glb_encoded:
                files[str(item.get("filename") or "model.glb")] = base64.b64decode(glb_encoded, validate=True)
            mtl_text = item.get("mtl") or item.get("mtl_text")
            if isinstance(mtl_text, str) and mtl_text.strip():
                files[str(item.get("mtl_filename") or "model.mtl")] = mtl_text.encode("utf-8")
            nested = item.get("files")
            if isinstance(nested, dict):
                for filename, value in nested.items():
                    extension = Path(str(filename)).suffix.lower()
                    if isinstance(value, str) and extension in {".obj", ".mtl"}:
                        files[str(filename)] = value.encode("utf-8")
                    elif isinstance(value, str) and extension in {".glb", ".png", ".jpg", ".jpeg", ".webp"}:
                        files[str(filename)] = base64.b64decode(value, validate=True)
            textures = item.get("textures")
            if isinstance(textures, dict):
                for filename, value in textures.items():
                    if isinstance(filename, str) and isinstance(value, str):
                        files[filename] = base64.b64decode(value, validate=True)
        if not files:
            raise RuntimeError("The local 3D ONNX model returned no downloadable OBJ geometry. Check that the selected model supports text-to-OBJ output or has a compatible model-specific adapter.")
        asset_root = asset_directory()
        artifacts = []
        package_files = {}
        geometry_count = 0
        qwen_reviews = []
        normalized_files = {Path(name).name: raw for name, raw in files.items()}
        available_names = {name.casefold() for name in normalized_files}
        for filename, raw in normalized_files.items():
            if Path(filename).suffix.lower() == ".mtl":
                for line in raw.decode("utf-8").splitlines():
                    parts = line.strip().split()
                    if len(parts) >= 2 and parts[0] in {"map_Kd", "map_Ks", "map_Ns", "map_d", "map_Bump", "bump", "norm", "disp", "decal"} and Path(parts[-1]).name.casefold() not in available_names:
                        raise ValueError("MTL references a missing texture file: " + parts[-1])
        for filename, raw in normalized_files.items():
            extension = Path(filename).suffix.lower()
            if extension == ".obj":
                geometry_count += 1
                try:
                    obj_text = raw.decode("utf-8")
                    review = review_obj(obj_text)
                except UnicodeDecodeError:
                    raise ValueError("Local 3D ONNX model returned OBJ data that is not valid UTF-8.")
                for line in obj_text.splitlines():
                    parts = line.strip().split(maxsplit=1)
                    if len(parts) == 2 and parts[0] == "mtllib" and Path(parts[1]).name.casefold() not in available_names:
                        raise ValueError("OBJ references a missing material file: " + parts[1])
            elif extension == ".glb":
                geometry_count += 1
                review = review_glb(raw)
            elif extension == ".mtl":
                try:
                    raw.decode("utf-8")
                    review = {"reviewer": "file", "format": "MTL", "passed": bool(raw), "issues": [] if raw else ["empty_mtl"]}
                except UnicodeDecodeError:
                    review = {"reviewer": "file", "format": "MTL", "passed": False, "issues": ["invalid_mtl_encoding"]}
            elif extension in {".png", ".jpg", ".jpeg", ".webp"}:
                review = review_file(filename, raw)
            else:
                continue
            if not review["passed"]:
                raise ValueError("3D model structural review rejected " + filename + ": " + json.dumps(review["issues"], ensure_ascii=False))
            if extension in {".obj", ".glb"}:
                try:
                    semantic = review_3d_with_qwen(prompt, filename, obj_text=raw.decode("utf-8") if extension == ".obj" else None, glb_bytes=raw if extension == ".glb" else None)
                except Exception as exc:
                    semantic = {"reviewer": "qwen2.5vl:3b", "status": "unavailable", "passed": False, "reason": str(exc)[:1500]}
                review["qwen_semantic_review"] = semantic
                qwen_reviews.append(semantic)
            if not raw or len(raw) > 80_000_000:
                raise ValueError("Generated 3D asset is empty or exceeds the 80 MB output limit.")
            artifact_id = secrets.token_hex(16)
            (asset_root / (artifact_id + extension)).write_bytes(raw)
            artifacts.append({"filename": filename, "name": filename, "download": "/v1/artifacts/" + artifact_id + "/" + filename, "format": extension[1:].upper(), "review": review})
            package_files[filename] = raw
        if not artifacts or geometry_count == 0:
            raise RuntimeError("The local ONNX model output contained no reviewed OBJ or GLB geometry asset.")
        package_id = secrets.token_hex(16)
        package_path = asset_root / (package_id + ".zip")
        with zipfile.ZipFile(package_path, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            for filename, raw in package_files.items():
                archive.writestr(filename, raw)
        if package_path.stat().st_size > 80_000_000:
            package_path.unlink(missing_ok=True)
            raise ValueError("The generated 3D ZIP exceeds the 80 MB download limit.")
        zip_review = review_file("model-assets.zip", package_path.read_bytes())
        if not zip_review["passed"]:
            package_path.unlink(missing_ok=True)
            raise ValueError("Generated 3D asset package failed file review: " + json.dumps(zip_review["issues"]))
        artifacts.append({"filename": str(arguments.get("name") or "luqbot-model") + ".zip", "name": str(arguments.get("name") or "luqbot-model") + ".zip", "download": "/v1/files/" + package_id, "format": "ZIP", "review": zip_review})
        result = {"provider": generated.get("provider", "local_onnx_3d"), "model": generated.get("model"), "prompt": prompt, "reviewed": bool(qwen_reviews) and all(item.get("passed") is True for item in qwen_reviews), "qwen_reviews": qwen_reviews, "approval_status": "approved" if qwen_reviews and all(item.get("passed") is True for item in qwen_reviews) else "needs_review_or_revision", "procedural_fallback": False, "artifacts": artifacts, "download": artifacts[-1]["download"], "filename": artifacts[-1]["filename"], "note": "Local ONNX-generated geometry passed structural checks. Qwen visual review status is included for every model. Only an approved status means the model matched the request. No external 3D API or procedural substitute was used."}
    elif name == "artifact_create_binary_file":
        filename = str(arguments.get("filename", "")).strip()
        if not filename or Path(filename).name != filename:
            raise ValueError("Provide a simple binary artifact filename.")
        extension = Path(filename).suffix.lower()
        if extension in BLOCKED_OUTPUT_EXTENSIONS:
            raise ValueError("This binary output type is blocked by LuqBot's safe artifact policy.")
        raw = base64.b64decode(arguments.get("content_base64", ""), validate=True)
        if not raw or len(raw) > 20_000_000:
            raise ValueError("Binary artifact must be between 1 byte and 20 MB.")
        review = review_file(filename, raw)
        if not review["passed"]:
            raise ValueError("Generated binary artifact failed file review: " + json.dumps(review["issues"], ensure_ascii=False))
        artifact_id = secrets.token_hex(16)
        (asset_directory() / (artifact_id + extension)).write_bytes(raw)
        result = {"id": artifact_id, "filename": filename, "name": filename, "bytes": len(raw), "review": review, "download": "/v1/artifacts/" + artifact_id + "/" + filename}
    elif name == "artifact_create_text_file":
        filename = str(arguments.get("filename", "")).strip()
        content = arguments.get("content")
        if not filename or Path(filename).name != filename or not isinstance(content, str):
            raise ValueError("Provide a simple filename and UTF-8 text content.")
        extension = Path(filename).suffix.lower()
        if not extension:
            filename += ".txt"
            extension = ".txt"
        if extension in BLOCKED_OUTPUT_EXTENSIONS or extension in BINARY_ONLY_OUTPUT_EXTENSIONS or extension in {".app", ".pkg"}:
            raise ValueError("This file type is blocked or requires a dedicated reviewed binary generator.")
        encoded = content.encode("utf-8")
        if not encoded or len(encoded) > 1_000_000:
            raise ValueError("Text artifact must be between 1 byte and 1 MB.")
        review = review_code(filename, content)
        if not review["passed"]:
            raise ValueError("Generated file failed review: " + json.dumps(review["issues"], ensure_ascii=False))
        artifact_id = secrets.token_hex(16)
        (asset_directory() / (artifact_id + (extension or ".txt"))).write_bytes(encoded)
        result = {"id": artifact_id, "filename": filename, "name": filename, "bytes": len(encoded), "review": review, "download": "/v1/artifacts/" + artifact_id + "/" + filename}
        if extension in {".html", ".htm"}:
            result["preview_html"] = content
    elif name == "sandbox_exec":
        sandbox = MiniSandbox(os.getenv("LUQMIND_SANDBOX_DIR", "artifacts/sandbox"), identity)
        result = sandbox.execute(arguments.get("command", ""))
    elif name == "docker_terminal":
        command = arguments.get("command", "")
        if not isinstance(command, str) or not command.strip() or len(command) > 4000:
            raise ValueError("Docker command must contain 1 to 4000 characters.")
        runtime = str(arguments.get("runtime", "python")).lower()
        images = {"python": "python:3.12-alpine", "node": "node:22-alpine", "rust": "rust:1.85-alpine", "go": "golang:1.24-alpine"}
        if runtime not in images:
            raise ValueError("Choose a supported Docker runtime: python, node, rust or go.")
        image = os.getenv("LUQMIND_DOCKER_IMAGE" if runtime == "python" else "LUQMIND_" + runtime.upper() + "_DOCKER_IMAGE", images[runtime])
        docker_command = ["docker", "run", "--rm", "--network", "none", "--memory", "512m", "--cpus", "1", "--pids-limit", "128", "--read-only", "--tmpfs", "/tmp:rw,noexec,nosuid,size=64m", "--cap-drop", "ALL", "--security-opt", "no-new-privileges", "--user", str(os.getuid()) + ":" + str(os.getgid()), "-e", "HOME=/tmp", "-e", "TMPDIR=/tmp", "-v", str(root) + ":/workspace:rw", "-w", "/workspace", image, "sh", "-lc", command]
        try:
            run = subprocess.run(docker_command, capture_output=True, text=True, timeout=120, check=False, env={"PATH": os.getenv("PATH", ""), "LANG": "C.UTF-8", "HOME": os.getenv("HOME", "/tmp")})
        except FileNotFoundError:
            raise RuntimeError("Docker is not installed or the Docker daemon is unavailable on this gateway.") from None
        except subprocess.TimeoutExpired:
            raise RuntimeError("Docker command exceeded the 120 second limit.") from None
        result = {"exit_code": run.returncode, "stdout": run.stdout[-12000:], "stderr": run.stderr[-12000:], "network": "disabled", "workspace_only": True}
    elif name == "data_analyze_csv":
        result = analyze_csv_text(arguments.get("csv_text", ""))
    elif name == "sound_effect_generate":
        result = generate_sound_effect(arguments.get("prompt", ""), arguments.get("duration", 3.5))
        audio = base64.b64decode(result.get("audio_base64", ""), validate=True)
        audio_review = review_file(result.get("filename", "luqmind-sound-effect.wav"), audio)
        if not audio_review.get("passed"):
            raise ValueError("Generated WAV failed structural review: " + json.dumps(audio_review.get("issues", [])))
        artifact_id = secrets.token_hex(16)
        (asset_directory() / (artifact_id + ".wav")).write_bytes(audio)
        result["download"] = "/v1/artifacts/" + artifact_id + "/" + result.get("filename", "luqmind-sound-effect.wav")
        result["file_review"] = audio_review
    elif name == "project_create_zip":
        result = package_project(arguments.get("files"), arguments.get("name", "luqmind-project"))
    elif name.startswith("remote_"):
        result = call_remote_tool(name, arguments)
    elif name in {tool["name"] for tool in plugin_tools()}:
        result = run_plugin(name, arguments)
    else:
        raise ValueError("Unknown MCP tool: " + str(name))
    if isinstance(result, dict):
        result["qwen_tool_review"] = review_tool_output(name, result)
    return {"content": [{"type": "text", "text": json.dumps(result, ensure_ascii=False)}], "structuredContent": result, "isError": False}
