"""The two databases: the bot's archive (read-only) and the website's own `web.db`."""

from __future__ import annotations

import json
import sqlite3
import threading
import time
from pathlib import Path
from typing import Any

# 2 (2026-12-25): users.prefs, what a member arranged for themselves (roster columns, Home); 3: companion_keys; 5: wishlists;
# 6: member_uploads
SCHEMA = 6

DDL = """
CREATE TABLE IF NOT EXISTS users(
  id INTEGER PRIMARY KEY, name TEXT NOT NULL DEFAULT '', avatar TEXT, created INTEGER NOT NULL, seen INTEGER,
  look TEXT NOT NULL DEFAULT 'classic', base TEXT, accent TEXT, lang TEXT NOT NULL DEFAULT 'en',
  hide_feed INTEGER NOT NULL DEFAULT 0, birthday TEXT, cal_key TEXT, notify TEXT NOT NULL DEFAULT '{}',
  calm INTEGER NOT NULL DEFAULT 0, prefs TEXT NOT NULL DEFAULT '{}');
CREATE TABLE IF NOT EXISTS sessions(
  hash TEXT PRIMARY KEY, user_id INTEGER NOT NULL, created INTEGER NOT NULL, seen INTEGER NOT NULL,
  expires INTEGER NOT NULL, ua TEXT, csrf TEXT NOT NULL, view_as INTEGER);
CREATE TABLE IF NOT EXISTS login_links(
  hash TEXT PRIMARY KEY, user_id INTEGER NOT NULL, name TEXT, created INTEGER NOT NULL, expires INTEGER NOT NULL,
  used INTEGER, by INTEGER);
CREATE TABLE IF NOT EXISTS oauth_states(state TEXT PRIMARY KEY, created INTEGER NOT NULL, next TEXT);
CREATE TABLE IF NOT EXISTS roles(
  user_id INTEGER NOT NULL, role TEXT NOT NULL, by INTEGER, at INTEGER, note TEXT, PRIMARY KEY(user_id, role));
CREATE TABLE IF NOT EXISTS settings(key TEXT PRIMARY KEY, value TEXT);
CREATE TABLE IF NOT EXISTS audit(
  id INTEGER PRIMARY KEY, at INTEGER NOT NULL, user_id INTEGER, who TEXT, action TEXT NOT NULL, detail TEXT);
CREATE TABLE IF NOT EXISTS signups(
  member TEXT PRIMARY KEY, name TEXT NOT NULL, user_id INTEGER, at INTEGER NOT NULL, off INTEGER NOT NULL DEFAULT 0,
  rec TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS plans(
  week INTEGER NOT NULL, state TEXT NOT NULL, rev INTEGER NOT NULL DEFAULT 1, at INTEGER NOT NULL, by TEXT,
  plan TEXT NOT NULL, weights TEXT, PRIMARY KEY(week, state));
CREATE TABLE IF NOT EXISTS answers(
  week INTEGER NOT NULL, raid TEXT NOT NULL, member TEXT NOT NULL, a TEXT NOT NULL, at INTEGER NOT NULL,
  PRIMARY KEY(week, raid, member));
CREATE TABLE IF NOT EXISTS events(
  id INTEGER PRIMARY KEY, title TEXT NOT NULL, kind TEXT NOT NULL DEFAULT 'event', start INTEGER NOT NULL,
  end INTEGER, text TEXT, by INTEGER, name TEXT, created INTEGER NOT NULL, min_level INTEGER NOT NULL DEFAULT 3);
CREATE TABLE IF NOT EXISTS event_rsvp(
  event_id INTEGER NOT NULL, user_id INTEGER NOT NULL, name TEXT, a TEXT NOT NULL, at INTEGER NOT NULL,
  PRIMARY KEY(event_id, user_id));
CREATE TABLE IF NOT EXISTS orders(
  id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL, name TEXT NOT NULL, spell INTEGER, item_id INTEGER,
  what TEXT NOT NULL, qty INTEGER NOT NULL DEFAULT 1, note TEXT, own_mats INTEGER NOT NULL DEFAULT 0,
  state TEXT NOT NULL DEFAULT 'open', crafter_id INTEGER, crafter TEXT, created INTEGER NOT NULL,
  updated INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS bank_requests(
  id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL, name TEXT NOT NULL, item_id INTEGER, item_name TEXT NOT NULL,
  qty INTEGER NOT NULL DEFAULT 1, note TEXT, state TEXT NOT NULL DEFAULT 'open', decided_by TEXT,
  created INTEGER NOT NULL, updated INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS wishes(
  member TEXT NOT NULL, item_id INTEGER NOT NULL, item_name TEXT, offspec INTEGER NOT NULL DEFAULT 0,
  at INTEGER NOT NULL, removed INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(member, item_id));
CREATE TABLE IF NOT EXISTS wishlists(
  member TEXT PRIMARY KEY, user_id INTEGER, at INTEGER NOT NULL, w TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS guides(
  id INTEGER PRIMARY KEY, slug TEXT NOT NULL UNIQUE, title TEXT NOT NULL, kind TEXT NOT NULL DEFAULT 'general',
  instance_id INTEGER, summary TEXT, body TEXT NOT NULL DEFAULT '', videos TEXT NOT NULL DEFAULT '[]',
  links TEXT NOT NULL DEFAULT '[]', sort INTEGER NOT NULL DEFAULT 0, published INTEGER NOT NULL DEFAULT 1,
  updated INTEGER, updated_by TEXT);
CREATE TABLE IF NOT EXISTS guide_history(
  id INTEGER PRIMARY KEY, guide_id INTEGER NOT NULL, at INTEGER NOT NULL, by TEXT, body TEXT);
CREATE TABLE IF NOT EXISTS media(
  id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL, name TEXT NOT NULL, kind TEXT NOT NULL, file TEXT, thumb TEXT,
  url TEXT, title TEXT, w INTEGER, h INTEGER, size INTEGER NOT NULL DEFAULT 0, created INTEGER NOT NULL,
  album TEXT, removed INTEGER NOT NULL DEFAULT 0, removed_by TEXT);
CREATE TABLE IF NOT EXISTS media_likes(media_id INTEGER NOT NULL, user_id INTEGER NOT NULL, PRIMARY KEY(media_id, user_id));
CREATE TABLE IF NOT EXISTS polls(
  id INTEGER PRIMARY KEY, title TEXT NOT NULL, text TEXT, options TEXT NOT NULL, multi INTEGER NOT NULL DEFAULT 0,
  closes INTEGER, by INTEGER, name TEXT, created INTEGER NOT NULL, closed INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS poll_votes(
  poll_id INTEGER NOT NULL, user_id INTEGER NOT NULL, choice INTEGER NOT NULL, at INTEGER NOT NULL,
  PRIMARY KEY(poll_id, user_id, choice));
CREATE TABLE IF NOT EXISTS notices(
  id INTEGER PRIMARY KEY, title TEXT NOT NULL, text TEXT, by INTEGER, name TEXT, created INTEGER NOT NULL,
  pinned INTEGER NOT NULL DEFAULT 0, expires INTEGER);
CREATE TABLE IF NOT EXISTS notifications(
  id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL, at INTEGER NOT NULL, kind TEXT NOT NULL, title TEXT NOT NULL,
  text TEXT, url TEXT, read INTEGER NOT NULL DEFAULT 0, dm INTEGER NOT NULL DEFAULT 0);
CREATE INDEX IF NOT EXISTS notifications_user ON notifications(user_id, read, at);
CREATE TABLE IF NOT EXISTS applications(
  id INTEGER PRIMARY KEY, created INTEGER NOT NULL, name TEXT NOT NULL, cls TEXT, role TEXT, about TEXT,
  discord TEXT, exp TEXT, state TEXT NOT NULL DEFAULT 'new', decided_by TEXT, decided_at INTEGER, ip_hash TEXT,
  note TEXT, user_id INTEGER);
CREATE TABLE IF NOT EXISTS notes(
  id INTEGER PRIMARY KEY, member TEXT NOT NULL, text TEXT NOT NULL, by INTEGER, name TEXT, at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS awards(
  id INTEGER PRIMARY KEY, member TEXT NOT NULL, badge TEXT NOT NULL, note TEXT, by TEXT, at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS blizzard_cache(
  key TEXT PRIMARY KEY, at INTEGER NOT NULL, ok INTEGER NOT NULL, status INTEGER, body TEXT);
CREATE TABLE IF NOT EXISTS discord_presence(
  user_id INTEGER PRIMARY KEY, name TEXT, status TEXT, activity TEXT, voice TEXT, at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS discord_channels(
  id INTEGER PRIMARY KEY, name TEXT NOT NULL, kind TEXT NOT NULL DEFAULT 'text', sort INTEGER NOT NULL DEFAULT 0,
  writable INTEGER NOT NULL DEFAULT 0, min_level INTEGER NOT NULL DEFAULT 3);
CREATE TABLE IF NOT EXISTS discord_messages(
  id INTEGER PRIMARY KEY, channel_id INTEGER NOT NULL, author_id INTEGER, author TEXT, avatar TEXT,
  at INTEGER NOT NULL, text TEXT, attachments TEXT NOT NULL DEFAULT '[]');
CREATE INDEX IF NOT EXISTS discord_messages_ch ON discord_messages(channel_id, at);
CREATE TABLE IF NOT EXISTS outbox(
  id INTEGER PRIMARY KEY, at INTEGER NOT NULL, kind TEXT NOT NULL, key TEXT, payload TEXT NOT NULL,
  taken INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS companion_keys(
  user_id INTEGER PRIMARY KEY, name TEXT, hash TEXT NOT NULL UNIQUE, created INTEGER NOT NULL, used INTEGER);
CREATE TABLE IF NOT EXISTS member_uploads(
  id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL, at INTEGER NOT NULL, data BLOB NOT NULL);
"""


def now() -> int:
    return int(time.time())


class DB:
    """Per-thread connections; `a*` reads the archive, `w*` reads the website's data, `x` writes it."""

    def __init__(self, archive_path: str, web_path: str):
        self.archive_path, self.web_path = archive_path, web_path
        self._local = threading.local()
        if web_path != ":memory:":
            Path(web_path).parent.mkdir(parents=True, exist_ok=True)
        con = self.web()
        con.executescript(DDL)
        con.execute("INSERT OR IGNORE INTO settings(key, value) VALUES('schema', ?)", (str(SCHEMA),))
        self._migrate(con)
        con.commit()

    @staticmethod
    def _migrate(con: sqlite3.Connection) -> None:
        """Brings a `web.db` of an older version up to this one. Only ever adds: an older website still reads it."""
        have = int(con.execute("SELECT value FROM settings WHERE key='schema'").fetchone()[0] or 1)
        if "prefs" not in {r[1] for r in con.execute("PRAGMA table_info(users)")}:
            con.execute("ALTER TABLE users ADD COLUMN prefs TEXT NOT NULL DEFAULT '{}'")
        if "user_id" not in {r[1] for r in con.execute("PRAGMA table_info(applications)")}:     # 4: the Discord account that applied
            con.execute("ALTER TABLE applications ADD COLUMN user_id INTEGER")
        if have < 5:    # one list per player (`wishes`) becomes the list of the main character
            lists: dict[str, list] = {}
            for m, item, off, at in con.execute("SELECT member, item_id, offspec, at FROM wishes WHERE removed=0 ORDER BY offspec, at").fetchall():
                row = lists.setdefault(m, [0, []])
                row[0] = max(row[0], at)
                row[1].append(-item if off else item)
            con.executemany("INSERT OR IGNORE INTO wishlists(member, at, w) VALUES(?,?,?)",
                            [(m, at, json.dumps(w[:30])) for m, (at, w) in lists.items()])
        if have < SCHEMA:
            con.execute("UPDATE settings SET value=? WHERE key='schema'", (str(SCHEMA),))

    # ------------------------------------------------------------------ connections

    def web(self) -> sqlite3.Connection:
        con = getattr(self._local, "web", None)
        if con is None:
            con = sqlite3.connect(self.web_path, timeout=10)
            con.row_factory = sqlite3.Row
            con.execute("PRAGMA journal_mode=WAL")
            con.execute("PRAGMA synchronous=NORMAL")
            self._local.web = con
        return con

    def arc(self) -> sqlite3.Connection | None:
        con = getattr(self._local, "arc", None)
        if con is None:
            if not Path(self.archive_path).exists():
                return None
            try:
                con = sqlite3.connect(f"file:{self.archive_path}?mode=ro", uri=True, timeout=5)
            except sqlite3.Error:
                return None
            con.row_factory = sqlite3.Row
            self._local.arc = con
        return con

    # ------------------------------------------------------------------ the archive (read-only)

    def a(self, sql: str, args: tuple | list = ()) -> list[sqlite3.Row]:
        """Rows from the archive; none when the table is not there yet (an older bot) or the file is missing."""
        con = self.arc()
        if con is None:
            return []
        try:
            return con.execute(sql, args).fetchall()
        except sqlite3.OperationalError as e:
            if "no such table" in str(e) or "no such column" in str(e):
                return []
            raise

    def a1(self, sql: str, args: tuple | list = ()) -> sqlite3.Row | None:
        rows = self.a(sql, args)
        return rows[0] if rows else None

    # ------------------------------------------------------------------ the website's own data

    def w(self, sql: str, args: tuple | list = ()) -> list[sqlite3.Row]:
        return self.web().execute(sql, args).fetchall()

    def w1(self, sql: str, args: tuple | list = ()) -> sqlite3.Row | None:
        return self.web().execute(sql, args).fetchone()

    def x(self, sql: str, args: tuple | list = ()) -> int:
        con = self.web()
        cur = con.execute(sql, args)
        con.commit()
        return cur.lastrowid or cur.rowcount

    # ------------------------------------------------------------------ settings, audit, notifications

    def settings(self) -> dict[str, str]:
        return {r["key"]: r["value"] for r in self.w("SELECT key, value FROM settings")}

    def set(self, key: str, value: Any) -> None:
        self.x("INSERT INTO settings(key, value) VALUES(?, ?) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
               (key, value if isinstance(value, str) else json.dumps(value)))

    def audit(self, user: dict | None, action: str, detail: str = "") -> None:
        self.x("INSERT INTO audit(at, user_id, who, action, detail) VALUES(?,?,?,?,?)",
               (now(), user and user["id"], user and user["name"], action, detail[:500]))

    def notify(self, user_id: int, kind: str, title: str, text: str = "", url: str = "") -> None:
        """A line for the user's bell, unless they switched that kind off in their settings."""
        u = self.w1("SELECT notify FROM users WHERE id=?", (user_id,))
        if u and loads(u["notify"], {}).get(kind) is False:
            return
        self.x("INSERT INTO notifications(user_id, at, kind, title, text, url) VALUES(?,?,?,?,?,?)",
               (user_id, now(), kind, title, text, url))


def loads(text: str | None, default: Any = None) -> Any:
    try:
        return json.loads(text) if text else default
    except (ValueError, TypeError):
        return default
