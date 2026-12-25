import hmac
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

from .api import APIError, OpenAICompatibleClient
from .config import Config

MAX_BODY = 2_000_000
PUBLIC_MODEL = "luqmind-v1"

class LuqMindHTTPServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True

class Handler(BaseHTTPRequestHandler):
    server_version = "LuqMindAPI/1.0"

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
        self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self):
        self._json(204, {})

    def _authorized(self):
        expected = self.server.api_key
        supplied = self.headers.get("Authorization", "")
        if not supplied.startswith("Bearer "):
            return False
        return hmac.compare_digest(supplied[7:].strip(), expected)

    def do_GET(self):
        path = urlparse(self.path).path
        if path == "/health":
            self._json(200, {"status": "ok", "service": "luqmind-api"})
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
        if path != "/v1/chat/completions":
            self._json(404, {"error": {"message": "Not found", "type": "not_found"}})
            return
        if not self._authorized():
            self._json(401, {"error": {"message": "Invalid or missing API key", "type": "authentication_error"}})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self._json(400, {"error": {"message": "Invalid Content-Length", "type": "invalid_request_error"}})
            return
        if length <= 0 or length > MAX_BODY:
            self._json(413, {"error": {"message": "Request body must be between 1 byte and 2 MB", "type": "invalid_request_error"}})
            return
        try:
            payload = json.loads(self.rfile.read(length).decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            self._json(400, {"error": {"message": "Body must be valid UTF-8 JSON", "type": "invalid_request_error"}})
            return
        messages = payload.get("messages") if isinstance(payload, dict) else None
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
            "choices": [{
                "index": 0,
                "message": {"role": "assistant", "content": answer},
                "finish_reason": "stop"
            }]
        })

def main():
    config = Config.from_env()
    server_key = os.getenv("LUQMIND_SERVER_API_KEY", "").strip()
    if len(server_key) < 24:
        raise SystemExit("Set LUQMIND_SERVER_API_KEY to a random secret of at least 24 characters.")
    if not config.api_ready:
        raise SystemExit("Set LUQMIND_API_BASE_URL, LUQMIND_API_KEY, and LUQMIND_MODEL for inference.")
    host = os.getenv("LUQMIND_BIND_HOST", "127.0.0.1")
    port = int(os.getenv("LUQMIND_PORT", "8787"))
    if not 1 <= port <= 65535:
        raise SystemExit("LUQMIND_PORT must be between 1 and 65535.")
    server = LuqMindHTTPServer((host, port), Handler)
    server.api_key = server_key
    server.client = OpenAICompatibleClient(config)
    print(f"LuqMind API listening on http://{host}:{port}")
    print("API: /v1/chat/completions | Models: /v1/models | Health: /health")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()

if __name__ == "__main__":
    main()
