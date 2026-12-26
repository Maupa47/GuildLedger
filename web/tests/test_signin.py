"""Signing in: one-time links, Discord, sessions, the form token."""

from __future__ import annotations

import hashlib
from urllib.parse import parse_qs, urlparse

from amazing_web import auth, jobs
from amazing_web.db import now


def test_a_one_time_link_works_once(site):
    token = auth.mint_link(site.db, site.uid("member"), "Mirel")
    c = site.client()
    assert c.get(f"/auth/link/{token}").status_code == 200          # opening it (or a link preview) does not use it up
    assert c.get(f"/auth/link/{token}").status_code == 200
    r = c.post(f"/auth/link/{token}")
    assert r.status_code == 303 and r.headers["location"] == "/home"
    assert c.get("/home").status_code == 200
    other = site.client()
    assert other.post(f"/auth/link/{token}").status_code == 410     # used up
    assert other.get("/home").status_code == 303


def test_a_one_time_link_ends_after_15_minutes_and_a_wrong_one_is_no_link(site):
    token = auth.mint_link(site.db, site.uid("member"))
    site.db.x("UPDATE login_links SET expires=?", (now() - 1,))
    assert site.client().post(f"/auth/link/{token}").status_code == 410
    assert site.client().post("/auth/link/guessed").status_code == 410


def test_only_the_tokens_hash_is_stored(site):
    token = auth.mint_link(site.db, site.uid("member"))
    row = site.db.w1("SELECT hash FROM login_links")
    assert row["hash"] == hashlib.sha256(token.encode()).hexdigest() and token not in row["hash"]
    c = site.client("member")
    cookie = c.cookies.get("amz_s")
    assert not site.db.w1("SELECT 1 FROM sessions WHERE hash=?", (cookie,))
    assert site.db.w1("SELECT 1 FROM sessions WHERE hash=?", (hashlib.sha256(cookie.encode()).hexdigest(),))


def test_the_session_cookie_is_for_the_site_only(site, make_site):
    r = site.client().get("/auth/demo/member")
    cookie = next(h for h in r.headers.get_list("set-cookie") if h.startswith("amz_s="))
    assert "HttpOnly" in cookie and "SameSite=lax" in cookie and "Max-Age=2592000" in cookie
    live = make_site(base_url="https://amazing-forever.com")
    r = live.client().get("/auth/demo/member")
    assert "Secure" in next(h for h in r.headers.get_list("set-cookie") if h.startswith("amz_s="))
    assert "max-age" in live.client().get("/").headers["strict-transport-security"]


def test_a_form_without_its_token_is_refused(site):
    c = site.client("member")
    assert c.post("/me", data={"act": "look", "look": "modern"}).status_code == 400
    assert c.post("/me", data={"act": "look", "look": "modern", "csrf": "wrong"}).status_code == 400
    assert c.post("/raids/builder/discard", json={"week": 1}).status_code in (400, 403)
    assert site.db.w1("SELECT look FROM users WHERE id=?", (site.uid("member"),))["look"] != "modern"
    assert site.post(c, "/me", {"act": "look", "look": "modern"}).status_code == 303
    anon = site.client()
    assert anon.post("/join", data={"name": "Tester"}).status_code == 400


def test_signing_out_ends_the_session_and_the_others_can_be_ended_too(site):
    a, b = site.client("member"), site.client("member")
    assert site.post(a, "/me", {"act": "signout_others"}).status_code == 303
    assert b.get("/home").status_code == 303 and a.get("/home").status_code == 200
    assert site.post(a, "/auth/logout").status_code == 303
    assert a.get("/home").status_code == 303
    assert not site.db.w("SELECT 1 FROM sessions WHERE user_id=?", (site.uid("member"),))


def test_the_test_sign_ins_do_not_exist_on_the_real_site(make_site):
    live = make_site(demo_login=False)
    assert live.client().get("/auth/demo/admin").status_code == 404
    assert "Test sign-ins" not in live.client().get("/signin").text


def test_after_signing_in_nobody_is_sent_to_another_site(site):
    c = site.client("member")
    for bad in ("//evil.example", "https://evil.example", "/\\evil.example"):
        assert c.get("/signin", params={"next": bad}).headers["location"] == "/home"
    assert c.get("/signin", params={"next": "/roster"}).headers["location"] == "/roster"
    item = next(iter(next(iter(site.guild.open_raids.values()))["items"]))
    r = site.post(c, "/loot/wishlist", {"item": item, "back": "//evil.example/x"})
    assert r.headers["location"].startswith("/loot/wishlist?for=")
    admin = site.client("admin")
    assert site.post(admin, "/auth/view-as", {"level": 6, "back": "//evil.example"}).headers["location"] == "/home"


class _FakeDiscord:
    """Stands in for httpx.Client: Discord's two answers, no network."""
    calls: list = []

    def __init__(self, **kw): pass
    def __enter__(self): return self
    def __exit__(self, *a): return False

    def post(self, url, data=None, auth=None):
        _FakeDiscord.calls.append(("post", url, data, auth))
        return _Answer({"access_token": "t0ken"})

    def get(self, url, headers=None):
        _FakeDiscord.calls.append(("get", url, headers))
        return _Answer({"id": str(900000000000000004), "username": "mirel", "global_name": "Mirel", "avatar": None})


class _Answer:
    def __init__(self, body): self.body = body
    def raise_for_status(self): pass
    def json(self): return self.body


def test_sign_in_with_discord(make_site, monkeypatch):
    site = make_site(discord_client_id="123", discord_client_secret="s3cret-for-the-test")
    monkeypatch.setattr(auth.httpx, "Client", _FakeDiscord)
    _FakeDiscord.calls = []
    c = site.client()
    r = c.get("/auth/discord", params={"next": "/roster"})
    where = urlparse(r.headers["location"])
    q = parse_qs(where.query)
    assert where.netloc == "discord.com" and q["scope"] == ["identify"] and q["client_id"] == ["123"]
    assert q["redirect_uri"] == ["http://testserver/auth/discord/callback"] and "s3cret" not in r.headers["location"]
    state = q["state"][0]
    # the answer in another browser (somebody was sent a prepared link): refused, and Discord is not asked
    thief = site.client()
    assert thief.get("/auth/discord/callback", params={"state": state, "code": "abc"}).headers["location"] == "/signin"
    assert _FakeDiscord.calls == [] and thief.get("/home").status_code == 303
    assert c.get("/auth/discord/callback", params={"state": "made-up", "code": "abc"}).headers["location"] == "/signin"
    # the thief's try used nothing up: the right browser signs in
    r = c.get("/auth/discord/callback", params={"state": state, "code": "abc"})
    assert r.headers["location"] == "/roster" and c.get("/roster").status_code == 200
    assert _FakeDiscord.calls[0][3] == ("123", "s3cret-for-the-test") and _FakeDiscord.calls[1][2] == {"Authorization": "Bearer t0ken"}
    assert site.db.w1("SELECT name FROM users WHERE id=?", (site.uid("member"),))["name"] == "Mirel"
    # a state works once
    assert c.get("/auth/discord/callback", params={"state": state, "code": "abc"}).headers["location"] == "/signin"


def test_no_page_shows_a_key(make_site):
    site = make_site(discord_client_id="123", discord_client_secret="s3cret-discord", blizzard_client_id="456",
                     blizzard_client_secret="s3cret-blizzard")
    c = site.client("admin")
    for path in ("/admin", "/admin/blizzard", "/officer", "/me", "/signin", "/"):
        page = c.get(path).text
        assert "s3cret" not in page, path


def test_old_sessions_and_links_are_cleared_away(site):
    site.client("member")
    auth.mint_link(site.db, 1)
    site.db.x("UPDATE sessions SET expires=?", (now() - 5,))
    site.db.x("UPDATE login_links SET expires=?", (now() - 2 * 86400,))
    jobs.tidy(site.db)
    assert not site.db.w("SELECT 1 FROM sessions") and not site.db.w("SELECT 1 FROM login_links")
