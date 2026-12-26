import json
import re
import sqlite3
import time
import uuid
from pathlib import Path


class ConversationStore:
    def __init__(self, path):
        self.path = str(Path(path).expanduser())
        Path(self.path).parent.mkdir(parents=True, exist_ok=True)
        with self._connect() as db:
            db.execute("""
                CREATE TABLE IF NOT EXISTS conversations (
                    id TEXT PRIMARY KEY,
                    user_id TEXT NOT NULL,
                    title TEXT NOT NULL,
                    messages_json TEXT NOT NULL,
                    created_at INTEGER NOT NULL,
                    updated_at INTEGER NOT NULL
                )
            """)
            db.execute("CREATE INDEX IF NOT EXISTS conversations_user_updated ON conversations(user_id, updated_at DESC)")

    def _connect(self):
        db = sqlite3.connect(self.path, timeout=15)
        db.row_factory = sqlite3.Row
        return db

    def save(self, user_id, conversation_id, messages):
        if not isinstance(messages, list) or not messages or len(messages) > 100:
            raise ValueError("A conversation must contain 1-100 messages.")
        clean = []
        for message in messages:
            if not isinstance(message, dict) or message.get("role") not in {"user", "assistant"}:
                continue
            content = str(message.get("content", ""))[:20000]
            if content.strip():
                clean.append({"role": message["role"], "content": content})
        if not clean:
            raise ValueError("The conversation contains no messages to save.")
        conversation_id = str(conversation_id or uuid.uuid4())
        if len(conversation_id) > 80 or not re.fullmatch(r"[A-Za-z0-9_-]+", conversation_id):
            raise ValueError("Invalid conversation id.")
        first_user = next((item["content"] for item in clean if item["role"] == "user"), "New chat")
        title = re.sub(r"\\s+", " ", first_user).strip()[:72] or "New chat"
        now = int(time.time())
        payload = json.dumps(clean, ensure_ascii=False)
        with self._connect() as db:
            existing = db.execute("SELECT created_at FROM conversations WHERE id=? AND user_id=?", (conversation_id, user_id)).fetchone()
            created = int(existing["created_at"]) if existing else now
            db.execute("""
                INSERT INTO conversations(id,user_id,title,messages_json,created_at,updated_at)
                VALUES(?,?,?,?,?,?)
                ON CONFLICT(id) DO UPDATE SET title=excluded.title,messages_json=excluded.messages_json,updated_at=excluded.updated_at
                WHERE conversations.user_id=excluded.user_id
            """, (conversation_id, user_id, title, payload, created, now))
            row = db.execute("SELECT id,user_id,title,created_at,updated_at FROM conversations WHERE id=? AND user_id=?", (conversation_id, user_id)).fetchone()
            if not row:
                raise ValueError("Conversation could not be saved for this account.")
        return dict(row)

    def list(self, user_id, limit=100):
        with self._connect() as db:
            rows = db.execute(
                "SELECT id,title,created_at,updated_at FROM conversations WHERE user_id=? ORDER BY updated_at DESC LIMIT ?",
                (user_id, max(1, min(int(limit), 200)))
            ).fetchall()
        return [dict(row) for row in rows]

    def get(self, user_id, conversation_id):
        with self._connect() as db:
            row = db.execute(
                "SELECT id,title,created_at,updated_at,messages_json FROM conversations WHERE id=? AND user_id=?",
                (conversation_id, user_id)
            ).fetchone()
        if not row:
            return None
        result = dict(row)
        result["messages"] = json.loads(result.pop("messages_json"))
        return result

    def delete(self, user_id, conversation_id):
        with self._connect() as db:
            cursor = db.execute("DELETE FROM conversations WHERE id=? AND user_id=?", (conversation_id, user_id))
            return cursor.rowcount == 1

    def recall(self, user_id, query, limit=6):
        terms = list(dict.fromkeys(re.findall(r"[^\\W_]{3,}", str(query or "").casefold(), flags=re.UNICODE)))[:8]
        if not terms:
            return []
        conditions = " OR ".join("lower(messages_json) LIKE ?" for _ in terms)
        params = [f"%{term}%" for term in terms]
        with self._connect() as db:
            rows = db.execute(
                f"SELECT title,messages_json,updated_at FROM conversations WHERE user_id=? AND ({conditions}) ORDER BY updated_at DESC LIMIT ?",
                (user_id, *params, max(1, min(int(limit), 10)))
            ).fetchall()
        recalled = []
        for row in rows:
            try:
                messages = json.loads(row["messages_json"])
            except (TypeError, json.JSONDecodeError):
                continue
            matching = [m for m in messages if any(term in str(m.get("content", "")).casefold() for term in terms)]
            if not matching:
                matching = messages[-2:]
            excerpt = " ".join(f'{m.get("role")}: {str(m.get("content", ""))[:500]}' for m in matching[-3:])
            if excerpt:
                recalled.append({"title": row["title"], "updated_at": row["updated_at"], "excerpt": excerpt[:1400]})
        return recalled
