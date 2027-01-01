from __future__ import annotations

import os
import sqlite3
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable


@dataclass(frozen=True)
class Fact:
    subject: str
    predicate: str
    object: str
    polarity: bool = True
    source: str = "user"
    confidence: float = 1.0


class KnowledgeStore:
    def __init__(self, path: str | None = None) -> None:
        configured = path or os.getenv("ZERO_DB_PATH", "zero_memory.sqlite3")
        self.path = str(Path(configured).expanduser())
        Path(self.path).parent.mkdir(parents=True, exist_ok=True)
        self._initialize()

    def _connect(self) -> sqlite3.Connection:
        connection = sqlite3.connect(self.path, timeout=10)
        connection.row_factory = sqlite3.Row
        return connection

    def _initialize(self) -> None:
        with self._connect() as db:
            db.execute(
                """
                CREATE TABLE IF NOT EXISTS facts (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    subject TEXT NOT NULL,
                    predicate TEXT NOT NULL,
                    object TEXT NOT NULL,
                    polarity INTEGER NOT NULL DEFAULT 1,
                    source TEXT NOT NULL DEFAULT 'user',
                    confidence REAL NOT NULL DEFAULT 1.0,
                    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
                    UNIQUE(subject, predicate, object, polarity, source)
                )
                """
            )
            db.execute(
                "CREATE INDEX IF NOT EXISTS idx_facts_subject ON facts(subject)"
            )
            db.execute(
                "CREATE INDEX IF NOT EXISTS idx_facts_predicate_object ON facts(predicate, object)"
            )

    def add(self, fact: Fact) -> None:
        with self._connect() as db:
            db.execute(
                """
                INSERT INTO facts(subject, predicate, object, polarity, source, confidence)
                VALUES (?, ?, ?, ?, ?, ?)
                ON CONFLICT(subject, predicate, object, polarity, source)
                DO UPDATE SET confidence = excluded.confidence
                """,
                (
                    fact.subject.lower().strip(),
                    fact.predicate.lower().strip(),
                    fact.object.lower().strip(),
                    int(fact.polarity),
                    fact.source,
                    max(0.0, min(1.0, fact.confidence)),
                ),
            )

    def all(self) -> list[Fact]:
        with self._connect() as db:
            rows = db.execute(
                "SELECT subject, predicate, object, polarity, source, confidence FROM facts ORDER BY id"
            ).fetchall()
        return [
            Fact(
                row["subject"],
                row["predicate"],
                row["object"],
                bool(row["polarity"]),
                row["source"],
                float(row["confidence"]),
            )
            for row in rows
        ]

    def matching(
        self,
        subject: str | None = None,
        predicate: str | None = None,
        object: str | None = None,
        polarity: bool | None = None,
    ) -> list[Fact]:
        clauses: list[str] = []
        values: list[object] = []
        for column, value in (
            ("subject", subject),
            ("predicate", predicate),
            ("object", object),
        ):
            if value is not None:
                clauses.append(f"{column} = ?")
                values.append(value.lower().strip())
        if polarity is not None:
            clauses.append("polarity = ?")
            values.append(int(polarity))
        query = "SELECT subject, predicate, object, polarity, source, confidence FROM facts"
        if clauses:
            query += " WHERE " + " AND ".join(clauses)
        query += " ORDER BY confidence DESC, id"
        with self._connect() as db:
            rows = db.execute(query, values).fetchall()
        return [
            Fact(
                row["subject"],
                row["predicate"],
                row["object"],
                bool(row["polarity"]),
                row["source"],
                float(row["confidence"]),
            )
            for row in rows
        ]

    def count(self) -> int:
        with self._connect() as db:
            row = db.execute("SELECT COUNT(*) AS count FROM facts").fetchone()
        return int(row["count"])
