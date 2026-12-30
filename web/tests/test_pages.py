"""Every page at every access level: nothing crashes, and nobody sees more than their level allows."""

from __future__ import annotations

import html as html_lib
import re
from pathlib import Path

import pytest
from site_helpers import EVERYBODY, text_of

from amazing_web import core
from amazing_web.pages import loot as loot_page
from amazing_web.raidweek import mkey, raids_of, seats_of, week_of

LEVEL = {None: 0, "stranger": 0, "guest": 1, "unlinked": 2, "member": 3, "lead": 4, "officer": 5, "admin": 6}


def _plain_get_routes() -> list[tuple[str, int]]:
    out = []
    for r in core.ROUTES:
        if "GET" in r.methods and "{" not in r.path and not r.path.startswith("/auth/"):
            out.append(r.path)
    return sorted(set(out))


def test_the_test_sign_ins_have_the_levels_they_are_named_after(site):
    for who, want in LEVEL.items():
        if who:
            assert core.access(site.guild, site.db, site.cfg, site.uid(who))[0] == want, who


@pytest.mark.parametrize("who", [None, *EVERYBODY])
def test_no_page_crashes_and_every_page_keeps_its_level(site, who):
    c = site.client(who)
    need = {r.path: r for r in core.ROUTES}
    for path in _plain_get_routes():
        r = c.get(path)
        assert r.status_code < 500, f"{who} {path}: {r.status_code}"
        if path == "/api/drop":            # for companions: a browser's sign-in, whoever's, is no key
            assert r.status_code == 401, who
            continue
        assert r.status_code in (200, 303, 403, 404), f"{who} {path}: {r.status_code}"
    # a few pages by hand, so that a wrong level in the code is noticed
    gates = {"/home": 1, "/raids": 1, "/loot": 1, "/guides": 1, "/calendar": 1, "/me": 1, "/roster": 3, "/crafts": 3, "/bank": 3,
             "/gallery": 3, "/hall": 3, "/feed": 3, "/loot/history": 3, "/raids/history": 3, "/raids/builder": 4,
             "/chat": 3, "/home/arrange": 1, "/officer": 5, "/bank/log": 5, "/admin": 6, "/admin/blizzard": 6}
    assert set(gates) <= set(need)
    for path, level in gates.items():
        r = c.get(path)
        if LEVEL[who] >= level:
            assert r.status_code == 200, f"{who} should see {path}"
        elif who is None:
            assert r.status_code == 303 and r.headers["location"].startswith("/signin"), path
        else:
            assert r.status_code == 403, f"{who} must not see {path}"


def test_pages_with_an_id_answer(site):
    g = site.guild
    raid = g.raids(limit=1)[0]
    item = g.loot(limit=1)[0]["item_id"]
    name = g.members[5]["name"]
    c = site.client("officer")
    for path in (f"/raids/{raid['id']}", f"/item/{item}", f"/c/{name}", "/guides/loot-rules", "/guides/loot-rules/edit",
                 "/review/2026", f"/loot/history?who={name}", "/crafts?q=bag", f"/raids/signup?for={name}",
                 f"/raids/builder?week={week_of() + 1}", "/chat?q=the", "/chat?stream=o", "/roster?sort=profs&dir=desc", "/roster?sort=points", "/crafts?prof=Alchemy", "/api/search?q=on", "/api/items?q=ring",
                 "/api/recipes?q=bag", "/calendar?m=2027-01", "/feed?kind=loot", "/items?q=sword", "/me/tint?base=%23203050"):
        assert c.get(path).status_code == 200, path
    for path in ("/c/Nobodyatall", "/item/999999999", "/raids/nothing", "/guides/none", "/review/1999", "/no/such/page"):
        assert c.get(path).status_code == 404, path


def test_the_public_page_names_no_member(site):
    names = [part for m in site.guild.all_members for part in m["name"].split()]       # first names and surnames
    assert len(names) > 40
    for who, paths in ((None, ("/", "/privacy", "/signin")), ("stranger", ("/", "/join", "/privacy")), ("arrived", ("/", "/privacy"))):
        c = site.client(who)
        for path in paths:
            r = c.get(path)
            assert r.status_code == 200, (who, path)
            words = set(re.findall(r"[A-Za-z']+", text_of(r.text)))
            assert not words & set(names), f"{who} {path} shows {words & set(names)}"


def test_a_stranger_with_a_discord_account_sees_only_the_public_pages(site):
    c = site.client("stranger")
    assert c.get("/").status_code == 200
    r = c.get("/home")
    assert r.status_code == 403 and "not on it" in text_of(r.text)       # the website is for people on our Discord server
    assert c.get("/api/search?q=a").status_code == 403
    here = site.client("arrived")                               # on the server, no character yet
    r = here.get("/home")
    assert r.status_code == 403 and "/link" in r.text           # the page says how to link the character
    assert "One step left" in here.get("/").text


def test_a_guest_sees_their_own_points_and_no_roster(site):
    c = site.client("guest")
    names = {part for m in site.guild.members for part in m["name"].split()}     # first names and surnames
    words = set(re.findall(r"[A-Za-z']+", text_of(c.get("/loot").text)))
    assert not words & names
    assert all(row["kind"] in ("page", "guide", "item") for row in c.get("/api/search?q=a").json())


def test_a_raids_names_show_only_to_its_seats_leads_and_officers(site):
    me = site.member_of("member")
    week = week_of()
    plan = site.guild.plan(week)["plan"]
    mine = {r["id"] for r in raids_of(plan) for s in seats_of(r) if mkey(s["k"]) == me}
    in_mine = {mkey(s["k"]) for r in raids_of(plan) if r["id"] in mine for s in seats_of(r)}
    others = {mkey(s["k"]) for r in raids_of(plan) if r["id"] not in mine for s in seats_of(r)} - in_mine
    assert others, "the synthetic week needs a raid the member is not in"
    only_there = {part for k in others for part in site.guild.name(k).split()}
    page = text_of(site.client("member").get(f"/raids?week={week}").text)
    assert not set(re.findall(r"[A-Za-z']+", page)) & only_there
    lead = text_of(site.client("lead").get(f"/raids?week={week}").text)
    assert set(re.findall(r"[A-Za-z']+", lead)) >= only_there


def test_security_headers_and_caching(site):
    r = site.client().get("/")
    assert "frame-ancestors 'none'" in r.headers["content-security-policy"]
    assert r.headers["x-content-type-options"] == "nosniff" and r.headers["referrer-policy"] == "same-origin"
    assert site.client("member").get("/home").headers["cache-control"] == "no-store"
    assert "Disallow: /" in site.client().get("/robots.txt").text


def test_a_switched_off_feature_answers_404_and_leaves_the_menu(site):
    c = site.client("member")
    assert c.get("/polls").status_code == 200
    site.db.set("sw_polls", "0")
    assert c.get("/polls").status_code == 404
    assert 'href="/polls"' not in c.get("/home").text


def test_the_admin_can_look_as_a_lower_level_and_come_back(site):
    c = site.client("admin")
    assert site.post(c, "/auth/view-as", {"level": 3, "back": "/home"}).status_code == 303
    assert c.get("/admin").status_code == 403 and c.get("/officer").status_code == 403
    assert c.get("/roster").status_code == 200
    site.post(c, "/auth/view-as", {"level": 6})
    assert c.get("/admin").status_code == 200
    m = site.client("officer")
    assert site.post(m, "/auth/view-as", {"level": 6}).status_code == 404


def test_the_points_page_shows_the_rules_of_the_day(site, monkeypatch):
    """The fixed prices until 6 January 2027, then the bids, on the same second as in the hub."""
    lua = (Path(__file__).parents[2] / "addon/AmazingHub/Features/Loot/LootPack.lua").read_text(encoding="utf-8")
    assert int(re.search(r"^LP\.START, LP\.START_TEXT = (\d+)", lua, re.M).group(1)) == loot_page.BIDS_START

    def rules(at: int) -> str:
        monkeypatch.setattr(loot_page, "now", lambda: at)
        return " ".join(text_of(site.client("member").get("/loot").text.split("How it works")[1].split("</section>")[0]).split())

    before, after = rules(loot_page.BIDS_START - 1), rules(loot_page.BIDS_START)
    assert "guests 30" in before and "highest roll" in before and "From 6 January" in before
    wishes = lambda: site.client("member").get("/loot/wishlist").text  # noqa: E731
    assert "For raids from 6 January on" not in wishes()
    monkeypatch.setattr(loot_page, "now", lambda: loot_page.BIDS_START - 1)
    assert "For raids from 6 January on" in wishes()
    assert "guests 60" in after and "highest bid" in after and "highest roll" not in after and "6 January" not in after


def test_points_entries_name_the_character(site):
    """Admin, 2026-12-26: "your last entries" showed the boss names, not the member names."""
    def card(html: str, mark: str) -> str:
        return html_lib.unescape(text_of(html.split(f'id="{mark}"')[1].split("</section>")[0]))

    page = site.client("member").get("/loot").text
    own = site.guild.points_log(site.member_of("member"), 15)
    assert own and all(p["name"] in card(page, "mine") and p["reason"] in card(page, "mine") for p in own)
    assert 'id="everybody"' not in page                                # the guild's list is the officers'
    everybody = card(site.client("officer").get("/loot").text, "everybody")
    names = {p["name"] for p in site.guild.points_log(None, 30)}
    assert len(names) > 1 and all(n in everybody for n in names)
