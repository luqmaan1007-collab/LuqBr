import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROBLOX_PERMISSIONS = {
    "execute_luau": "Run Luau in an isolated CLI sandbox; this is not Roblox Studio execution.",
    "read_instances": "Read the Studio DataModel tree through an installed and connected bridge.",
    "create_instances": "Create approved Instances through the Studio bridge.",
    "edit_scripts": "Edit Script, LocalScript and ModuleScript source through the Studio bridge.",
    "delete_instances": "Delete selected Studio Instances through the Studio bridge.",
    "play_test": "Start a Studio play test through the Studio bridge.",
    "stop_test": "Stop a Studio play test through the Studio bridge.",
    "insert_assets": "Insert approved assets through the Studio bridge.",
    "read_script_source": "Read script source from Studio through the Studio bridge.",
    "write_script_source": "Write script source to Studio through the Studio bridge.",
    "http_bridge": "Allow the Studio plugin to communicate with the configured LuqMind bridge."
}

def granted_permissions():
    try:
        value = json.loads(os.getenv("LUQMIND_ROBLOX_PERMISSIONS", "[]"))
    except json.JSONDecodeError:
        value = []
    return set(item for item in value if item in ROBLOX_PERMISSIONS) if isinstance(value, list) else set()

def permission_status():
    granted = granted_permissions()
    bridge = bool(os.getenv("LUQMIND_ROBLOX_BRIDGE_URL", "").strip())
    return {
        "permissions": [{"name": name, "description": description, "granted": name in granted, "requires_studio_bridge": name != "execute_luau"} for name, description in ROBLOX_PERMISSIONS.items()],
        "studio_bridge_configured": bridge,
        "note": "Permissions are operator-configured. LuqMind cannot silently grant Roblox Studio permissions or bypass Studio security prompts."
    }

def execute_luau(source, identity):
    if "execute_luau" not in granted_permissions():
        raise PermissionError("execute_luau permission has not been granted by the server operator.")
    docker = shutil.which("docker")
    image = os.getenv("LUQMIND_LUAU_SANDBOX_IMAGE", "").strip()
    if not docker or not image:
        raise RuntimeError("Safe Luau execution requires Docker and LUQMIND_LUAU_SANDBOX_IMAGE. No host execution fallback is permitted.")
    if not isinstance(source, str) or not source.strip() or len(source.encode("utf-8")) > 100_000:
        raise ValueError("Luau source must contain 1 to 100 KB.")
    with tempfile.TemporaryDirectory(prefix="luqmind-luau-") as directory:
        root = Path(directory)
        script = root / "main.luau"
        script.write_text(source, encoding="utf-8")
        command = [docker, "run", "--rm", "--network", "none", "--read-only", "--memory", "256m", "--cpus", "1", "--pids-limit", "32", "--user", "65534:65534", "-v", str(root) + ":/work:ro", "-w", "/work", image, "luau", "/work/main.luau"]
        try:
            result = subprocess.run(command, capture_output=True, text=True, timeout=15, check=False, env={"PATH": os.getenv("PATH", "")})
        except subprocess.TimeoutExpired as exc:
            raise RuntimeError("Luau execution exceeded the 15 second limit.") from exc
        return {"exit_code": result.returncode, "stdout": result.stdout[-12000:], "stderr": result.stderr[-12000:], "runtime": "isolated-docker-luau"}
