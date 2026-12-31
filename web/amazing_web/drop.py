"""What waits for the game: the answer of `GET /api/drop` (shared/schema.md 10).

Nothing is queued: each call compares the website's sign-ups, published weeks, seat answers and wishlists with what the archive
already got back from the game. What the game has at the same time or newer is left out, so the list empties itself,
and any number of companions may ask. The companion writes the answer into the hub's `Inbox.lua`; the hub reads it with
`Features/Raids/OrgInbox.lua`.
"""

from __future__ import annotations

import hashlib
import json
import re
import secrets
from typing import Any

from .archive import Guild
from .db import DB, loads, now
from .planner import realm_of
from .raidweek import mkey, raids_of, seats_of, week_of

VERSION = 1
SIGNUP_DAYS = 30          # an older sign-up no longer counts anywhere
MAX_SIGNUPS = 400
MAX_WISHLISTS = 400
_NAME_BAD = re.compile(r"[\x00-\x1f\x7f|]")


# ---------------------------------------------------------------------- the companions' keys

def _hash(key: str) -> str:
    return hashlib.sha256(key.encode()).hexdigest()


def make_key(db: DB, user_id: int, name: str) -> str:
    """A new key for this person; the one before stops working. Shown once: only its hash is stored."""
    key = secrets.token_urlsafe(32)
    db.x("INSERT INTO companion_keys(user_id, name, hash, created) VALUES(?,?,?,?) ON CONFLICT(user_id) DO UPDATE SET"
         " name=excluded.name, hash=excluded.hash, created=excluded.created, used=NULL", (user_id, name, _hash(key), now()))
    return key


def key_owner(db: DB, key: str) -> int | None:
    if not key:
        return None
    r = db.w1("SELECT user_id, used FROM companion_keys WHERE hash=?", (_hash(key),))
    if not r:
        # from the package the bot hands out: good until a newer one is made here or it is taken back here
        b = db.a1("SELECT user_id, created FROM website_keys WHERE hash=?", (_hash(key),))
        return b["user_id"] if b and b["created"] > _made_here(db, b["user_id"]) else None
    b = db.a1("SELECT created FROM website_keys WHERE user_id=?", (r["user_id"],))
    if b and b["created"] > _made_here(db, r["user_id"]):
        return None
    if now() - (r["used"] or 0) > 60:
        db.x("UPDATE companion_keys SET used=? WHERE user_id=?", (now(), r["user_id"]))
    return r["user_id"]


def _made_here(db: DB, user_id: int) -> int:
    r = db.w1("SELECT created FROM companion_keys WHERE user_id=?", (user_id,))
    return r["created"] if r else 0


def take_back(db: DB, user_id: int) -> None:
    """No key of this person works any more, the bot's neither: the row stays, with a hash no key has."""
    db.x("INSERT INTO companion_keys(user_id, name, hash, created) VALUES(?,NULL,?,?) ON CONFLICT(user_id) DO UPDATE SET"
         " hash=excluded.hash, created=excluded.created, used=NULL", (user_id, f"taken back {user_id}", now()))


def keys(db: DB) -> list[dict]:
    """The keys that work, one per person: { user_id, name, created, used, bot }."""
    out = {r["user_id"]: {**dict(r), "bot": False} for r in db.w("SELECT user_id, name, hash, created, used FROM companion_keys")}
    for b in db.a("SELECT user_id, name, hash, created FROM website_keys"):
        if b["created"] > out.get(b["user_id"], {"created": 0})["created"]:
            out[b["user_id"]] = {**dict(b), "used": None, "bot": True}
    live = [k for k in out.values() if not k.pop("hash").startswith("taken back")]
    return sorted(live, key=lambda k: (k["name"] or "").lower())


def key_file(base_url: str, key: str) -> str:
    """`website.toml`, which the officer puts into the companion's folder."""
    return ("# GuildLedger companion: your personal key for the guild website.\n"
            "# Put this file into the companion's folder: it takes the key over and deletes the file. Never send it to anyone.\n"
            f"url = {json.dumps(base_url)}\nkey = {json.dumps(key)}\n")


# ---------------------------------------------------------------------- what waits

class _Names:
    """Member keys ("name" in lower case) back to the game's own ("Name-Realm")."""

    def __init__(self, g: Guild):
        self.g, self.realm = g, realm_of(g)

    def key(self, member: str) -> str:
        m = self.g.index.get(member)
        name = m["name"] if m else member
        return f"{name}-{self.realm}" if self.realm and "-" not in name else name


def _signups(g: Guild, names: _Names) -> list[dict]:
    game = {r["member"]: r["at"] or 0 for r in g.db.a("SELECT member, at FROM raid_signups WHERE guild=?", (g.key,))}
    game = {m: at - (at == g.only_members_have("signup").get(m)) for m, at in game.items()}
    linked = {g.owner(m) for m in g.uid_by_member}
    out = []
    for r in g.db.w("SELECT member, at, off, rec FROM signups WHERE at>? ORDER BY at DESC LIMIT ?",
                    (now() - SIGNUP_DAYS * 86400, MAX_SIGNUPS)):
        m, rec = g.index.get(r["member"]), loads(r["rec"], {})
        if r["at"] <= game.get(r["member"], 0) or not isinstance(rec, dict) or not m or not m["in_guild"]:
            continue
        # the member's own needs their linked character; one an officer entered (`x`) needs none
        if g.owner(r["member"]) not in linked and not rec.get("x"):
            continue
        if r["off"]:
            rec = {"v": 1, "at": r["at"], "off": True, **({"x": rec["x"]} if rec.get("x") else {})}
        else:
            rec = {k: v for k, v in rec.items() if k != "off" and v is not None
                   and not (k in ("b", "b2", "b3", "x") and _NAME_BAD.search(str(v)))}
        out.append({"k": names.key(r["member"]), "r": {**rec, "web": True}})
    return out


def _plan_out(plan: dict, names: _Names, ev: Any) -> dict:
    raids = []
    for r in raids_of(plan):
        raid = {k: r[k] for k in ("id", "size", "gid", "night", "st", "xt", "second", "of", "hand") if r.get(k) not in (None, False)}
        raid["gid"] = int(r.get("gid") or 0)
        raid["seats"] = [{"k": names.key(mkey(s["k"])), "r": s["r"]} for s in seats_of(r)]
        if r.get("lead"):
            raid["lead"] = names.key(mkey(r["lead"]))
        raids.append(raid)
    reasons = {}
    for member, by_size in (plan.get("reasons") or {}).items():
        if isinstance(by_size, dict) and by_size:
            reasons[names.key(mkey(member))] = {str(k): str(v)[:60] for k, v in by_size.items()}
    ids = {r["id"] for r in raids}
    out = {"week": plan["week"], "mode": "fresh", "raids": raids, "reasons": reasons}
    ev = {k: v for k, v in ev.items() if k in ids and isinstance(v, str)} if isinstance(ev, dict) else {}
    return {**out, "ev": ev} if ev else out


def _plans(g: Guild, names: _Names, weeks: list[int]) -> list[dict]:
    out = []
    for week in weeks:
        w = g.db.w1("SELECT rev, at, by, plan FROM plans WHERE week=? AND state='published'", (week,))
        if not w:
            continue
        a = g.db.a1("SELECT rev, at, plan FROM raid_plans WHERE guild=? AND week=?", (g.key, week))
        rev, plan = w["rev"], loads(w["plan"], None)
        if not isinstance(plan, dict) or (a and (a["at"] or 0) >= w["at"]):
            continue                                   # the game has this one already, or a newer one of its own
        if a and a["rev"] >= rev:
            # An officer published in the game before this one, but it reached the archive later. The website shows its
            # own as the newer; in the game the higher revision wins, so it gets one, and keeps it.
            rev = a["rev"] + 1
            g.db.x("UPDATE plans SET rev=? WHERE week=? AND state='published' AND at=?", (rev, week, w["at"]))
        plan["week"] = week
        out.append({"rev": rev, "at": w["at"], "by": (_NAME_BAD.sub("", w["by"] or "") or "Website")[:48],
                    "v": _plan_out(plan, names, (loads(a["plan"], {}) or {}).get("ev") if a else None)})
    return out


def _answers(g: Guild, names: _Names, weeks: list[int]) -> list[dict]:
    out = []
    for week in weeks:
        p, a = g.plan(week), g.db.a1("SELECT answers FROM raid_plans WHERE guild=? AND week=?", (g.key, week))
        game = loads(a["answers"], {}) if a else {}
        for raid in raids_of((p or {}).get("plan")):
            had = game.get(raid["id"]) if isinstance(game, dict) else None
            had = {mkey(k): (v.get("t") or 0) for k, v in had.items() if isinstance(v, dict)} if isinstance(had, dict) else {}
            seated = {mkey(s["k"]) for s in seats_of(raid)}
            for r in g.db.w("SELECT member, a, at FROM answers WHERE week=? AND raid=?", (week, raid["id"])):
                if r["member"] in seated and r["at"] > had.get(r["member"], 0):
                    out.append({"w": week, "id": raid["id"], "k": names.key(r["member"]), "a": r["a"], "t": r["at"]})
    return out


def _wishes(g: Guild, names: _Names) -> list[dict]:
    linked = {g.owner(m) for m in g.uid_by_member}
    out = []
    for member, rec in g.wishlists.items():            # a list the game has at the same time or newer is not "web"
        m = g.index.get(member)
        if rec["src"] == "web" and m and m["in_guild"] and g.owner(member) in linked:
            out.append({"k": names.key(member), "at": rec["at"], "w": rec["w"]})
    return sorted(out, key=lambda r: -r["at"])[:MAX_WISHLISTS]


def waiting_for_member(g: Guild, uid: int, signups: bool, wishes: bool) -> dict:
    """For a member's companion: what waits for their own characters, and which characters those are. Nobody else's."""
    own = characters(g, uid)
    out = waiting(g, signups, False, wishes)
    for part in ("signups", "wishes"):
        out[part] = [r for r in out[part] if mkey(r["k"]) in own]
    return {**out, "characters": sorted(own.values())}


def characters(g: Guild, uid: int) -> dict[str, str]:
    return {m["member"]: m["name"] for m in g.user_chars(uid) if m["in_guild"]}


def waiting(g: Guild, signups: bool, plans: bool, wishes: bool = False) -> dict:
    """Everything that waits for the game. A switch that is off leaves its lists empty."""
    names, week = _Names(g), week_of()
    weeks = [week + i for i in range(9)]               # this one and the eight the builder reaches
    return {"v": VERSION, "at": now(), "guild": g.cfg.guild_name,
            "signups": _signups(g, names) if signups else [],
            "plans": _plans(g, names, weeks) if plans else [],
            "answers": _answers(g, names, weeks) if plans else [],
            "wishes": _wishes(g, names) if wishes else []}
