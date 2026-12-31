"""The door (admin, 2026-12-25): the website is behind the Discord sign-in, and only people on our Discord server get
into it. Nobody signed in: a welcome page with the sign-in button. Signed in, not on the server: the invite and the
application form. The bot's list `server_members` says who is on the server."""

from __future__ import annotations

import sqlite3

import pytest
from site_helpers import text_of

from amazing_web.pages import (  # noqa: F401  (they register the routes)
    admin, community, companion, guild, home, loot, me, officer, public, raids, roster)
from amazing_web import core
from amazing_web.core import ROUTES

# what answers without a sign-in: the welcome page, signing in, the privacy page, and the doors that carry their own key
OPEN = {"/", "/signin", "/privacy", "/auth/discord", "/auth/discord/callback", "/api/pulse", "/api/drop"}
GETS = sorted({r.path for r in ROUTES if "GET" in r.methods and "{" not in r.path})
POSTS = sorted({r.path for r in ROUTES if "POST" in r.methods and "{" not in r.path and not r.path.startswith("/auth")})


INVITE = "https://discord.gg/synthetic-invite"


@pytest.fixture
def site(make_site):
    """The synthetic site with what the real one has: a Discord sign-in and an invite link to keep away from strangers."""
    return make_site(discord_invite=INVITE, discord_client_id="1")


def archive(site, sql: str, args: tuple = ()) -> None:
    con = sqlite3.connect(site.cfg.archive_db)
    con.execute(sql, args)
    con.commit()
    con.close()


def invite(site) -> str:
    assert site.cfg.discord_invite == INVITE
    return INVITE


# ---------------------------------------------------------------- nobody signed in

def test_without_a_sign_in_there_is_only_the_welcome_page(site):
    c = site.client()
    page = c.get("/")
    words = text_of(page.text)
    assert page.status_code == 200 and "Sign in with Discord" in words
    assert invite(site) not in page.text and 'href="/join"' not in page.text and "Join us" not in words
    assert "stats-row" not in page.text and "Members" not in words.replace("members of", "") and "Progress" not in words
    for path in GETS:
        if path in OPEN:
            continue
        r = c.get(path)
        assert r.status_code == 303 and r.headers["location"].startswith("/signin"), path
    assert c.get("/privacy").status_code == 200 and invite(site) not in c.get("/privacy").text
    assert c.get("/signin").status_code == 200 and c.get("/api/pulse").json() == {"unread": 0}
    assert c.get("/robots.txt").text == "User-agent: *\nAllow: /$\nDisallow: /\n"


@pytest.mark.parametrize("url", POSTS)
def test_without_a_sign_in_nothing_can_be_sent(site, url):
    c = site.client()
    before = site.db.w1("SELECT COUNT(*) n FROM applications")["n"]
    r = site.post(c, url, {"name": "Somebody", "act": "add"})
    if url in ("/api/drop", "/api/upload"):
        assert r.status_code == 401          # the companion's door: its key, not a browser
    else:
        assert r.status_code == 303 and r.headers["location"].startswith("/signin"), url
    assert site.db.w1("SELECT COUNT(*) n FROM applications")["n"] == before


# ---------------------------------------------------------------- signed in, not on our server

def test_signed_in_and_not_on_the_server_gets_the_invite_and_the_form_and_nothing_else(site):
    c = site.client("stranger")
    page = c.get("/")
    assert page.status_code == 200 and invite(site) in page.text and 'href="/join"' in page.text
    assert "Stranger (demo)" in text_of(page.text) and c.get("/join").status_code == 200
    for path in GETS:
        if path in OPEN or path == "/join":
            continue
        r = c.get(path)
        assert r.status_code in (403, 401) or (path.startswith("/auth/") and r.status_code in (303, 404)), f"{path}: {r.status_code}"
        assert invite(site) not in r.text, path
    denied = c.get("/roster")
    assert "not on it" in text_of(denied.text) and "sign-up" not in text_of(denied.text)


def test_the_invite_and_the_form_each_have_their_switch(site):
    site.db.x("INSERT OR REPLACE INTO settings(key, value) VALUES('sw_invite_outside', '0')")
    c = site.client("stranger")
    page = c.get("/")
    assert invite(site) not in page.text and 'href="/join"' in page.text
    site.db.x("INSERT OR REPLACE INTO settings(key, value) VALUES('sw_applications', '0')")
    page = c.get("/")
    assert invite(site) not in page.text and 'href="/join"' not in page.text and c.get("/join").status_code == 404
    assert "invite_outside" in core.SWITCHES and "Discord invite" in site.client("admin").get("/admin").text


# ---------------------------------------------------------------- on our server

def test_on_the_server_without_a_character_the_site_says_what_to_do(site):
    c = site.client("arrived")
    page = c.get("/")
    assert page.status_code == 200 and "One step left" in text_of(page.text) and "verify-here" in page.text
    assert invite(site) not in page.text and 'href="/join"' not in page.text
    assert c.get("/home").status_code == 403 and c.get("/roster").status_code == 403


def test_on_the_server_the_site_is_as_before(site):
    for who, path in (("guest", "/home"), ("unlinked", "/home"), ("member", "/roster"), ("lead", "/raids/builder"),
                      ("officer", "/officer"), ("admin", "/admin")):
        c = site.client(who)
        assert c.get("/").status_code == 303 and c.get("/").headers["location"] == "/home", who
        assert c.get(path).status_code == 200, who


def test_who_leaves_the_server_is_outside_at_the_next_click(site):
    for who, path in (("member", "/roster"), ("officer", "/officer"), ("guest", "/home")):
        c = site.client(who)
        assert c.get(path).status_code == 200
        site.on_server(who, False)                     # the bot takes the row away when somebody leaves
        r = c.get(path)
        assert r.status_code == 403 and "not on it" in text_of(r.text), who
        assert c.get("/").status_code == 200 and "Open the guild" not in c.get("/").text
        assert site.post(c, "/me", {"look": "modern"}).status_code == 403
        site.on_server(who)                            # back on the server: everything as before, nothing was lost
        assert c.get(path).status_code == 200, who


def test_an_admin_of_the_website_is_never_locked_out(site):
    c = site.client("admin")
    site.on_server("admin", False)
    assert c.get("/admin").status_code == 200 and c.get("/home").status_code == 200
    preview = c.get("/?public=1")                      # and can look at the page a visitor from outside gets
    assert preview.status_code == 200 and 'class="hero-crest"' in preview.text
    assert site.client("officer").get("/?public=1").status_code == 303


# ---------------------------------------------------------------- an older bot: no list yet

def test_while_the_bot_has_no_list_yet_the_site_goes_by_whom_the_bot_knows(site):
    for sql in ("DELETE FROM server_members", "DROP TABLE server_members"):          # an empty list, then no table at all
        archive(site, sql)
        for who, path in (("guest", "/home"), ("unlinked", "/home"), ("member", "/roster"), ("officer", "/officer")):
            assert site.client(who).get(path).status_code == 200, (sql, who)
        for who in ("stranger", "arrived"):                                          # nothing known of them: outside
            c = site.client(who)
            assert c.get("/home").status_code == 403 and invite(site) in c.get("/").text, (sql, who)
    c = site.client("member")                                                        # and whom the bot saw leave is out
    archive(site, "CREATE TABLE IF NOT EXISTS signup_left(user_id INTEGER PRIMARY KEY, left_at INTEGER NOT NULL)")
    archive(site, "INSERT OR REPLACE INTO signup_left VALUES(?, 1)", (site.uid("member"),))
    assert c.get("/roster").status_code == 403
    site.on_server("member")                                                         # the bot's list, once there, decides
    assert c.get("/roster").status_code == 200


# ---------------------------------------------------------------- the doors with their own key stay

def test_the_calendar_address_and_the_one_time_link_still_work(site):
    member = site.client("member")
    page = member.get("/calendar").text
    key = page.split("/calendar/")[1].split(".ics")[0]
    feed = site.client().get(f"/calendar/{key}.ics")                # a phone's calendar app has no sign-in
    assert feed.status_code == 200 and feed.text.startswith("BEGIN:VCALENDAR")
    assert site.client().get("/calendar/nosuchkey.ics").status_code == 404
    r = site.post(site.client("admin"), "/admin", {"act": "link", "uid": str(site.uid("member")), "name": "Mirel"})
    token = r.text.split("/auth/link/")[1].split('"')[0]
    fresh = site.client()
    assert fresh.get(f"/auth/link/{token}").status_code == 200
    assert fresh.post(f"/auth/link/{token}").status_code == 303 and fresh.get("/roster").status_code == 200
    site.on_server("member", False)                                 # a one-time link is no way round the door
    assert fresh.get("/roster").status_code == 403


def test_a_web_db_before_the_door_gets_the_new_column(site):
    cols = {r[1] for r in site.db.w("PRAGMA table_info(applications)")}
    assert "user_id" in cols
