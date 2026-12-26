"""The way into the game: an officer's companion key, `GET /api/drop`, and what it hands out (shared/schema.md 10)."""

from __future__ import annotations

import hashlib
import json
import sqlite3
import time
import tomllib

import pytest
from test_raids import FORM, _my_seat

from amazing_web import planner
from amazing_web.raidweek import mkey, raids_of, seats_of, week_of


def _key(site, who="officer") -> str:
    r = site.post(site.client(who), "/officer/companion", {"act": "make"})
    assert r.status_code == 200 and "website.toml" in r.headers["content-disposition"] and r.headers["cache-control"] == "no-store"
    data = tomllib.loads(r.text)
    assert data["url"] == "http://testserver"
    return data["key"]


def _ask(site, key):
    return site.client().get("/api/drop", headers={"Authorization": f"Bearer {key}"})


def _archive(site, sql, args=()):
    con = sqlite3.connect(site.cfg.archive_db)
    con.execute(sql, args)
    con.commit()
    con.close()


@pytest.fixture
def on(site):
    for s in ("signup_to_game", "plan_to_game"):
        site.db.set("sw_" + s, "1")
    return site


def test_only_officers_get_a_key_and_it_ends_when_taken_back_or_replaced(on):
    assert on.client("member").get("/officer/companion").status_code == 403
    assert on.post(on.client("lead"), "/officer/companion", {"act": "make"}).status_code == 403
    old = _key(on)
    assert _ask(on, old).status_code == 200
    assert old not in str([tuple(r) for r in on.db.w("SELECT * FROM companion_keys")])
    new = _key(on)
    assert _ask(on, old).status_code == 401 and _ask(on, new).status_code == 200
    assert "last used" in on.client("officer").get("/officer/companion").text
    # an officer cannot take another one's key back, the admin can
    admin_key = _key(on, "admin")
    assert on.post(on.client("officer"), "/officer/companion", {"act": "revoke", "uid": on.uid("admin")}).status_code == 403
    assert _ask(on, admin_key).status_code == 200
    on.post(on.client("admin"), "/officer/companion", {"act": "revoke", "uid": on.uid("officer")})
    assert _ask(on, new).status_code == 401


def _bot_key(site, who, key, created):
    """What the bot writes when an officer presses its button for the companion package."""
    _archive(site, "CREATE TABLE IF NOT EXISTS website_keys(user_id INTEGER PRIMARY KEY, name TEXT NOT NULL, hash TEXT"
                   " NOT NULL, created INTEGER NOT NULL)")
    _archive(site, "INSERT OR REPLACE INTO website_keys VALUES(?,?,?,?)",
             (site.uid(who), who, hashlib.sha256(key.encode()).hexdigest(), created))


def test_the_key_in_the_bots_package_works_until_a_newer_one_or_taken_back(on):
    t = int(time.time())
    here = _key(on)
    _bot_key(on, "officer", "from-the-bot", t + 10)
    assert _ask(on, "from-the-bot").status_code == 200 and _ask(on, here).status_code == 401
    assert "in your package" in on.client("officer").get("/officer/companion").text
    assert "in the bot's package" in on.client("admin").get("/officer/companion").text
    _bot_key(on, "officer", "from-the-bot", t - 10)
    assert _ask(on, "from-the-bot").status_code == 401 and _ask(on, here).status_code == 200
    _bot_key(on, "member", "no-officer", t)
    assert _ask(on, "no-officer").status_code == 403
    on.post(on.client("admin"), "/officer/companion", {"act": "revoke", "uid": on.uid("officer")})
    assert _ask(on, "from-the-bot").status_code == 401 and _ask(on, here).status_code == 401
    assert "Take my key back" not in on.client("officer").get("/officer/companion").text


def test_the_door_wants_a_key_and_an_officer(on):
    c = on.client("officer")
    assert c.get("/api/drop").status_code == 401                         # a browser's sign-in is no key
    key = _key(on)
    _archive(on, "UPDATE members SET rank_index=8")
    assert _ask(on, key).status_code == 403                              # no officer any more
    codes = [_ask(on, "wrong").status_code for _ in range(25)]
    assert codes[0] == 401 and codes[-1] == 429


def test_with_the_switches_off_nothing_is_handed_out(site):
    site.post(site.client("member"), "/raids/signup", FORM)
    d = _ask(site, _key(site)).json()
    assert (d["v"], d["guild"], d["signups"], d["plans"], d["answers"]) == (1, "Amazing", [], [], [])


def test_a_sign_up_waits_until_the_game_has_it(on):
    me, key = on.member_of("member"), _key(on)
    before = [mkey(s["k"]) for s in _ask(on, key).json()["signups"]]
    assert me not in before
    on.post(on.client("member"), "/raids/signup", FORM)
    row = next(s for s in _ask(on, key).json()["signups"] if mkey(s["k"]) == me)
    assert row["k"] == f"{on.guild.name(me)}-{planner.realm_of(on.guild)}"
    assert row["r"]["web"] is True and row["r"]["r"] == "HD" and row["r"]["w"] == "WCNBWNN"
    _archive(on, "DELETE FROM raid_signups WHERE member=?", (me,))
    _archive(on, "INSERT INTO raid_signups(guild, member, name, at, off, rec) VALUES(?,?,?,?,0,?)",
             (on.guild.key, me, on.guild.name(me), row["r"]["at"], json.dumps(row["r"])))
    assert me not in [mkey(s["k"]) for s in _ask(on, key).json()["signups"]]


def test_a_withdrawal_goes_out_and_does_not_blame_an_officer(on):
    me, key = on.member_of("member"), _key(on)
    on.post(on.client("officer"), "/raids/signup", {**FORM, "for": me})
    row = next(s for s in _ask(on, key).json()["signups"] if mkey(s["k"]) == me)
    assert row["r"]["x"]
    on.post(on.client("member"), "/raids/signup", {"withdraw": "1"})
    row = next(s for s in _ask(on, key).json()["signups"] if mkey(s["k"]) == me)
    assert row["r"] == {"v": 1, "at": row["r"]["at"], "off": True, "web": True}


def test_only_linked_characters_of_the_guild_go_into_the_game(on):
    me, key = on.member_of("member"), _key(on)
    on.post(on.client("member"), "/raids/signup", FORM)
    has = lambda: me in [mkey(s["k"]) for s in _ask(on, key).json()["signups"]]  # noqa: E731
    assert has()
    _archive(on, "DELETE FROM links WHERE discord_user_id=?", (on.uid("member"),))
    assert not has()
    on.post(on.client("officer"), "/raids/signup", {**FORM, "for": me})  # an officer entered it: that is enough
    assert has()
    _archive(on, "UPDATE members SET in_guild=0 WHERE name=?", (on.guild.name(me),))
    assert not has()


def _publish(site):
    week, c = week_of() + 1, site.client("officer")
    site.post_json(c, "/raids/builder/propose", {"week": week})
    assert site.post_json(c, "/raids/builder/publish", {"week": week}).json()["ok"]
    return week


def test_a_published_week_goes_out_with_a_revision_the_game_takes(on):
    key, week = _key(on), week_of() + 1
    _archive(on, "DELETE FROM raid_plans WHERE week=?", (week,))
    assert _publish(on) == week
    p = next(p for p in _ask(on, key).json()["plans"] if p["v"]["week"] == week)
    assert p["rev"] == 1 and p["v"]["mode"] == "fresh" and p["v"]["raids"]
    realm = "-" + planner.realm_of(on.guild)
    assert all(s["k"].endswith(realm) and s["r"] in "THD" for r in p["v"]["raids"] for s in r["seats"])
    assert all(k.endswith(realm) for k in p["v"]["reasons"])
    # officers had published revision 4 in the game before, which only now reaches the archive: ours is newer still
    _archive(on, "INSERT INTO raid_plans(guild, week, rev, at, by, plan, answers) VALUES(?,?,4,?,?,?,'{}')",
             (on.guild.key, week, p["at"] - 60, "Officer", json.dumps({"week": week, "raids": [], "ev": {p["v"]["raids"][0]["id"]: "E1", "gone": "E2"}})))
    again = next(p for p in _ask(on, key).json()["plans"] if p["v"]["week"] == week)
    assert again["rev"] == 5 and again["at"] == p["at"] and on.guild.plan(week)["rev"] == 5
    assert again["v"]["ev"] == {p["v"]["raids"][0]["id"]: "E1"}            # the calendar entry the game made before
    # and once the game has it (or a newer one of its own), it is no longer handed out
    _archive(on, "UPDATE raid_plans SET rev=5, at=? WHERE week=?", (p["at"], week))
    assert week not in [p["v"]["week"] for p in _ask(on, key).json()["plans"]]


def test_a_seat_answer_goes_out_until_the_game_knows_it(on):
    key = _key(on)
    week, raid, seat = _my_seat(on, "member")
    _archive(on, "UPDATE raid_plans SET answers='{}'")
    on.post(on.client("member"), "/raids/answer", {"week": week, "raid": raid["id"], "a": "no"})
    a = _ask(on, key).json()["answers"]
    assert [(x["w"], x["id"], mkey(x["k"]), x["a"]) for x in a] == [(week, raid["id"], mkey(seat["k"]), "no")]
    _archive(on, "UPDATE raid_plans SET answers=? WHERE week=?", (json.dumps({raid["id"]: {seat["k"]: {"a": "no", "t": a[0]["t"]}}}), week))
    assert _ask(on, key).json()["answers"] == []


def test_publishing_here_keeps_what_only_the_hub_writes():
    raid = {"id": "5-20-0-2", "size": 20, "gid": 0, "night": 3, "seats": [{"k": "Ann-R", "r": "T"}], "second": True, "of": "5-20-0", "xt": 2}
    got = raids_of(planner.clean_plan({"raids": [raid]}, 5))[0]
    assert (got["second"], got["of"], got["xt"]) == (True, "5-20-0", 2) and seats_of(got)


def test_wishlists_wait_until_the_game_has_them(on):
    key, me = _key(on), on.member_of("member")
    item = sorted(next(iter(on.guild.open_raids.values()))["items"])[0]
    on.post(on.client("member"), "/loot/wishlist", {"item": item})
    assert _ask(on, key).json()["wishes"] == [], "the switch is off"
    on.db.set("sw_wishes_to_game", "1")
    got = _ask(on, key).json()["wishes"]
    assert len(got) == 1 and mkey(got[0]["k"]) == me and got[0]["w"][-1] == item and set(got[0]) == {"k", "at", "w"}
    _archive(on, "INSERT OR REPLACE INTO hub_docs(guild, kind, id, at, rec) VALUES(?,'wish',?,?,?)",
             (on.guild.key, me, got[0]["at"], json.dumps({"w": got[0]["w"]})))
    assert _ask(on, key).json()["wishes"] == [], "the game has it"
