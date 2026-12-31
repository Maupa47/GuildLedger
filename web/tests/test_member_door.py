"""A member's companion at the website's door, and the whole way: website -> game file -> upload -> bot -> website."""

from __future__ import annotations

import gzip
import hashlib
import json
import sys
import time

import pytest
from conftest import ROOT
from test_companion import _archive, _bot_key
from test_raids import FORM

from amazing_web.raidweek import mkey
from guildledger_bot.collection import members
from guildledger_bot.store import Archive

sys.path.insert(0, str(ROOT / "companion"))
import companion  # noqa: E402

KEY = "member-key"


@pytest.fixture
def on(site):
    for s in ("signup_to_game", "plan_to_game", "wishes_to_game", "member_upload"):
        site.db.set("sw_" + s, "1")
    _bot_key(site, "member", KEY, int(time.time()))
    return site


def ask(site, key=KEY):
    return site.client().get("/api/drop", headers={"Authorization": f"Bearer {key}"})


def upload(site, rows=(), key=KEY, data=None):
    data = companion.pack([(site.guild.key, k, r) for k, r in rows], None, "x")[1] if data is None else data
    return site.client().post("/api/upload", content=data, headers={"Authorization": f"Bearer {key}"})


def bot(site, officer_rows=None):
    """One round of the bot, or an officer's upload."""
    a = Archive(site.cfg.archive_db)
    if officer_rows is None:
        members.MemberUploads(a.db, site.cfg.web_db).run()
    else:
        packed = companion.pack([(site.guild.key, k, r) for k, r in officer_rows], None, "Offi")
        assert a.process_upload(int(time.time() * 1000), "Offi", *packed).status == "ok"
    a.close()


def test_the_door_for_members(on):
    assert ask(on).status_code == 200 and upload(on).status_code == 200
    assert upload(on, key="wrong").status_code == 401 and upload(on, data=b"text").status_code == 400
    assert upload(on, data=b"\x1f\x8b" + b"x" * 1024 * 1024).status_code == 413
    on.db.set("sw_member_upload", "0")
    assert ask(on).status_code == upload(on).status_code == 403
    on.db.set("sw_member_upload", "1")
    _archive(on, "DELETE FROM links WHERE discord_user_id=?", (on.uid("member"),))
    assert ask(on).status_code == upload(on).status_code == 403          # no linked character any more


def test_a_full_letter_box_takes_no_more(on):
    codes = [upload(on).status_code for _ in range(45)]
    assert codes[39] == 200 and codes[40] == 429


def test_a_member_gets_only_what_is_about_their_own_characters(on):
    other = next(m["member"] for m in on.guild.members if m["member"] not in {c["member"] for c in on.guild.user_chars(on.uid("member"))})
    on.post(on.client("member"), "/raids/signup", FORM)
    on.post(on.client("officer"), "/raids/signup", {**FORM, "for": other})
    got = ask(on).json()
    own = {mkey(name) for name in got["characters"]}
    assert on.member_of("member") in own and other not in own
    assert {mkey(s["k"]) for s in got["signups"]} <= own and got["signups"] and got["plans"] == got["answers"] == []
    assert {mkey(w["k"]) for w in got["wishes"]} <= own


def test_a_website_sign_up_reaches_officers_even_after_the_members_game_has_it(on):
    _bot_key(on, "officer", "officer-key", int(time.time()))
    me = on.member_of("member")
    on.post(on.client("member"), "/raids/signup", FORM)
    row = next(s for s in ask(on).json()["signups"] if mkey(s["k"]) == me)
    back = {"signup": {"member": me, "name": on.guild.name(me), "at": row["r"]["at"], "off": False, "rec": row["r"]}}
    waits = lambda: me in {mkey(s["k"]) for s in ask(on, "officer-key").json()["signups"]}  # noqa: E731
    assert upload(on, back.items()).status_code == 200
    bot(on)
    assert waits(), "only the member's own game is known to have it"
    bot(on, back.items())
    assert not waits()


def test_unconfirmed_things_are_marked_on_the_website_and_go_when_an_officer_has_them(on):
    now, name = int(time.time()), on.guild.members[0]["name"]
    line = {"id": "77:1", "t": now, "s": "g", "a": name, "m": "a line <b>only</b> a member heard", "src": "live"}
    tab = {"tab": 1, "name": "Loot", "t": now, "by": name, "slots": [[1, 19019, 3]]}
    drop = {"t": now, "inst": 409, "iname": "Core", "enc": 672, "ename": "A Boss Nobody Saw", "item": 19019}
    log = {"id": "0123456789abcdef", "t": now, "k": 1, "ty": "w", "n": name, "item": 19019, "c": 3}
    stock = on.guild.bank["stock"].get(19019, 0)
    upload(on, [("chat", line), ("bank_tab", tab), ("drop", drop), ("bank_log", log), ("bank_money", {"t": now, "copper": 10})])
    bot(on)
    c, officer = on.client("member"), on.client("officer")
    page = c.get("/chat").text
    assert "a line &lt;b&gt;only&lt;/b&gt; a member heard" in page and page.count("unconfirmed</small>") == 1
    assert 'id="unconfirmed"' in c.get("/bank").text and on.guild.bank["stock"].get(19019, 0) == stock
    assert "unconfirmed" in officer.get("/bank/log").text
    assert "A Boss Nobody Saw" in c.get("/item/19019").text and "unconfirmed" in c.get("/item/19019").text
    bot(on, [("chat", line), ("bank_tab", tab), ("drop", drop), ("bank_log", log), ("bank_money", {"t": now, "copper": 10})])
    page = c.get("/chat").text
    assert "a member heard" in page and "unconfirmed" not in page
    assert 'id="unconfirmed"' not in c.get("/bank").text and "unconfirmed" not in officer.get("/bank/log").text
    assert "unconfirmed" not in c.get("/item/19019").text


def test_a_faked_rank_opens_nothing(on):
    guid = next(link["guid"] for link in on.guild.links if link["discord_user_id"] == on.uid("member"))
    upload(on, [("roster", {"at": int(time.time()) + 500, "members": [{"g": guid, "n": "X", "r": 0}]})])
    bot(on)
    assert on.client("member").get("/officer").status_code == 403


def test_the_key_is_stored_as_a_hash_only(on):
    assert hashlib.sha256(KEY.encode()).hexdigest() in str([tuple(r) for r in on.db.a("SELECT * FROM website_keys")])
    upload(on)
    assert KEY not in json.dumps([str(tuple(r)) for r in on.db.w("SELECT * FROM member_uploads")])
    assert gzip.decompress(on.db.w1("SELECT data FROM member_uploads")["data"]) == b""
