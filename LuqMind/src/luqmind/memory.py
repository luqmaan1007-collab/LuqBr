import sqlite3
import time
import uuid
from pathlib import Path

class MemoryStore:
    def __init__(self, path):
        self.path = Path(path).expanduser()
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self._initialize()

    def _connect(self):
        connection = sqlite3.connect(self.path, timeout=10)
        connection.row_factory = sqlite3.Row
        connection.execute("PRAGMA journal_mode=WAL")
        connection.execute("PRAGMA foreign_keys=ON")
        return connection

    def _initialize(self):
        with self._connect() as db:
            db.execute("""
                CREATE TABLE IF NOT EXISTS memories (
                    id TEXT PRIMARY KEY,
                    created_at INTEGER NOT NULL,
                    content TEXT NOT NULL CHECK(length(content) BETWEEN 1 AND 20000),
                    source TEXT NOT NULL,
                    approved INTEGER NOT NULL DEFAULT 1
                )
            """)
            db.execute("CREATE INDEX IF NOT EXISTS memories_created_at ON memories(created_at DESC)")

    def add(self, content, source="user"):
        content = content.strip()
        if not content:
            raise ValueError("memory cannot be empty")
        if len(content) > 20000:
            raise ValueError("memory cannot exceed 20000 characters")
        memory_id = uuid.uuid4().hex[:12]
        with self._connect() as db:
            db.execute(
                "INSERT INTO memories(id, created_at, content, source, approved) VALUES (?, ?, ?, ?, 1)",
                (memory_id, int(time.time()), content, source)
            )
        return memory_id

    def list(self, query="", limit=50):
        limit = max(1, min(int(limit), 200))
        with self._connect() as db:
            if query.strip():
                terms = [term for term in query.split() if term]
                clause = " AND ".join("content LIKE ?" for _ in terms)
                params = [f"%{term}%" for term in terms]
                rows = db.execute(
                    f"SELECT * FROM memories WHERE approved=1 AND {clause} ORDER BY created_at DESC LIMIT ?",
                    (*params, limit)
                ).fetchall()
            else:
                rows = db.execute(
                    "SELECT * FROM memories WHERE approved=1 ORDER BY created_at DESC LIMIT ?",
                    (limit,)
                ).fetchall()
        return [dict(row) for row in rows]

    def delete(self, memory_id):
        with self._connect() as db:
            cursor = db.execute("DELETE FROM memories WHERE id=?", (memory_id,))
            return cursor.rowcount == 1

    def count(self):
        with self._connect() as db:
            return db.execute("SELECT COUNT(*) FROM memories WHERE approved=1").fetchone()[0]
