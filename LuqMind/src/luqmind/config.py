from dataclasses import dataclass
import os
from urllib.parse import urlparse

@dataclass(frozen=True)
class Config:
    api_base_url: str
    api_key: str
    model: str
    timeout_seconds: float
    memory_path: str

    @classmethod
    def from_env(cls):
        base = os.getenv("LUQMIND_API_BASE_URL", "").strip().rstrip("/")
        key = os.getenv("LUQMIND_API_KEY", "").strip()
        model = os.getenv("LUQMIND_MODEL", "").strip()
        timeout = float(os.getenv("LUQMIND_TIMEOUT_SECONDS", "45"))
        memory_path = os.getenv("LUQMIND_MEMORY_PATH", "~/.luqmind/memory.sqlite3")
        if timeout <= 0 or timeout > 300:
            raise ValueError("LUQMIND_TIMEOUT_SECONDS must be between 0 and 300")
        if base:
            parsed = urlparse(base)
            local_http = parsed.hostname in {"localhost", "127.0.0.1", "::1"}
            if parsed.scheme != "https" and not (parsed.scheme == "http" and local_http):
                raise ValueError("API base URL must use HTTPS (HTTP is allowed only for localhost)")
            if not parsed.netloc:
                raise ValueError("API base URL is invalid")
        return cls(base, key, model, timeout, os.path.expanduser(memory_path))

    @property
    def api_ready(self):
        return bool(self.api_base_url and self.api_key and self.model)
