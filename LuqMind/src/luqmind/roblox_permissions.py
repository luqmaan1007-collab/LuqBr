import json
import os
import hashlib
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


def _user_permission_path():
    return Path(os.getenv("LUQMIND_ROBLOX_USER_PERMISSIONS","artifacts/roblox-user-permissions.json"))

def _user_permissions():
    path=_user_permission_path()
    try:
        value=json.loads(path.read_text(encoding="utf-8"))
        return value if isinstance(value,dict) else {}
    except (OSError,json.JSONDecodeError):
        return {}

def set_user_permission(identity,name,choice):
    if name not in ROBLOX_PERMISSIONS:
        raise ValueError("Unknown Roblox permission.")
    if choice not in {"once","always","deny"}:
        raise ValueError("choice must be once, always or deny.")
    key=hashlib.sha256(str(identity).encode()).hexdigest()[:32]
    data=_user_permissions()
    user=data.setdefault(key,{})
    if choice=="deny":
        user.pop(name,None)
    else:
        user[name]=choice
    path=_user_permission_path()
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(data,indent=2),encoding="utf-8")
    try: path.chmod(0o600)
    except OSError: pass
    return {"permission":name,"choice":choice,"granted":choice in {"once","always"}}

def _consume_user_permission(identity,name):
    key=hashlib.sha256(str(identity).encode()).hexdigest()[:32]
    data=_user_permissions()
    user=data.get(key,{})
    choice=user.get(name)
    if choice=="always":
        return True
    if choice=="once":
        user.pop(name,None)
        path=_user_permission_path()
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_text(json.dumps(data,indent=2),encoding="utf-8")
        try: path.chmod(0o600)
        except OSError: pass
        return True
    return False

def granted_permissions():
    try:
        value = json.loads(os.getenv("LUQMIND_ROBLOX_PERMISSIONS", "[]"))
    except json.JSONDecodeError:
        value = []
    return set(item for item in value if item in ROBLOX_PERMISSIONS) if isinstance(value, list) else set()

def permission_status(identity=None):
    granted = granted_permissions()
    user_grants = _user_permissions().get(hashlib.sha256(str(identity).encode()).hexdigest()[:32], {}) if identity else {}
    bridge = bool(os.getenv("LUQMIND_ROBLOX_BRIDGE_URL", "").strip())
    return {
        "permissions": [{"name": name, "description": description, "granted": name in granted or user_grants.get(name) in {"once", "always"}, "user_choice": user_grants.get(name, "operator" if name in granted else "not_granted"), "requires_studio_bridge": name != "execute_luau"} for name, description in ROBLOX_PERMISSIONS.items()],
        "studio_bridge_configured": bridge,
        "note": "Permissions are operator-configured. LuqMind cannot silently grant Roblox Studio permissions or bypass Studio security prompts."
    }

def execute_luau(source, identity):
    if "execute_luau" not in granted_permissions() and not _consume_user_permission(identity, "execute_luau"):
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
