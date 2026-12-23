import sqlite3
from contextlib import contextmanager
from pathlib import Path

SCHEMA = """
PRAGMA foreign_keys=ON;
CREATE TABLE IF NOT EXISTS users(
 id INTEGER PRIMARY KEY, name TEXT NOT NULL, email TEXT NOT NULL UNIQUE COLLATE NOCASE,
 password TEXT NOT NULL, role TEXT NOT NULL CHECK(role IN ('employee','engineer','admin')),
 active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)), created TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS tickets(
 id INTEGER PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL,
 category TEXT NOT NULL CHECK(category IN ('Оборудование','ПО','Сеть','Доступ')),
 status TEXT NOT NULL DEFAULT 'Новая' CHECK(status IN ('Новая','В работе','Решена','Закрыта')),
 urgency INTEGER NOT NULL CHECK(urgency BETWEEN 1 AND 5), impact INTEGER NOT NULL CHECK(impact BETWEEN 1 AND 5),
 owner_id INTEGER NOT NULL REFERENCES users(id), assignee_id INTEGER REFERENCES users(id),
 resolution TEXT NOT NULL DEFAULT '', created TEXT NOT NULL, updated TEXT NOT NULL, closed TEXT);
CREATE TABLE IF NOT EXISTS history(
 id INTEGER PRIMARY KEY, actor_id INTEGER REFERENCES users(id), ticket_id INTEGER,
 action TEXT NOT NULL, detail TEXT NOT NULL, created TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS resets(
 user_id INTEGER PRIMARY KEY REFERENCES users(id), digest TEXT NOT NULL, expires REAL NOT NULL,
 attempts INTEGER NOT NULL DEFAULT 0);
CREATE INDEX IF NOT EXISTS tickets_owner ON tickets(owner_id);
CREATE INDEX IF NOT EXISTS tickets_created ON tickets(created DESC,id DESC);
CREATE INDEX IF NOT EXISTS tickets_scope ON tickets(owner_id,created DESC,id DESC);
CREATE INDEX IF NOT EXISTS tickets_status ON tickets(status,created DESC);
CREATE INDEX IF NOT EXISTS history_ticket ON history(ticket_id);
CREATE INDEX IF NOT EXISTS history_actor ON history(actor_id);
"""


class Database:
    def __init__(self, path):
        self.path = Path(path)
        self.path.parent.mkdir(parents=True, exist_ok=True)
        with self.connect() as db:
            db.executescript(SCHEMA)

    @contextmanager
    def connect(self):
        db = sqlite3.connect(self.path, timeout=10)
        db.row_factory = sqlite3.Row
        db.create_function(
            "fold", 1, lambda s: (s or "").casefold().replace("ё", "е"), deterministic=True
        )
        db.execute("PRAGMA foreign_keys=ON")
        try:
            with db:
                yield db
        finally:
            db.close()
