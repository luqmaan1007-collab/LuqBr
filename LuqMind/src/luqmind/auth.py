import hashlib
import hmac
import secrets
import sqlite3
import time
import uuid
from pathlib import Path

class AuthStore:
    def __init__(self, path):
        self.path = str(Path(path).expanduser())
        Path(self.path).parent.mkdir(parents=True, exist_ok=True)
        with self._connect() as db:
            db.execute("CREATE TABLE IF NOT EXISTS users (id TEXT PRIMARY KEY, username TEXT NOT NULL UNIQUE, salt BLOB NOT NULL, password_hash BLOB NOT NULL, created_at INTEGER NOT NULL)")
            db.execute("CREATE TABLE IF NOT EXISTS sessions (token_hash TEXT PRIMARY KEY, user_id TEXT NOT NULL, expires_at INTEGER NOT NULL)")

    def _connect(self):
        db = sqlite3.connect(self.path, timeout=10)
        db.row_factory = sqlite3.Row
        return db

    def _derive(self, password, salt):
        return hashlib.scrypt(password.encode("utf-8"), salt=salt, n=2**14, r=8, p=1, dklen=64)

    def register(self, username, password):
        username = str(username).strip()
        if not 3 <= len(username) <= 32 or not all(c.isalnum() or c in "_-" for c in username):
            raise ValueError("Username must be 3-32 letters, numbers, _ or -")
        if not isinstance(password, str) or not 10 <= len(password) <= 256:
            raise ValueError("Password must contain 10-256 characters")
        salt = secrets.token_bytes(16)
        digest = self._derive(password, salt)
        user_id = str(uuid.uuid4())
        try:
            with self._connect() as db:
                db.execute("INSERT INTO users (id, username, salt, password_hash, created_at) VALUES (?, ?, ?, ?, ?)", (user_id, username.lower(), salt, digest, int(time.time())))
        except sqlite3.IntegrityError as exc:
            raise ValueError("Username is already registered") from exc
        return self._session(user_id, username)

    def login(self, username, password):
        with self._connect() as db:
            row = db.execute("SELECT id, username, salt, password_hash FROM users WHERE username = ?", (str(username).strip().lower(),)).fetchone()
        if not row or not hmac.compare_digest(self._derive(str(password), row["salt"]), row["password_hash"]):
            raise ValueError("Account or password not recognized. If this started after a redeployment, the gateway may have lost its account database; redeploy with persistent storage before creating a replacement account.")
        return self._session(row["id"], row["username"])

    def _session(self, user_id, username):
        token = "lms_" + secrets.token_urlsafe(36)
        digest = hashlib.sha256(token.encode()).hexdigest()
        with self._connect() as db:
            db.execute("INSERT INTO sessions (token_hash, user_id, expires_at) VALUES (?, ?, ?)", (digest, user_id, int(time.time()) + 30 * 86400))
        return {"token": token, "user": {"id": user_id, "username": username}, "expires_in": 2592000}

    def valid(self, token):
        if not token.startswith("lms_"):
            return False
        digest = hashlib.sha256(token.encode()).hexdigest()
        with self._connect() as db:
            row = db.execute("SELECT expires_at FROM sessions WHERE token_hash = ?", (digest,)).fetchone()
            if not row:
                return False
            if row["expires_at"] < int(time.time()):
                db.execute("DELETE FROM sessions WHERE token_hash = ?", (digest,))
                return False
            return True

    def user(self, token):
        digest = hashlib.sha256(token.encode()).hexdigest()
        with self._connect() as db:
            row = db.execute("SELECT users.id, users.username FROM sessions JOIN users ON users.id=sessions.user_id WHERE sessions.token_hash=? AND sessions.expires_at>=?", (digest, int(time.time()))).fetchone()
        return dict(row) if row else None
