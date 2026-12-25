"""Blizzard's API is asked sparingly, and nothing breaks when it does not answer. (Its real answers for Forever are
checked on the server, Admin > Blizzard check: this build machine cannot reach Blizzard.)"""

from __future__ import annotations

import httpx

from amazing_web import blizzard


class _Answer:
    def __init__(self, status, body):
        self.status_code, self._body, self.headers = status, body, {"content-type": "application/json"}

    def raise_for_status(self):
        if self.status_code >= 400:
            raise httpx.HTTPError("no")

    def json(self):
        return self._body


PROFILE = {"name": "Dalia", "level": 60, "race": {"name": "Human"}, "character_class": {"name": "Rogue"},
           "guild": {"name": "Amazing"}, "equipped_item_level": 71, "last_login_timestamp": 1797000000000}
GEAR = {"equipped_items": [{"slot": {"type": "HEAD", "name": "Head"}, "item": {"id": 16908}, "name": "Bloodfang Hood",
                            "quality": {"type": "EPIC"}, "level": {"value": 76}, "enchantments": [{"display_string": "+8 Agility"}]},
                           {"slot": "broken"}, "junk"]}
MEDIA = {"assets": [{"key": "main-raw", "value": "https://render.worldofwarcraft.com/x.png"}, {"key": "bad", "value": "javascript:x"}]}


def _wire(monkeypatch, answers, calls):
    def post(url, **kw):
        calls.append(("token", url, kw.get("auth")))
        return _Answer(200, {"access_token": "tok", "expires_in": 3600})

    def get(url, **kw):
        calls.append(("get", url, kw["params"]["namespace"], kw["headers"]["Authorization"]))
        for end, answer in answers.items():
            if url.endswith(end):
                return answer
        return _Answer(404, {"code": 404})
    monkeypatch.setattr(blizzard.httpx, "post", post)
    monkeypatch.setattr(blizzard.httpx, "get", get)


def test_without_a_key_blizzard_is_not_asked(site, monkeypatch):
    calls: list = []
    _wire(monkeypatch, {}, calls)
    b = blizzard.Blizzard(site.db, site.cfg)
    assert not b.ready and b.character("Dalia") == {"ok": False, "status": 0} and calls == []


def test_a_character_is_read_and_kept_for_six_hours(make_site, monkeypatch):
    site = make_site(blizzard_client_id="id", blizzard_client_secret="s3cret")
    calls: list = []
    _wire(monkeypatch, {"/character/dalia": _Answer(200, PROFILE), "/equipment": _Answer(200, GEAR), "/character-media": _Answer(200, MEDIA)}, calls)
    b = blizzard.Blizzard(site.db, site.cfg)
    ch = b.character("Dalia")
    assert ch["ok"] and ch["profile"]["class"] == "Rogue" and ch["profile"]["guild"] == "Amazing" and ch["profile"]["last_login"] == 1797000000
    assert ch["gear"] == {"HEAD": {"slot": "HEAD", "slot_name": "Head", "item_id": 16908, "name": "Bloodfang Hood", "quality": 4,
                                   "ilvl": 76, "enchants": ["+8 Agility"]}}
    assert ch["media"] == {"main-raw": "https://render.worldofwarcraft.com/x.png"}
    assert [c[0] for c in calls] == ["token", "get", "get", "get"]
    assert calls[1][1] == "https://eu.api.blizzard.com/profile/wow/character/dalia" and calls[1][2] == "profile-forever-eu"
    assert calls[0][2] == ("id", "s3cret") and calls[1][3] == "Bearer tok"
    b.character("Dalia")
    assert len(calls) == 4, "the second look comes from the cache"
    assert "s3cret" not in "".join(str(r["body"]) for r in site.db.w("SELECT body FROM blizzard_cache"))
    site.db.set("sw_blizzard", "1")                                             # the page shows the picture in its enlarging window
    page = site.client("officer").get("/c/Dalia").text
    assert '<div class="render"><img src="https://render.worldofwarcraft.com/x.png"' in page


def test_a_character_blizzard_does_not_know_is_asked_again_only_after_a_while(make_site, monkeypatch):
    site = make_site(blizzard_client_id="id", blizzard_client_secret="s3cret")
    calls: list = []
    _wire(monkeypatch, {}, calls)
    b = blizzard.Blizzard(site.db, site.cfg)
    assert b.character("Nobody Here") == {"ok": False, "status": 404}
    assert calls[1][1].endswith("/character/nobody-here")
    b.character("Nobody Here")
    assert len(calls) == 2


def test_no_network_is_no_crash_and_the_character_page_still_shows(make_site, monkeypatch):
    site = make_site(blizzard_client_id="id", blizzard_client_secret="s3cret")

    def down(*a, **kw):
        raise httpx.ConnectError("no route")
    monkeypatch.setattr(blizzard.httpx, "post", down)
    monkeypatch.setattr(blizzard.httpx, "get", down)
    assert blizzard.Blizzard(site.db, site.cfg).character("Dalia") == {"ok": False, "status": 0}
    site.db.set("sw_blizzard", "1")
    name = site.guild.members[3]["name"]
    assert site.client("member").get(f"/c/{name}").status_code == 200
    r = site.post(site.client("admin"), "/admin/blizzard", {"name": name})
    assert r.status_code == 200 and "s3cret" not in r.text
