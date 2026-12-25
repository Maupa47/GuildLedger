"""Helpers of the website's tests: a site on a copy of the synthetic guild, test sign-ins, form posts."""

from __future__ import annotations

import hashlib
import re
import sqlite3
import warnings
from pathlib import Path

warnings.filterwarnings("ignore", message=".*httpx.*")
from starlette.testclient import TestClient  # noqa: E402

from amazing_web import core, demo  # noqa: E402
from amazing_web.app import create_app  # noqa: E402
from amazing_web.archive import Guild  # noqa: E402
from amazing_web.config import Config  # noqa: E402
from amazing_web.db import DB  # noqa: E402

REPO = Path(__file__).resolve().parents[2]
EVERYBODY = ["admin", "officer", "lead", "member", "unlinked", "guest", "stranger"]


def cfg_for(folder: Path, **more) -> Config:
    base = dict(base_url="http://testserver", archive_db=str(folder / "archive.db"), web_db=str(folder / "web.db"),
                files_dir=str(folder / "files"), demo_login=True, admins=[demo.USERS["admin"][0]])
    return Config(**{**base, **more})


class Site:
    def __init__(self, folder: Path, **more):
        self.folder = folder
        self.cfg = cfg_for(folder, **more)
        self.app = create_app(self.cfg)
        self.db: DB = self.app.state.db

    @property
    def guild(self) -> Guild:
        return Guild(self.db, self.cfg)

    def client(self, who: str | None = None) -> TestClient:
        c = TestClient(self.app, follow_redirects=False)
        if who:
            assert c.get(f"/auth/demo/{who}").status_code == 303
        return c

    def csrf(self, client: TestClient) -> str:
        token = client.cookies.get("amz_s")
        if token:
            return self.db.w1("SELECT csrf FROM sessions WHERE hash=?", (hashlib.sha256(token.encode()).hexdigest(),))["csrf"]
        if not client.cookies.get("amz_c"):
            client.get("/signin")
        return client.cookies.get("amz_c")

    def post(self, client: TestClient, url: str, data: dict | None = None, **kw):
        return client.post(url, data={"csrf": self.csrf(client), **(data or {})}, **kw)

    def post_json(self, client: TestClient, url: str, body: dict):
        return client.post(url, json=body, headers={"X-CSRF": self.csrf(client)})

    def on_server(self, who: str | int, yes: bool = True) -> None:
        """Puts a Discord account on our server or takes it off, as the bot's list (`server_members`) would say."""
        uid = who if isinstance(who, int) else self.uid(who)
        con = sqlite3.connect(self.cfg.archive_db)
        con.execute("CREATE TABLE IF NOT EXISTS server_members(user_id INTEGER PRIMARY KEY, since INTEGER NOT NULL)")
        con.execute("INSERT OR REPLACE INTO server_members VALUES(?, 0)" if yes else "DELETE FROM server_members WHERE user_id=?",
                    (uid,))
        con.commit()
        con.close()

    def uid(self, who: str) -> int:
        return demo.USERS[who][0]

    def member_of(self, who: str) -> str:
        """The member key (main character, lower case) of a test sign-in."""
        level, chars, main = core.access(self.guild, self.db, self.cfg, self.uid(who))
        return self.guild.owner(main["member"]) if main else ""

    def bell(self, who: str, kind: str | None = None) -> list[sqlite3.Row]:
        rows = self.db.w("SELECT * FROM notifications WHERE user_id=? ORDER BY id", (self.uid(who),))
        return [r for r in rows if kind is None or r["kind"] == kind]


def text_of(html: str) -> str:
    """A page's visible text, roughly: tags, scripts and styles removed."""
    html = re.sub(r"(?s)<(script|style)[^>]*>.*?</\1>", " ", html)
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", html))
