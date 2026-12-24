"""Blizzard's API for World of Warcraft: Forever: character profile, gear and picture.

Nothing here was measured from the build machine (its network cannot reach Blizzard). The paths and namespaces are
the documented ones for Forever (`profile-forever-<region>`); the parsing takes what it finds and leaves out the rest.
`/admin/blizzard` shows the raw answer of a test call, so the first contact on the server can be checked.
Answers are kept in `blizzard_cache`: a good one for 6 hours, a failed one for 30 minutes.
"""

from __future__ import annotations

import json
import time
from typing import Any

import httpx

from .config import Config
from .db import DB

GOOD, BAD, TIMEOUT = 6 * 3600, 1800, 5.0
LEFT = ["HEAD", "NECK", "SHOULDER", "BACK", "CHEST", "SHIRT", "TABARD", "WRIST"]
RIGHT = ["HANDS", "WAIST", "LEGS", "FEET", "FINGER_1", "FINGER_2", "TRINKET_1", "TRINKET_2"]
BOTTOM = ["MAIN_HAND", "OFF_HAND", "RANGED"]
QUALITY = {"POOR": 0, "COMMON": 1, "UNCOMMON": 2, "RARE": 3, "EPIC": 4, "LEGENDARY": 5, "ARTIFACT": 5, "HEIRLOOM": 3}


def slug(name: str) -> str:
    """"Name Surname" -> "name-surname" (the form Blizzard's character paths use)."""
    return "-".join(name.strip().lower().split())


class Blizzard:
    def __init__(self, db: DB, cfg: Config):
        self.db, self.cfg = db, cfg

    @property
    def ready(self) -> bool:
        return bool(self.cfg.blizzard_client_id and self.cfg.blizzard_client_secret)

    def _token(self) -> str | None:
        row = self.db.w1("SELECT at, body FROM blizzard_cache WHERE key='token'")
        if row:
            tok = json.loads(row["body"])
            if tok.get("expires", 0) > time.time() + 60:
                return tok["token"]
        try:
            r = httpx.post("https://oauth.battle.net/token", data={"grant_type": "client_credentials"},
                           auth=(self.cfg.blizzard_client_id, self.cfg.blizzard_client_secret), timeout=TIMEOUT)
            r.raise_for_status()
            data = r.json()
            token = data["access_token"]
        except (httpx.HTTPError, KeyError, ValueError):
            return None
        self.db.x("INSERT OR REPLACE INTO blizzard_cache(key, at, ok, status, body) VALUES('token', ?, 1, 200, ?)",
                  (int(time.time()), json.dumps({"token": token, "expires": time.time() + int(data.get("expires_in", 3600))})))
        return token

    def get(self, path: str, namespace: str = "profile", fresh: bool = False) -> tuple[int, Any]:
        """(HTTP status, parsed answer). 0 = could not ask (no key, no network)."""
        if not self.ready:
            return 0, None
        key = f"{namespace}:{path}"
        row = self.db.w1("SELECT at, ok, status, body FROM blizzard_cache WHERE key=?", (key,))
        if row and not fresh and time.time() - row["at"] < (GOOD if row["ok"] else BAD):
            return row["status"], json.loads(row["body"]) if row["body"] else None
        token = self._token()
        if not token:
            return 0, None
        region = self.cfg.region
        try:
            r = httpx.get(f"https://{region}.api.blizzard.com{path}", timeout=TIMEOUT,
                          params={"namespace": f"{namespace}-forever-{region}", "locale": "en_GB"},
                          headers={"Authorization": f"Bearer {token}"})
            status = r.status_code
            data = r.json() if r.headers.get("content-type", "").startswith("application/json") else None
        except (httpx.HTTPError, ValueError):
            status, data = 0, None
        self.db.x("INSERT OR REPLACE INTO blizzard_cache(key, at, ok, status, body) VALUES(?,?,?,?,?)",
                  (key, int(time.time()), int(status == 200), status, json.dumps(data) if data is not None else None))
        return status, data

    # ------------------------------------------------------------------ a character

    def character(self, name: str) -> dict:
        base = f"/profile/wow/character/{slug(name)}"
        st, profile = self.get(base)
        if st != 200 or not isinstance(profile, dict):
            return {"ok": False, "status": st}
        _, gear = self.get(base + "/equipment")
        _, media = self.get(base + "/character-media")
        return {"ok": True, "status": st, "profile": parse_profile(profile), "gear": parse_gear(gear), "media": parse_media(media)}


def _name(v: Any) -> str:
    if isinstance(v, dict):
        v = v.get("name") or v.get("display_string") or ""
        return _name(v) if isinstance(v, dict) else str(v)
    return str(v or "")


def parse_profile(p: dict) -> dict:
    out = {"name": _name(p.get("name")), "level": p.get("level"), "race": _name(p.get("race")), "class": _name(p.get("character_class")),
           "gender": _name(p.get("gender")), "guild": _name(p.get("guild")), "ilvl": p.get("equipped_item_level") or p.get("average_item_level"),
           "points": p.get("achievement_points"), "last_login": (p.get("last_login_timestamp") or 0) // 1000 or None,
           "title": _name(p.get("active_title")), "surname": p.get("surname") if isinstance(p.get("surname"), str) else ""}
    return {k: v for k, v in out.items() if v not in (None, "")}


def parse_gear(g: Any) -> dict[str, dict]:
    out: dict[str, dict] = {}
    for it in (g or {}).get("equipped_items", []) if isinstance(g, dict) else []:
        if not isinstance(it, dict):
            continue
        slot = (it.get("slot") or {}).get("type") if isinstance(it.get("slot"), dict) else None
        item_id = (it.get("item") or {}).get("id") if isinstance(it.get("item"), dict) else None
        if not slot or not item_id:
            continue
        q = (it.get("quality") or {}).get("type") if isinstance(it.get("quality"), dict) else None
        ench = [_name(e) for e in it.get("enchantments") or [] if isinstance(e, dict)]
        out[slot] = {"slot": slot, "slot_name": _name(it.get("slot")), "item_id": int(item_id), "name": _name(it.get("name")),
                     "quality": QUALITY.get(q, 1), "ilvl": (it.get("level") or {}).get("value") if isinstance(it.get("level"), dict) else None,
                     "enchants": [e for e in ench if e]}
    return out


def parse_media(m: Any) -> dict[str, str]:
    out: dict[str, str] = {}
    if not isinstance(m, dict):
        return out
    for a in m.get("assets") or []:
        if isinstance(a, dict) and isinstance(a.get("value"), str) and a["value"].startswith("https://"):
            out[str(a.get("key"))] = a["value"]
    for old, key in (("render_url", "main"), ("avatar_url", "avatar"), ("bust_url", "inset")):
        if isinstance(m.get(old), str) and m[old].startswith("https://"):
            out.setdefault(key, m[old])
    return out
