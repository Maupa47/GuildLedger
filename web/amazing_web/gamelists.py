"""The guild's lists as the game has them (`hub_docs`, shared/schema.md 8 "Guild lists"): calendar events, craft
orders, bank requests and needs, polls and the bulletin. Read only: changes happen in the game's Amazing Hub.

Who sees what follows the hub: an order sent to one crafter, or taken by one, is between those two. Requests to the
bank are shown to the officers and to whoever asked, as the website's own are. Votes are counts, never names.
"""

from __future__ import annotations

import re
from typing import Any

from . import catalog
from .db import loads
from .raidweek import mkey, short

OPEN_DAYS = 7           # CraftOrders.OPEN_DAYS: an order nobody took runs out
KINDS = {"RAID": "raid", "DUNGEON": "dungeon", "PVP": "pvp", "FARM": "farm", "SOCIAL": "social", "OTHER": "event"}
ANSWERS = {"yes": "yes", "tentative": "maybe", "no": "no"}
_CODES = re.compile(r"\|c[0-9a-fA-F]{8}|\|r|\|T.*?\|t|\|H.*?\|h|\|h|\|n")


def text(v: Any, limit: int = 300) -> str:
    """Text a player typed in the game, without the game's colour and link codes."""
    return _CODES.sub("", v).replace("|", "").strip()[:limit] if isinstance(v, str) else ""


def num(v: Any) -> int:
    return int(v) if isinstance(v, (int, float)) and abs(v) < 1e15 else 0


def _table(v: Any) -> dict:
    return v if isinstance(v, dict) else {}


def _docs(g, kind: str) -> list[tuple[str, dict]]:
    return [(r["id"], _table(loads(r["rec"], {}))) for r in
            g.db.a("SELECT id, rec FROM hub_docs WHERE guild=? AND kind=? AND gone=0", (g.key, kind))]


def events(g, start: int, end: int) -> list[dict]:
    """The hub's calendar without the raids of the published weeks, which the website shows by themselves."""
    planned = {str(e) for r in g.db.a("SELECT plan FROM raid_plans WHERE guild=?", (g.key,))
               for e in _table(_table(loads(r["plan"], {})).get("ev")).values()}
    out = []
    for eid, e in _docs(g, "calevent"):
        t = num(e.get("when"))
        if not start <= t < end or e.get("canceled") or eid in planned:
            continue
        answers = [{"member": mkey(k), "name": text(v.get("name"), 48) or short(k), "a": ANSWERS[v["status"]]}
                   for k, v in _table(e.get("rsvps")).items() if isinstance(v, dict) and v.get("status") in ANSWERS]
        out.append({"id": eid, "t": t, "title": text(e.get("title"), 120) or "Event", "kind": KINDS.get(e.get("kind"), "raid"),
                    "text": text(e.get("note"), 1500), "by": short(text(e.get("author"), 60)),
                    "answers": sorted(answers, key=lambda a: (list(ANSWERS.values()).index(a["a"]), a["name"]))})
    return sorted(out, key=lambda e: e["t"])


def orders(g, mine: set[str], now: int) -> list[dict]:
    """The open orders for everybody, and those this member asked for, was asked for or took."""
    out = []
    for oid, o in _docs(g, "craftorder"):
        st, ts, item = o.get("st"), num(o.get("ts")), num(o.get("item"))
        who, to, cr = mkey(o.get("who")), mkey(o.get("to") or ""), mkey(o.get("cr") or "")
        if st not in ("open", "accepted", "mats") or not item or (st == "open" and now - ts > OPEN_DAYS * 86400):
            continue
        if not ((st == "open" and not to) or {who, to, cr} & mine):
            continue
        made_by = [r for r in catalog.recipes_by_item().get(item, []) if r.get("spell")]
        spells = [int(r["spell"]) for r in made_by]
        crafters = {p["member"]: p["who"] for s in spells for p in g.crafters(s)}
        out.append({"id": oid, "item_id": item, "what": catalog.name_of(item, made_by[0].get("name") if made_by else None), "qty": num(o.get("n")) or 1, "name": g.name(who),
                    "state": "open" if st == "open" else "taken", "crafter": g.name(cr) if cr else "", "to": g.name(to) if to else "",
                    "mats_sent": st == "mats", "own_mats": o.get("mode") != "own", "tip": num(o.get("tip")),
                    "note": text(o.get("note"), 200), "created": ts, "mine": who in mine, "for_me": bool({to, cr} & mine),
                    "can": sorted(crafters.values()), "i_can": who not in mine and bool(set(crafters) & mine)})
    return sorted(out, key=lambda o: (o["state"] != "open", -o["created"]))


def bank_requests(g, mine: set[str], officer: bool, now: int) -> list[dict]:
    """Open requests, and the closed ones of the last week."""
    out = []
    for rid, r in _docs(g, "bankreq"):
        who, st, item = mkey(r.get("who")), r.get("st"), num(r.get("item"))
        if not item or not (officer or who in mine) or (st != "open" and num(r.get("at")) < now - 7 * 86400):
            continue
        out.append({"id": rid, "item_id": item, "item_name": catalog.name_of(item), "qty": num(r.get("n")) or 1, "name": g.name(who),
                    "note": text(r.get("note"), 200), "created": num(r.get("ts")), "by": short(text(r.get("by"), 60)),
                    "state": {"done": "done", "declined": "denied", "cancelled": "cancelled"}.get(st, "open")})
    return sorted(out, key=lambda r: (r["state"] != "open", -r["created"]))


def bank_needs(g) -> list[dict]:
    """What the officers want the bank to hold, the shortest supply first."""
    out = []
    for _, d in _docs(g, "bankneeds"):
        for i, n in _table(d.get("needs")).items():
            want = num(_table(n).get("n"))
            if i.isdigit() and want > 0:
                have = g.bank["stock"].get(int(i), 0)
                out.append({"item_id": int(i), "name": catalog.name_of(int(i)), "want": want, "have": have, "note": text(n.get("note"), 200)})
    return sorted(out, key=lambda n: (min(1, n["have"] / n["want"]), n["name"]))


def polls(g, mine: set[str]) -> list[dict]:
    out = []
    for pid, p in _docs(g, "poll"):
        options = [text(x, 120) for x in p.get("options") or [] if isinstance(x, str)]
        votes = {mkey(k): num(v) for k, v in _table(p.get("votes")).items() if 1 <= num(v) <= len(options)}
        count = [sum(1 for v in votes.values() if v == i) for i in range(1, len(options) + 1)]
        my = {v for k, v in votes.items() if k in mine}
        if options:
            out.append({"id": pid, "title": text(p.get("question"), 200), "over": bool(p.get("closed")), "name": short(text(p.get("author"), 60)),
                        "created": num(p.get("ts")), "voters": len(votes), "top": max(count),
                        "opts": [{"text": o, "n": count[i], "mine": i + 1 in my} for i, o in enumerate(options)]})
    out.sort(key=lambda p: (p["over"], -p["created"]))
    return out[:20]


def bulletin(g, now: int, limit: int = 4) -> list[dict]:
    out = []
    for _, d in _docs(g, "bulletin"):
        for m in d.get("messages") or []:
            exp = num(_table(m).get("exp"))
            if _table(m) and text(m.get("text")) and (exp <= 0 or exp > now):
                out.append({"text": text(m["text"], 400), "name": short(text(m.get("author"), 60)), "created": num(m.get("ts"))})
    return sorted(out, key=lambda m: -m["created"])[:limit]
