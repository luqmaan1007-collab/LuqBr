import base64
import io
import json
import os
import re
import zipfile
from pathlib import Path
from urllib.parse import urlparse
from urllib.error import HTTPError
from urllib.request import Request, urlopen

MAX_PLUGIN_ZIP = 5_000_000
MAX_PLUGIN_FILES = 50
REGISTRY_VERSION = 1

def _root():
    path = Path(os.getenv("LUQMIND_PLUGIN_STORE", "artifacts/plugin-store")).expanduser()
    path.mkdir(parents=True, exist_ok=True)
    return path

def _registry_path():
    return _root() / "registry.json"

def _load():
    path = _registry_path()
    if not path.exists():
        return {"installed": {}, "connections": {}}
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
        if isinstance(value, dict) and isinstance(value.get("installed"), dict) and isinstance(value.get("connections"), dict):
            return value
    except (OSError, json.JSONDecodeError):
        pass
    return {"installed": {}, "connections": {}}

def _save(value):
    path = _registry_path()
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(value, indent=2), encoding="utf-8")
    try:
        os.chmod(temp, 0o600)
    except OSError:
        pass
    temp.replace(path)

def _valid_id(value):
    if not isinstance(value, str) or not re.fullmatch(r"[a-z][a-z0-9-]{2,47}", value):
        raise ValueError("Plugin id must use 3-48 lowercase letters, digits or hyphens.")
    return value

def _validate_manifest(manifest):
    if not isinstance(manifest, dict):
        raise ValueError("manifest.json must contain a JSON object.")
    if manifest.get("manifest_version") != 1:
        raise ValueError("Only manifest_version 1 is supported.")
    plugin_id = _valid_id(manifest.get("id"))
    name, version, description = manifest.get("name"), manifest.get("version"), manifest.get("description")
    if not all(isinstance(v, str) and v.strip() for v in (name, version, description)):
        raise ValueError("manifest.json requires non-empty name, version and description.")
    if len(name) > 80 or len(description) > 500 or len(version) > 40:
        raise ValueError("Manifest metadata exceeds allowed lengths.")
    kind = manifest.get("type", "mcp")
    if kind not in {"mcp", "studio"}:
        raise ValueError("Plugin type must be mcp or studio.")
    return {"manifest_version": 1, "id": plugin_id, "name": name.strip(), "version": version.strip(), "description": description.strip(), "type": kind, "server": manifest.get("server", {}) if isinstance(manifest.get("server", {}), dict) else {}}

def _validate_url(url):
    parsed = urlparse(str(url or "").strip())
    if parsed.scheme != "https" and not (os.getenv("LUQMIND_ALLOW_INSECURE_MCP") == "1" and parsed.scheme == "http" and parsed.hostname in {"127.0.0.1", "localhost"}):
        raise ValueError("MCP URL must use HTTPS. Local HTTP is allowed only with LUQMIND_ALLOW_INSECURE_MCP=1.")
    if not parsed.hostname or parsed.username or parsed.password or parsed.fragment:
        raise ValueError("MCP URL must be an absolute endpoint without credentials or fragments.")
    host = parsed.hostname.lower()
    if host in {"localhost", "localhost.localdomain"} and not (os.getenv("LUQMIND_ALLOW_INSECURE_MCP") == "1"):
        raise ValueError("Localhost MCP endpoints are disabled.")
    return str(url).strip().rstrip("/")

def catalog():
    return [
        {"id":"luqmind-mesh-lab","name":"LuqBot Mesh Learning","version":"0.2.0","description":"Built-in learned polygon mesh generator, OBJ/MTL and optional Blender exports.","type":"builtin","installed":True,"connected":True,"connectable":False},
        {"id":"roblox-studio-bridge","name":"Roblox Studio Bridge","version":"1.0.0","description":"Prebuilt Studio plugin for inserting LuqBot scenes into Workspace. Requires Studio HTTP requests enabled.","type":"studio","installed":True,"connected":False,"connectable":True,"download":"/v1/plugins/roblox-studio-bridge.zip"},
        {"id":"github-mcp","name":"GitHub MCP","version":"1.0.0","description":"Connect a GitHub-compatible MCP server URL and its access token to expose repository tools.","type":"mcp","installed":True,"connected":False,"connectable":True},
        {"id":"blender-mcp","name":"Blender MCP","version":"1.0.0","description":"Connect a Blender MCP server URL to control an explicitly running Blender bridge.","type":"mcp","installed":True,"connected":False,"connectable":True},
        {"id":"custom-mcp","name":"Custom MCP Server","version":"1.0.0","description":"Connect any HTTPS MCP server that supports JSON-RPC tools/list and tools/call.","type":"mcp","installed":True,"connected":False,"connectable":True}
    ]

def install_zip(encoded):
    if not isinstance(encoded, str) or len(encoded) > MAX_PLUGIN_ZIP * 2:
        raise ValueError("Plugin ZIP must be base64 and no larger than 5 MB.")
    try:
        raw = base64.b64decode(encoded, validate=True)
    except Exception as exc:
        raise ValueError("Plugin ZIP is not valid base64.") from exc
    if len(raw) > MAX_PLUGIN_ZIP:
        raise ValueError("Plugin ZIP exceeds 5 MB.")
    try:
        archive = zipfile.ZipFile(io.BytesIO(raw))
    except zipfile.BadZipFile as exc:
        raise ValueError("Upload must be a valid ZIP archive.") from exc
    entries = archive.infolist()
    if len(entries) > MAX_PLUGIN_FILES:
        raise ValueError("Plugin ZIP contains too many files.")
    manifest_entry = None
    for entry in entries:
        name = entry.filename.replace("\\", "/")
        parts = Path(name).parts
        if name.startswith("/") or any(part in {"", ".", ".."} for part in parts) or entry.is_dir():
            if entry.is_dir():
                continue
            raise ValueError("ZIP contains an unsafe path.")
        if entry.file_size > 1_000_000:
            raise ValueError("A plugin file exceeds 1 MB.")
        if name == "manifest.json":
            manifest_entry = entry
    if manifest_entry is None:
        raise ValueError("Plugin ZIP must contain manifest.json at its root.")
    try:
        manifest = _validate_manifest(json.loads(archive.read(manifest_entry).decode("utf-8")))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise ValueError("manifest.json must be valid UTF-8 JSON.") from exc
    total_size = sum(entry.file_size for entry in entries)
    if total_size > 10_000_000:
        raise ValueError("Plugin ZIP expands beyond the 10 MB limit.")
    for entry in entries:
        mode = (entry.external_attr >> 16) & 0o170000
        if mode == 0o120000:
            raise ValueError("Plugin ZIP may not contain symbolic links.")
    root = _root() / manifest["id"]
    root.mkdir(parents=True, exist_ok=True)
    for entry in entries:
        if entry.is_dir():
            continue
        name = entry.filename.replace("\\", "/")
        destination = root.joinpath(*Path(name).parts)
        destination.parent.mkdir(parents=True, exist_ok=True)
        if name == "manifest.json":
            destination.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        else:
            destination.write_bytes(archive.read(entry))
    registry = _load()
    registry["installed"][manifest["id"]] = manifest
    _save(registry)
    return {"installed": True, "plugin": manifest, "executed_code": False, "note":"ZIP manifests are declarative. Python or Lua files inside plugin ZIPs are never executed by the gateway."}

def _oauth_metadata(endpoint, challenge):
    parsed = urlparse(endpoint)
    origin = parsed.scheme + "://" + parsed.netloc
    marker = 'resource_metadata="'
    start = (challenge or "").find(marker)
    resource_url = ""
    if start >= 0:
        start += len(marker)
        end = challenge.find('"', start)
        if end > start:
            resource_url = challenge[start:end]
    if not resource_url:
        resource_url = origin + "/.well-known/oauth-protected-resource"
    result = {"resource_metadata_url": resource_url, "authorization_servers": []}
    try:
        with urlopen(Request(resource_url, headers={"Accept":"application/json"}), timeout=8) as response:
            metadata = json.loads(response.read(100_000).decode("utf-8"))
        servers = metadata.get("authorization_servers", [])
        if isinstance(servers, list):
            result["authorization_servers"] = servers
        if servers:
            auth = urlparse(servers[0])
            discovery = auth.scheme + "://" + auth.netloc + "/.well-known/oauth-authorization-server"
            try:
                with urlopen(Request(discovery, headers={"Accept":"application/json"}), timeout=8) as response:
                    result["authorization_metadata"] = json.loads(response.read(100_000).decode("utf-8"))
            except Exception:
                pass
    except Exception:
        pass
    return result

def _request_mcp(connection, method, params, request_id=2):
    headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
    if connection.get("token"):
        headers["Authorization"] = "Bearer " + connection["token"]
    if connection.get("session_id"):
        headers["Mcp-Session-Id"] = connection["session_id"]
    if connection.get("protocol_version"):
        headers["MCP-Protocol-Version"] = connection["protocol_version"]
    payload = {"jsonrpc": "2.0", "id": request_id, "method": method, "params": params}
    request = Request(connection["url"], data=json.dumps(payload).encode(), headers=headers, method="POST")
    with urlopen(request, timeout=60) as response:
        raw = response.read(4_000_000).decode("utf-8")
        session_id = response.headers.get("Mcp-Session-Id") or connection.get("session_id")
        content_type = response.headers.get("Content-Type", "")
    if "text/event-stream" in content_type:
        messages = []
        for block in raw.replace("\r\n", "\n").split("\n\n"):
            data_lines = [line[5:].strip() for line in block.splitlines() if line.startswith("data:")]
            if data_lines:
                try:
                    messages.append(json.loads("\n".join(data_lines)))
                except json.JSONDecodeError:
                    continue
        result = next((item for item in reversed(messages) if isinstance(item, dict) and (item.get("id") == request_id or "error" in item)), None)
        if result is None:
            raise ValueError("MCP server sent no JSON-RPC response in its event stream.")
    else:
        result = json.loads(raw) if raw.strip() else {}
    if not isinstance(result, dict):
        raise ValueError("MCP server returned an invalid JSON-RPC response.")
    if "error" in result:
        raise RuntimeError(str(result["error"].get("message", "Remote MCP error")))
    return result.get("result", {}), session_id

def _notify_mcp(connection, method, params):
    headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
    if connection.get("token"):
        headers["Authorization"] = "Bearer " + connection["token"]
    if connection.get("session_id"):
        headers["Mcp-Session-Id"] = connection["session_id"]
    if connection.get("protocol_version"):
        headers["MCP-Protocol-Version"] = connection["protocol_version"]
    payload = {"jsonrpc": "2.0", "method": method, "params": params}
    request = Request(connection["url"], data=json.dumps(payload).encode(), headers=headers, method="POST")
    with urlopen(request, timeout=20) as response:
        session_id = response.headers.get("Mcp-Session-Id")
        response.read(100_000)
    return session_id or connection.get("session_id")

def connect(plugin_id, url, token=""):
    plugin_id = _valid_id(plugin_id)
    registry = _load()
    if plugin_id not in registry["installed"] and plugin_id not in {"github-mcp", "blender-mcp", "custom-mcp"}:
        raise ValueError("Install the plugin manifest before connecting it.")
    endpoint = _validate_url(url)
    if not isinstance(token, str) or len(token) > 4096:
        raise ValueError("MCP bearer token is too long.")
    connection = {"url": endpoint, "token": token}
    protocol_version = "2025-03-26"
    try:
        result, session_id = _request_mcp(connection, "initialize", {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "LuqBot", "version": "1.0.0"}}, 1)
    except Exception as first_error:
        protocol_version = "2024-11-05"
        try:
            result, session_id = _request_mcp(connection, "initialize", {"protocolVersion": "2024-11-05", "capabilities": {}, "clientInfo": {"name": "LuqBot", "version": "1.0.0"}}, 1)
        except Exception:
            raise RuntimeError("MCP initialize failed for protocol versions 2025-03-26 and 2024-11-05: " + str(first_error)) from first_error
    if not isinstance(result, dict) or not isinstance(result.get("serverInfo"), dict):
        raise ValueError("MCP endpoint did not return valid serverInfo during initialize.")
    connection["session_id"] = session_id
    connection["protocol_version"] = protocol_version
    registry["connections"][plugin_id] = connection
    _save(registry)
    try:
        connection["session_id"] = _notify_mcp(connection, "notifications/initialized", {})
    except Exception:
        pass
    tools, refreshed_session = _request_mcp(connection, "tools/list", {}, 3)
    if refreshed_session:
        connection["session_id"] = refreshed_session
        registry["connections"][plugin_id] = connection
        _save(registry)
    return {"connected": True, "plugin_id": plugin_id, "server": result.get("serverInfo", {}), "url": endpoint, "tools_available": len(tools.get("tools", [])) if isinstance(tools, dict) else 0}

def disconnect(plugin_id):
    registry = _load()
    existed = registry["connections"].pop(_valid_id(plugin_id), None) is not None
    _save(registry)
    return {"disconnected": existed, "plugin_id": plugin_id}

def _remote_call(connection, method, params):
    result, session_id = _request_mcp(connection, method, params, 2)
    if session_id and session_id != connection.get("session_id"):
        connection["session_id"] = session_id
        registry = _load()
        for plugin_id, saved in registry["connections"].items():
            if saved.get("url") == connection.get("url"):
                saved["session_id"] = session_id
        _save(registry)
    return result

def bridge_zip_bytes():
    from io import BytesIO
    from zipfile import ZIP_DEFLATED, ZipFile
    source = Path(__file__).resolve().parents[2] / "roblox" / "LuqMindStudioBridge.plugin.lua"
    if not source.is_file():
        raise FileNotFoundError("Prebuilt Roblox Studio bridge plugin is missing from this deployment.")
    manifest = {"manifest_version":1,"id":"roblox-studio-bridge","name":"LuqBot Roblox Studio Bridge","version":"1.0.0","description":"Connect Roblox Studio to the LuqBot MCP gateway.","type":"studio","server":{}}
    output = BytesIO()
    with ZipFile(output,"w",ZIP_DEFLATED) as archive:
        archive.writestr("manifest.json",json.dumps(manifest,indent=2))
        archive.write(source,"LuqBotStudioBridge.plugin.lua")
    return output.getvalue()

def _bootstrap_environment_connections():
    configured = (
        ("github-mcp", "LUQMIND_GITHUB_MCP_URL", "LUQMIND_GITHUB_MCP_TOKEN"),
        ("blender-mcp", "LUQMIND_BLENDER_MCP_URL", "LUQMIND_BLENDER_MCP_TOKEN"),
        ("custom-mcp", "LUQMIND_CUSTOM_MCP_URL", "LUQMIND_CUSTOM_MCP_TOKEN")
    )
    registry = _load()
    for plugin_id, url_name, token_name in configured:
        endpoint = os.getenv(url_name, "").strip()
        if endpoint and plugin_id not in registry["connections"]:
            try:
                connect(plugin_id, endpoint, os.getenv(token_name, ""))
            except Exception:
                continue

def status():
    _bootstrap_environment_connections()
    registry = _load()
    values = []
    for item in catalog():
        row = dict(item)
        row["connected"] = row["id"] in registry["connections"] if row["type"] in {"mcp","studio"} else row["connected"]
        values.append(row)
    for plugin_id, manifest in registry["installed"].items():
        if plugin_id not in {x["id"] for x in values}:
            values.append({**manifest,"installed":True,"connected":plugin_id in registry["connections"],"connectable":manifest["type"]=="mcp"})
    return {"plugins":values}

def remote_tools():
    _bootstrap_environment_connections()
    registry = _load()
    result = []
    for plugin_id, connection in registry["connections"].items():
        try:
            cursor = None
            for _ in range(20):
                params = {"cursor": cursor} if cursor else {}
                listing = _remote_call(connection, "tools/list", params)
                tools = listing.get("tools", []) if isinstance(listing, dict) else []
                for tool in tools:
                    name = tool.get("name") if isinstance(tool, dict) else None
                    if not isinstance(name, str) or not re.fullmatch(r"[a-zA-Z0-9_.-]{1,80}", name):
                        continue
                    schema = tool.get("inputSchema", {"type": "object", "properties": {}})
                    if not isinstance(schema, dict) or schema.get("type") != "object":
                        schema = {"type": "object", "properties": {}}
                    result.append({"name":"remote_"+plugin_id.replace("-","_")+"__"+name,"description":"Remote MCP "+plugin_id+": "+str(tool.get("description",""))[:500],"inputSchema":schema})
                cursor = listing.get("nextCursor") if isinstance(listing, dict) else None
                if not cursor:
                    break
        except Exception:
            continue
    return result

def call_remote_tool(tool_name, arguments):
    registry = _load()
    for plugin_id, connection in registry["connections"].items():
        prefix = "remote_"+plugin_id.replace("-","_")+"__"
        if tool_name.startswith(prefix):
            remote_name = tool_name[len(prefix):]
            result = _remote_call(connection, "tools/call", {"name":remote_name,"arguments":arguments})
            if isinstance(result, dict) and result.get("isError"):
                details = result.get("content", [])
                message = " ".join(str(item.get("text", "")) for item in details if isinstance(item, dict))
                raise RuntimeError(message or "Remote MCP tool reported an error.")
            return result
    raise ValueError("Remote MCP tool is no longer connected.")
