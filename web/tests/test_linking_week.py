"""The linking week (admin, 2026-12-25): a member with the old Discord role and no linked character sees what a
verified member sees and changes nothing; the bot's table `open_week` says who."""

from __future__ import annotations

import sqlite3

import pytest
from site_helpers import text_of

from amazing_web.pages import (  # noqa: F401  (they register the routes)
    admin, community, guild, home, loot, me, officer, public, raids, roster)
from amazing_web import demo
from amazing_web.core import ROUTES

STRANGER = demo.USERS["stranger"][0]


def week(site, holds: int | None, ends: int = 1799082000) -> None:
    con = sqlite3.connect(site.cfg.archive_db)
    con.execute("CREATE TABLE IF NOT EXISTS open_week(user_id INTEGER PRIMARY KEY, holds INTEGER NOT NULL DEFAULT 1)")
    con.execute("DELETE FROM open_week")
    if holds is not None:
        con.execute("INSERT OR REPLACE INTO server_members VALUES(?, 0)", (STRANGER,))     # who holds a role is on the server
        con.execute("INSERT INTO open_week VALUES(?,?)", (STRANGER, holds))
        con.execute("INSERT OR REPLACE INTO state(key, value) VALUES('setup.week.ends', ?)", (str(ends),))
    con.commit()
    con.close()


def test_the_whole_website_to_look_at(site):
    week(site, 1)
    c = site.client("stranger")
    pages = sorted({r.path for r in ROUTES if "GET" in r.methods and "{" not in r.path and not r.path.startswith("/auth")})
    member = site.client("member")
    for p in pages:
        if p in ("/loot/wishlist", "/raids/signup"):
            assert "needs a linked character" in c.get(p).text, p
        else:
            assert c.get(p).status_code == member.get(p).status_code, p
    home = text_of(c.get("/home").text)
    assert "You are looking around" in home and "link your character" in home
    assert "You are looking around" not in text_of(member.get("/home").text)
    name = site.guild.members[0]["name"]
    assert c.get(f"/c/{name}").status_code == 200
    assert c.get("/officer").status_code == 403 and c.get("/admin").status_code == 403


@pytest.mark.parametrize("url", sorted({r.path for r in ROUTES if "POST" in r.methods and "{" not in r.path
                                        and not r.path.startswith("/auth") and not r.path.startswith("/admin")}))
def test_nothing_can_be_changed(site, url):
    week(site, 1)
    c = site.client("stranger")
    before = {t: site.db.w1(f"SELECT COUNT(*) n FROM {t}")["n"] for t in ("wishlists", "orders", "outbox", "answers", "bank_requests")
              if site.db.w1("SELECT 1 FROM sqlite_master WHERE name=?", (t,))}
    assert before
    r = site.post(c, url, {"act": "add"})
    if url in ("/me", "/home/arrange", "/roster/columns", "/notifications"):
        assert r.status_code in (200, 303) and "link your character" not in str(r.headers)
    elif url == "/api/upload":
        assert r.status_code == 401             # a companion's key, not a browser
    else:
        assert r.status_code in (303, 403), url
        if r.status_code == 303:
            assert "link%20your%20character" in str(r.headers), url
    assert before == {t: site.db.w1(f"SELECT COUNT(*) n FROM {t}")["n"] for t in before}
    assert site.post_json(c, "/loot/wishlist", {"item": 1}).status_code == 403


def test_it_ends_with_the_bots_word(site):
    c = site.client("stranger")
    assert c.get("/roster").status_code == 403          # an older bot: no table
    week(site, 1)
    assert c.get("/roster").status_code == 200
    week(site, 0)
    assert c.get("/roster").status_code == 403


def test_a_linked_member_is_never_only_looking(site):
    week(site, None)
    con = sqlite3.connect(site.cfg.archive_db)
    con.execute("INSERT INTO open_week VALUES(?,1)", (demo.USERS["member"][0],))
    con.commit()
    con.close()
    assert "You are looking around" not in site.client("member").get("/home").text
