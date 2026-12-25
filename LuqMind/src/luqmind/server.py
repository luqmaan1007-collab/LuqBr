import hashlib
import hmac
import json
import os
import secrets
import sqlite3
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

from .api import APIError, OpenAICompatibleClient
from .config import Config

MAX_BODY = 2_000_000
PUBLIC_MODEL = "luqmind-v1"

class KeyStore:
    def __init__(self, path):
        self.path = str(Path(path).expanduser())
        Path(self.path).parent.mkdir(parents=True, exist_ok=True)
        with self._connect() as db:
            db.execute("CREATE TABLE IF NOT EXISTS api_keys (id TEXT PRIMARY KEY, name TEXT NOT NULL, prefix TEXT NOT NULL, digest TEXT NOT NULL UNIQUE, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)")

    def _connect(self):
        db = sqlite3.connect(self.path, timeout=10)
        db.row_factory = sqlite3.Row
        return db

    def create(self, name):
        key = "lm_" + secrets.token_urlsafe(32)
        key_id = str(uuid.uuid4())
        digest = hashlib.sha256(key.encode()).hexdigest()
        with self._connect() as db:
            db.execute("INSERT INTO api_keys (id, name, prefix, digest) VALUES (?, ?, ?, ?)", (key_id, name, key[:11], digest))
        return {"id": key_id, "name": name, "key": key, "prefix": key[:11]}

    def valid(self, key):
        digest = hashlib.sha256(key.encode()).hexdigest()
        with self._connect() as db:
            return db.execute("SELECT 1 FROM api_keys WHERE digest = ?", (digest,)).fetchone() is not None

    def list(self):
        with self._connect() as db:
            rows = db.execute("SELECT id, name, prefix, created_at FROM api_keys ORDER BY created_at DESC").fetchall()
        return [dict(row) for row in rows]

    def revoke(self, key_id):
        with self._connect() as db:
            cursor = db.execute("DELETE FROM api_keys WHERE id = ?", (key_id,))
            return cursor.rowcount == 1

class LuqMindHTTPServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True

class Handler(BaseHTTPRequestHandler):
    server_version = "LuqMindAPI/1.1"

    def log_message(self, format_string, *args):
        if os.getenv("LUQMIND_ACCESS_LOG", "0") == "1":
            super().log_message(format_string, *args)

    def _json(self, status, payload):
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Access-Control-Allow-Origin", os.getenv("LUQMIND_CORS_ORIGIN", "null"))
        self.send_header("Vary", "Origin")
        self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, DELETE, OPTIONS")
        self.end_headers()
        if status != 204:
            self.wfile.write(body)

    def do_OPTIONS(self):
        self._json(204, {})

    def _bearer(self):
        supplied = self.headers.get("Authorization", "")
        return supplied[7:].strip() if supplied.startswith("Bearer ") else ""

    def _authorized(self):
        key = self._bearer()
        if not key:
            return False
        legacy = getattr(self.server, "api_key", "")
        if legacy and hmac.compare_digest(key, legacy):
            return True
        store = getattr(self.server, "key_store", None)
        return bool(store and store.valid(key))

    def _admin_authorized(self):
        expected = getattr(self.server, "admin_key", "")
        supplied = self._bearer()
        return bool(expected and supplied and hmac.compare_digest(supplied, expected))

    def _read_json(self):
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            raise ValueError("Invalid Content-Length")
        if length <= 0 or length > MAX_BODY:
            raise OverflowError("Request body must be between 1 byte and 2 MB")
        try:
            payload = json.loads(self.rfile.read(length).decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            raise ValueError("Body must be valid UTF-8 JSON")
        if not isinstance(payload, dict):
            raise ValueError("JSON body must be an object")
        return payload

    def _admin_required(self):
        if not self._admin_authorized():
            self._json(401, {"error": {"message": "Admin key required", "type": "authentication_error"}})
            return False
        if not getattr(self.server, "key_store", None):
            self._json(503, {"error": {"message": "API key storage is not configured", "type": "server_error"}})
            return False
        return True

    def do_GET(self):
        path = urlparse(self.path).path
        if path == "/health":
            self._json(200, {"status": "ok", "service": "luqmind-api"})
            return
        if path == "/v1/keys":
            if not self._admin_required():
                return
            self._json(200, {"object": "list", "data": self.server.key_store.list()})
            return
        if not self._authorized():
            self._json(401, {"error": {"message": "Invalid or missing API key", "type": "authentication_error"}})
            return
        if path == "/v1/models":
            self._json(200, {"object": "list", "data": [{
                "id": PUBLIC_MODEL,
                "object": "model",
                "owned_by": "luqmind",
                "capabilities": ["chat.completions"],
                "parameter_target": 7_000_000_000_000,
                "trained_parameter_count": None,
                "training_token_target": 500_000_000_000,
                "verified_training_tokens": 0
            }]})
            return
        self._json(404, {"error": {"message": "Not found", "type": "not_found"}})

    def do_POST(self):
        path = urlparse(self.path).path
        if path == "/v1/keys":
            if not self._admin_required():
                return
            try:
                payload = self._read_json()
            except OverflowError as exc:
                self._json(413, {"error": {"message": str(exc), "type": "invalid_request_error"}})
                return
            except ValueError as exc:
                self._json(400, {"error": {"message": str(exc), "type": "invalid_request_error"}})
                return
            name = payload.get("name")
            if not isinstance(name, str) or not name.strip() or len(name.strip()) > 80:
                self._json(400, {"error": {"message": "name must contain 1 to 80 characters", "type": "invalid_request_error"}})
                return
            self._json(201, self.server.key_store.create(name.strip()))
            return
        if path != "/v1/chat/completions":
            self._json(404, {"error": {"message": "Not found", "type": "not_found"}})
            return
        if not self._authorized():
            self._json(401, {"error": {"message": "Invalid or missing API key", "type": "authentication_error"}})
            return
        try:
            payload = self._read_json()
        except OverflowError as exc:
            self._json(413, {"error": {"message": str(exc), "type": "invalid_request_error"}})
            return
        except ValueError as exc:
            self._json(400, {"error": {"message": str(exc), "type": "invalid_request_error"}})
            return
        messages = payload.get("messages")
        if not isinstance(messages, list) or not messages or len(messages) > 100:
            self._json(400, {"error": {"message": "messages must be a non-empty array with at most 100 entries", "type": "invalid_request_error"}})
            return
        normalized = []
        for message in messages:
            if not isinstance(message, dict) or message.get("role") not in {"system", "user", "assistant"} or not isinstance(message.get("content"), str):
                self._json(400, {"error": {"message": "Each message needs a supported role and string content", "type": "invalid_request_error"}})
                return
            normalized.append({"role": message["role"], "content": message["content"]})
        if payload.get("stream", False):
            self._json(400, {"error": {"message": "Streaming is not supported in this release; set stream=false", "type": "invalid_request_error"}})
            return
        try:
            answer = self.server.client.chat(normalized)
        except APIError as exc:
            self._json(502, {"error": {"message": str(exc), "type": "upstream_error"}})
            return
        except Exception:
            self._json(500, {"error": {"message": "Internal inference gateway error", "type": "internal_error"}})
            return
        self._json(200, {
            "id": "chatcmpl-luqmind",
            "object": "chat.completion",
            "created": 0,
            "model": PUBLIC_MODEL,
            "choices": [{"index": 0, "message": {"role": "assistant", "content": answer}, "finish_reason": "stop"}]
        })

    def do_DELETE(self):
        path = urlparse(self.path).path
        if not path.startswith("/v1/keys/"):
            self._json(404, {"error": {"message": "Not found", "type": "not_found"}})
            return
        if not self._admin_required():
            return
        key_id = path.removeprefix("/v1/keys/").strip()
        if not key_id or "/" in key_id or not self.server.key_store.revoke(key_id):
            self._json(404, {"error": {"message": "API key not found", "type": "not_found"}})
            return
        self._json(200, {"revoked": True, "id": key_id})

def main():
    config = Config.from_env()
    admin_key = os.getenv("LUQMIND_ADMIN_KEY", "").strip()
    if len(admin_key) < 32:
        raise SystemExit("Set LUQMIND_ADMIN_KEY to a random secret of at least 32 characters.")
    if not config.api_ready:
        raise SystemExit("Set LUQMIND_API_BASE_URL, LUQMIND_API_KEY, and LUQMIND_MODEL for inference.")
    host = os.getenv("LUQMIND_BIND_HOST", "127.0.0.1")
    port = int(os.getenv("LUQMIND_PORT", "8787"))
    if not 1 <= port <= 65535:
        raise SystemExit("LUQMIND_PORT must be between 1 and 65535.")
    key_path = os.getenv("LUQMIND_KEYS_PATH", "~/.luqmind/api_keys.sqlite3")
    server = LuqMindHTTPServer((host, port), Handler)
    server.api_key = os.getenv("LUQMIND_SERVER_API_KEY", "").strip()
    server.admin_key = admin_key
    server.key_store = KeyStore(key_path)
    server.client = OpenAICompatibleClient(config)
    print(f"LuqMind API listening on http://{host}:{port}")
    print("API: /v1/chat/completions | Models: /v1/models | Keys: /v1/keys | Health: /health")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()

if __name__ == "__main__":
    main()
