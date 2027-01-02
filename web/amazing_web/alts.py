"""One raid sign-up for all characters of a player: the hub's `Features/Raids/OrgAlts.lua` for the website.

Days, dates, hours, nights, raids, wishes and the offer to lead are the player's; roles and priority are each
character's. A record belongs to one character and also names the player's others: `p`, and `a1` to `a5` as
"<p><roles> <name>" (shared/schema.md 8). `merge` reads a player's records as one sign-up, as the hub does.
"""

from __future__ import annotations

import re
from typing import Any, Callable

from .raidweek import mkey, short

FIELDS = ("a1", "a2", "a3", "a4", "a5")
SHARED = ("v", "at", "ok", "s", "n", "w", "d", "d2", "d3", "h", "b", "b2", "b3", "m", "l", "e", "x", "web")
NAMES = {1: "First choice", 2: "Also good", 3: "Only if needed", 0: "Not raiding"}


def priority(p: Any) -> int | None:
    return p if isinstance(p, int) and not isinstance(p, bool) and p in NAMES else None


def read(text: Any) -> tuple[str, str, int] | None:
    """"2HD Ann Tester" -> (name, roles, priority); None when it is odd."""
    m = re.fullmatch(r"([0-3])([THD]*) ([^\s\x00-\x1f\x7f|][^\x00-\x1f\x7f|]*)", text) if isinstance(text, str) else None
    if not m or len(text.encode()) > 60 or not 2 <= len(m[3].encode()) <= 48 or len(set(m[2])) < len(m[2]) or (m[1] > "0" and not m[2]):
        return None
    return m[3], m[2], int(m[1])


def signed_at(rec: dict) -> int:
    return rec.get("f") or rec.get("at") or 0


def merge(signups: dict[str, dict], owner: Callable[[str], str], name: Callable[[str], str], known: Callable[[str], bool]) -> dict[str, dict]:
    """`signups` = {member: {member, name, at, off, rec, src}}. The newest record of a player gives what is shared; for each
    character the newest word on it counts, its own before another's of the same moment. A character that is not
    raiding has `p` = 0."""
    groups: dict[str, list[tuple[str, dict]]] = {}
    for key, su in signups.items():
        # a guest is no character of a member
        groups.setdefault(key if su["rec"].get("gc") else owner(key), []).append((key, su))
    out = {}
    for player, rows in groups.items():
        named = any(su["rec"].get(f) for _, su in rows for f in FIELDS)
        if (len(rows) == 1 and not named) or rows[0][1]["rec"].get("gc"):
            out.update(rows)
            continue
        rows.sort(key=lambda r: (-r[1]["at"], r[0]))
        word: dict[str, dict] = {}
        prio: dict[str, int] = {}
        shared, first = None, None

        def say(key, su, own, roles, p, off):
            held = word.get(key)
            if held is None or (held["su"]["at"] == su["at"] and own and not held["own"]):
                word[key] = {"su": su, "own": own, "r": roles, "off": off}
                if p is not None:
                    prio[key] = p
            elif key not in prio and p is not None:
                prio[key] = p          # the newest word named none (an older client's, an officer's): the one before

        for key, su in rows:
            rec, off = su["rec"], bool(su["off"] or su["rec"].get("off"))
            if not off:
                shared = shared or su
                first = min(first or signed_at(rec), signed_at(rec))
            say(key, su, True, rec.get("r") or "", priority(rec.get("p")), off)
            for f in FIELDS:
                told = read(rec.get(f))
                other = mkey(told[0]) if told else None
                if other and other != key and known(other) and owner(other) == player:
                    say(other, su, False, told[1], told[2], off)
        for key, w in word.items():
            had = signups.get(key)
            base = {"member": key, "name": had["name"] if had else name(key)}
            if w["off"] or shared is None:
                rec = {"v": 1, "at": w["su"]["at"], "off": True, **{k: had["rec"][k] for k in ("x", "web") if had and had["rec"].get(k)}}
                out[key] = {**base, "at": w["su"]["at"], "off": True, "rec": rec, "src": w["su"]["src"]}
                continue
            rec = {f: shared["rec"][f] for f in SHARED if shared["rec"].get(f) is not None}
            rec["f"] = first
            rec["r"] = w["r"] or (had["rec"].get("r") if had else None) or shared["rec"].get("r") or "D"
            if key in prio:
                rec["p"] = prio[key]
            out[key] = {**base, "at": shared["at"], "off": False, "rec": rec, "src": shared["src"]}
    return out


def spread(rec: dict, me: str, others: list[dict], names: Callable[[str], str]) -> dict[str, dict]:
    """A saved sign-up as one record per character, each naming the others: {member: rec}. `others` = [{member, r, p}]."""
    base = {k: v for k, v in rec.items() if k not in FIELDS and k != "p"}
    if not others:
        return {me: base}
    chars = [{"member": me, "r": rec["r"], "p": rec.get("p", 1)}, *others]
    out = {}
    for c in chars:
        one = {**base, "r": c["r"] or rec["r"], "p": c["p"]}
        for f, o in zip(FIELDS, [o for o in chars if o is not c]):
            one[f] = f"{o['p']}{o['r'] if o['p'] or o['r'] else ''} {short(names(o['member']))}"
        out[c["member"]] = one
    return out


def take_off(rec: dict, me: str, others: list[str], names: Callable[[str], str]) -> dict[str, dict]:
    """A withdrawal takes every character of the player off."""
    off = {"v": 1, "at": rec["at"], "off": True, **({"x": rec["x"]} if rec.get("x") else {})}
    mine = {**{k: v for k, v in rec.items() if k not in FIELDS and k != "p"}, **off,
            **{f: f"0 {short(names(o))}" for f, o in zip(FIELDS, others)}}
    return {me: mine, **{o: dict(off) for o in others}}
