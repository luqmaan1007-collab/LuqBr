import importlib.util
import os
import re
from pathlib import Path

def _plugin_root():
    configured = os.getenv("LUQMIND_PLUGIN_DIR", "").strip()
    if configured:
        return Path(configured).expanduser().resolve()
    source_root = Path(__file__).resolve().parents[2] / "plugins"
    if source_root.is_dir():
        return source_root
    working_root = Path.cwd() / "plugins"
    return working_root

def load_plugins():
    if os.getenv("LUQMIND_ENABLE_LOCAL_PLUGINS", "0") != "1":
        return {}
    root = _plugin_root()
    if not root.is_dir():
        return {}
    plugins = {}
    for path in sorted(root.glob("*.py"))[:100]:
        if path.name.startswith("_") or path.stat().st_size > 100_000:
            continue
        spec = importlib.util.spec_from_file_location("luqmind_plugin_" + path.stem, path)
        if spec is None or spec.loader is None:
            continue
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        manifest = getattr(module, "PLUGIN", None)
        handler = getattr(module, "run", None)
        if not isinstance(manifest, dict) or not callable(handler):
            continue
        name = manifest.get("name")
        schema = manifest.get("inputSchema")
        description = manifest.get("description")
        if not isinstance(name, str) or not re.fullmatch(r"[a-z][a-z0-9_]{2,63}", name):
            continue
        if not isinstance(schema, dict) or schema.get("type") != "object" or not isinstance(description, str):
            continue
        if name in plugins:
            raise ValueError("Duplicate plugin tool name: " + name)
        plugins[name] = {"manifest": manifest, "handler": handler}
    return plugins

def plugin_tools():
    return [
        {"name": name, "description": item["manifest"]["description"], "inputSchema": item["manifest"]["inputSchema"]}
        for name, item in load_plugins().items()
    ]

def run_plugin(name, arguments):
    plugin = load_plugins().get(name)
    if plugin is None:
        raise ValueError("Plugin is not installed or local plugins are disabled")
    if not isinstance(arguments, dict):
        raise ValueError("Plugin arguments must be an object")
    result = plugin["handler"](arguments, {"workspace": os.getenv("LUQMIND_PLUGIN_WORKSPACE", "artifacts/plugin-workspace")})
    if not isinstance(result, dict):
        raise ValueError("Plugin must return an object")
    return result
