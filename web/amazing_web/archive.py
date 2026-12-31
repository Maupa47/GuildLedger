"""What the website reads from the bot's archive (read-only) and how it joins it with its own data.

One `Guild` per request: it remembers what it already read. Table and column names: shared/schema.md and the
DDL in bot/guildledger_bot/archive (store.py, loot.py, hubdata.py) and community (link.py, signup.py).
"""

from __future__ import annotations

import time
from functools import cached_property
from typing import Any

from . import alts, catalog, reliability
from .db import DB, loads
from .raidweek import as_list, mkey, raids_of, seats_of, short

CLASSES = ("warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid",
           "deathknight", "monk", "demonhunter", "evoker")


CLASS_NAMES = {"deathknight": "Death Knight", "demonhunter": "Demon Hunter"}
# WoW's skill-line ids, the `prof` of a `hub_profs` row (the same table as the bot's community/crafts.py)
PROFESSIONS = {164: "Blacksmithing", 165: "Leatherworking", 171: "Alchemy", 182: "Herbalism", 186: "Mining",
               197: "Tailoring", 202: "Engineering", 333: "Enchanting", 393: "Skinning", 755: "Jewelcrafting",
               773: "Inscription", 185: "Cooking", 129: "First Aid", 356: "Fishing"}
SECONDARY = {185, 129, 356}
# a chat row's `stream` (shared/schema.md): the letter the collectors write, and the word the website shows
STREAMS = {"g": "Guild", "o": "Officer", "d": "Discord", "x": "Other"}


def cls_token(name: str | None) -> str:
    t = "".join(c for c in (name or "").lower() if c.isalpha())
    return t if t in CLASSES else ""


def class_name(token: str | None) -> str:
    """"HUNTER" (as the game's roster gives it) or "hunter" -> "Hunter"."""
    t = cls_token(token)
    return CLASS_NAMES.get(t, t.capitalize()) if t else (token or "").strip().title()


def prof_name(pid: Any) -> str:
    try:
        return PROFESSIONS.get(int(pid), f"Profession {int(pid)}")
    except (TypeError, ValueError):
        return "Profession"


WISHES_MAX = 60           # as in the hub (Features/Wishes/Wishes.lua, W.MAX)


def wish_ids(v) -> list[int]:
    """The IDs of a wishlist as they may be used: whole, each item once. A negative one was for the off spec until 0.16.0."""
    return list(dict.fromkeys(abs(i) for i in as_list(v)[:WISHES_MAX]
                              if isinstance(i, int) and not isinstance(i, bool) and 0 < abs(i) < 10_000_000))


class Guild:
    def __init__(self, db: DB, cfg):
        self.db, self.cfg = db, cfg

    # ------------------------------------------------------------------ the guild and its characters

    @cached_property
    def key(self) -> str:
        rows = self.db.a("SELECT g.guild, g.name, (SELECT COUNT(*) FROM members m WHERE m.guild=g.guild) n FROM guilds g")
        for r in rows:
            if (r["name"] or "").lower() == self.cfg.guild_name.lower():
                return r["guild"]
        return max(rows, key=lambda r: r["n"])["guild"] if rows else ""

    @cached_property
    def all_members(self) -> list[dict]:
        out = []
        for r in self.db.a("SELECT * FROM members WHERE guild=? ORDER BY rank_index, name COLLATE NOCASE", (self.key,)):
            d = dict(r)
            d["member"], d["cls"] = mkey(d["name"]), cls_token(d["class"])
            d["class_name"] = class_name(d["class"])
            out.append(d)
        return out

    @cached_property
    def members(self) -> list[dict]:
        return [m for m in self.all_members if m["in_guild"]]

    @cached_property
    def index(self) -> dict[str, dict]:
        idx = {m["member"]: m for m in self.all_members if not m["in_guild"]}
        idx.update({m["member"]: m for m in self.members})
        return idx

    @cached_property
    def links(self) -> list[dict]:
        return [dict(r) for r in self.db.a(
            "SELECT guid, name, discord_user_id, tag, linked_at FROM links WHERE guild=?", (self.key,))]

    @cached_property
    def uid_by_member(self) -> dict[str, int]:
        return {mkey(link["name"]): link["discord_user_id"] for link in self.links}

    @cached_property
    def owners(self) -> dict[str, str]:
        """character -> the player's main character (both as member keys)."""
        own: dict[str, str] = {}
        for r in self.db.a("SELECT member, alts FROM standings WHERE guild=? AND pool=''", (self.key,)):
            for alt in loads(r["alts"], []) or []:
                own[mkey(alt)] = r["member"]
        for r in self.db.a("SELECT alt, main FROM alt_links WHERE guild=? AND removed=0 AND main IS NOT NULL", (self.key,)):
            if mkey(r["alt"]) != mkey(r["main"]):
                own[mkey(r["alt"])] = mkey(r["main"])
        mains = {r["discord_user_id"]: r["guid"] for r in self.db.a(
            "SELECT discord_user_id, guid FROM link_mains WHERE guild=?", (self.key,))}
        by_user: dict[int, list[dict]] = {}
        for link in self.links:
            by_user.setdefault(link["discord_user_id"], []).append(link)
        for uid, chars in by_user.items():
            keys = [mkey(c["name"]) for c in chars]
            picked = next((mkey(c["name"]) for c in chars if c["guid"] == mains.get(uid)), None)
            if picked is None:
                picked = next((own[k] for k in keys if k in own), None)
            if picked is None:
                def rank(k):
                    m = self.index.get(k) or {}
                    return (not m.get("in_guild"), m.get("rank_index") if m.get("rank_index") is not None else 99,
                            -(m.get("level") or 0), k)
                picked = min(keys, key=rank)
            for k in keys:
                if k != picked:
                    own[k] = picked
            own.pop(picked, None)
        for k in list(own):           # an alt of an alt belongs to the top
            seen = {k}
            while own.get(own[k]) and own[own[k]] not in seen:
                seen.add(own[k])
                own[k] = own[own[k]]
        return own

    def owner(self, member: str) -> str:
        return self.owners.get(member, member)

    @cached_property
    def chars_of(self) -> dict[str, list[str]]:
        out: dict[str, list[str]] = {}
        for alt, main in self.owners.items():
            out.setdefault(main, []).append(alt)
        return out

    def name(self, member: str) -> str:
        m = self.index.get(member)
        return m["name"] if m else member.title()

    def user_chars(self, uid: int) -> list[dict]:
        out = []
        for link in self.links:
            if link["discord_user_id"] == uid:
                m = self.index.get(mkey(link["name"]))
                out.append(m or {"name": link["name"], "member": mkey(link["name"]), "in_guild": 0, "cls": "",
                                 "class": None, "level": None, "rank_index": None, "rank_name": None, "guid": link["guid"]})
        return out

    def is_guest(self, uid: int) -> bool:
        return bool(self.db.a("SELECT 1 FROM guests WHERE user_id=?", (uid,)))

    def on_server(self, uid: int) -> bool | None:
        """Is this Discord account on our server? The bot keeps the list (`server_members`, shared/schema.md 6c): a row
        is there exactly while the person is. None while the bot has not written the list yet (an older bot)."""
        if self.db.a("SELECT 1 FROM server_members WHERE user_id=?", (uid,)):
            return True
        return False if self.db.a("SELECT 1 FROM server_members LIMIT 1") else None

    def left_server(self, uid: int) -> bool:
        """The bot saw this account leave the server (its sign-up's `signup_left`)."""
        return bool(self.db.a("SELECT 1 FROM signup_left WHERE user_id=?", (uid,)))

    def looks_only(self, uid: int) -> bool:
        """The linking week: the old Discord member role without a linked character (the bot's openweek.py)."""
        return bool(self.db.a("SELECT 1 FROM open_week WHERE user_id=? AND holds=1", (uid,)))

    @cached_property
    def week_ends(self) -> int | None:
        r = self.db.a1("SELECT value FROM state WHERE key='setup.week.ends'")
        return int(r["value"]) if r and str(r["value"]).isdigit() else None

    def claim(self, uid: int) -> dict | None:
        r = self.db.a1("SELECT name FROM claims WHERE guild=? AND discord_user_id=? ORDER BY claimed_at DESC", (self.key, uid))
        return dict(r) if r else None

    # ------------------------------------------------------------------ points and loot

    @cached_property
    def standings(self) -> list[dict]:
        rows = [dict(r) for r in self.db.a(
            "SELECT member, name, class, current, earned, spent, mode, seen_at FROM standings WHERE guild=? AND pool=''"
            " ORDER BY current DESC, name COLLATE NOCASE", (self.key,))]
        for r in rows:
            r["cls"] = cls_token(r["class"]) or (self.index.get(r["member"]) or {}).get("cls", "")
        return rows

    def balance(self, member: str) -> dict | None:
        own = self.owner(member)
        return next((s for s in self.standings if s["member"] in (own, member)), None)

    def points_log(self, member: str | None = None, limit: int = 60) -> list[dict]:
        if member:
            keys = [self.owner(member)] + self.chars_of.get(self.owner(member), [])
            marks = ",".join("?" * len(keys))
            rows = self.db.a(f"SELECT * FROM points WHERE guild=? AND pool='' AND member IN ({marks})"
                             " ORDER BY ts_utc DESC LIMIT ?", (self.key, *keys, limit))
        else:
            rows = self.db.a("SELECT * FROM points WHERE guild=? AND pool='' ORDER BY ts_utc DESC LIMIT ?", (self.key, limit))
        return [dict(r) for r in rows]

    def loot(self, member: str | None = None, item_id: int | None = None, limit: int = 60, offset: int = 0,
             since: int = 0, min_quality: int = 0) -> list[dict]:
        sql, args = "SELECT * FROM loot WHERE guild=? AND ts_utc>=?", [self.key, since]
        if member:
            keys = [self.owner(member)] + self.chars_of.get(self.owner(member), [])
            sql += f" AND member IN ({','.join('?' * len(keys))})"
            args += keys
        if item_id:
            sql += " AND item_id=?"
            args.append(item_id)
        if min_quality:
            sql += " AND quality>=?"
            args.append(min_quality)
        out = [dict(r) for r in self.db.a(sql + " ORDER BY ts_utc DESC LIMIT ? OFFSET ?", (*args, limit, offset))]
        for r in out:
            r["item_name"] = r["item_name"] or catalog.name_of(r["item_id"])
            r["quality"] = r["quality"] if r["quality"] is not None else catalog.quality_of(r["item_id"])
            r["cls"] = (self.index.get(r["member"]) or {}).get("cls", "")
        return out

    @cached_property
    def wishlists(self) -> dict[str, dict]:
        """member -> {at, w, src, r}: one list per character, the newer of the game's and the website's (shared/schema.md 8, 10).
        `w`: item IDs. `r`: the reserved ones, set in the game only; a list
        changed here keeps those still on it, as the hub does."""
        out: dict[str, dict] = {}
        for r in self.db.a("SELECT id, at, rec FROM hub_docs WHERE guild=? AND kind='wish' AND gone=0", (self.key,)):
            rec = loads(r["rec"], {}) or {}
            w, held = wish_ids(rec.get("w")), rec.get("r")
            out[r["id"]] = {"at": r["at"] or 0, "w": w, "src": "game",
                            "r": {i for i in (held[::2] if isinstance(held, list) else []) if i in w}}
        alone = self.only_members_have("wish")          # as old as the website's, but no officer's game has it yet
        for r in self.db.w("SELECT member, at, w FROM wishlists"):
            had = out.get(r["member"], {"at": 0})["at"]
            if r["at"] > had - (had > 0 and alone.get(r["member"]) == had):
                out[r["member"]] = {"at": r["at"], "w": (w := wish_ids(loads(r["w"], []))), "src": "web",
                                    "r": {i for i in out.get(r["member"], {}).get("r", ()) if i in w}}
        return out

    def only_members_have(self, kind: str) -> dict[str, int]:
        """member -> the time of a sign-up or wishlist that came from the member's own companion, while no officer's upload
        has shown it: the archive has it, the guild's game perhaps not (the bot's collection/members.py)."""
        return {r["member"]: r["at"] for r in self.db.a("SELECT member, at FROM from_members WHERE guild=? AND kind=?", (self.key, kind))}

    def unconfirmed(self, kind: str, most: int = 500) -> list[dict]:
        """What only members' companions sent so far, the newest first, each thing once: {id, t, by, ...the row}."""
        out: dict[str, dict] = {}
        for r in self.db.a("SELECT id, t, name, rec FROM unconfirmed WHERE guild=? AND kind=? ORDER BY t DESC, received_at LIMIT ?",
                           (self.key, kind, most)):
            rec = loads(r["rec"], None)
            if isinstance(rec, dict):
                out.setdefault(r["id"], {**rec, "id": r["id"], "t": r["t"], "by": r["name"]})
        return list(out.values())

    def wishlist(self, member: str) -> list[dict]:
        """The items of a list, the reserved ones first, then by raid and boss."""
        rec = self.wishlists.get(member, {"w": [], "r": set()})
        place = {r["item_id"]: n for n, r in reversed(list(enumerate(
            r for raid in self.open_raids.values() for rows in raid["bosses"].values() for r in rows)))} if rec["w"] else {}
        rows = sorted(rec["w"], key=lambda i: (i not in rec["r"], place.get(i, 1e9), i))
        return [{"item_id": i, "item_name": catalog.name_of(i), "quality": catalog.quality_of(i, 4), "reserved": i in rec["r"]} for i in rows]

    @cached_property
    def wished(self) -> dict[int, list[dict]]:
        """item -> who in the guild wishes for it: who reserved it first, then by name."""
        out: dict[int, list[dict]] = {}
        for member, rec in self.wishlists.items():
            m = self.index.get(member)
            if not m or not m["in_guild"]:
                continue
            for i in rec["w"]:
                out.setdefault(i, []).append({"member": member, "name": m["name"], "cls": m.get("cls", ""), "reserved": i in rec["r"]})
        for rows in out.values():
            rows.sort(key=lambda w: (not w["reserved"], w["name"]))
        return out

    def wishers(self, item_id: int) -> list[dict]:
        return self.wished.get(item_id, [])

    @cached_property
    def open_raids(self) -> dict[int, dict]:
        """The raids that are in the game: those we know drops of. instance -> {name, bosses: {boss: [item, ...]}, items}."""
        own = {r["item"] for r in catalog.listed()}
        ids = {r["instance"] for r in catalog.listed()} | {r["instance_id"] for r in self.db.a(
            "SELECT DISTINCT instance_id FROM item_sources WHERE guild=? AND kind='raid'", (self.key,))}
        out = {}
        for i in ids:
            info = catalog.instances().get(i) or {}
            # green gear and materials fall everywhere. A boss's own green book or bag stays (as in the hub, Wishes.lua)
            bosses = {b: rows for b, rows in ((b, [r for r in rows if r["quality"] != 2 or r["item_id"] in own]) for b, rows in self.drops_of(i).items()) if rows}
            if info.get("kind") == "raid" and bosses:
                out[i] = {"name": info["name"], "bosses": {b: sorted(rows, key=lambda r: r["name"]) for b, rows in bosses.items()},
                          "items": {r["item_id"] for rows in bosses.values() for r in rows}}
        return dict(sorted(out.items(), key=lambda kv: kv[1]["name"]))

    def raid_item(self, item_id: int) -> bool:
        return any(item_id in r["items"] for r in self.open_raids.values())

    # ------------------------------------------------------------------ raids that happened

    def raids(self, limit: int = 40, since: int = 0) -> list[dict]:
        out = []
        for r in self.db.a("SELECT * FROM raids WHERE guild=? AND start_ts>=? ORDER BY start_ts DESC LIMIT ?",
                           (self.key, since, limit)):
            d = dict(r)
            d["bosses"] = [b for b in as_list(loads(r["bosses"], [])) if isinstance(b, dict)]
            d["players"] = [str(p) for p in as_list(loads(r["players"], []))]
            d["kills"] = sum(1 for b in d["bosses"] if b.get("ok"))
            out.append(d)
        return out

    def raid(self, rid: str) -> dict | None:
        r = self.db.a1("SELECT * FROM raids WHERE guild=? AND id=?", (self.key, rid))
        if not r:
            return None
        d = dict(r)
        d["bosses"] = [b for b in as_list(loads(r["bosses"], [])) if isinstance(b, dict)]
        d["players"] = sorted((str(p) for p in as_list(loads(r["players"], []))), key=str.lower)
        d["kills"] = sum(1 for b in d["bosses"] if b.get("ok"))
        end = d["end_ts"] or d["start_ts"] + 6 * 3600
        d["loot"] = [x for x in self.loot(limit=200, since=d["start_ts"] - 600) if x["ts_utc"] <= end + 1800]
        return d

    @cached_property
    def attendance(self) -> dict[str, int]:
        """player (main) -> guild raids attended."""
        out: dict[str, int] = {}
        for r in self.db.a("SELECT players FROM raids WHERE guild=? AND guild_raid=1", (self.key,)):
            for who in {self.owner(mkey(p)) for p in as_list(loads(r["players"], []))}:
                out[who] = out.get(who, 0) + 1
        return out

    @cached_property
    def nights(self) -> list[dict]:
        """Every recorded raid night (OrgRecord.lua), members as member keys; none with a bot older than the record."""
        out = []
        for r in self.db.a("SELECT rec FROM raid_nights WHERE guild=? ORDER BY start DESC", (self.key,)):
            rec = loads(r["rec"], None)
            if reliability.valid(rec):
                rec["r"] = {mkey(k): v for k, v in rec["r"].items() if isinstance(v, dict)}
                out.append(rec)
        return out

    def strikes(self, now: int) -> dict[str, dict]:
        return reliability.strikes(self.nights, now, self.owner)

    @cached_property
    def progress(self) -> list[dict]:
        """Per raid instance: bosses, first kill, number of kills. No player names (the public page uses it)."""
        seen: dict[int, dict] = {}
        for r in self.db.a("SELECT instance_id, name, size, start_ts, bosses FROM raids WHERE guild=? AND guild_raid=1"
                           " ORDER BY start_ts", (self.key,)):
            inst = seen.setdefault(r["instance_id"], {"id": r["instance_id"], "name": r["name"], "size": r["size"],
                                                      "bosses": {}, "nights": 0})
            inst["nights"] += 1
            for b in as_list(loads(r["bosses"], [])):
                if not isinstance(b, dict) or not b.get("name"):
                    continue
                e = inst["bosses"].setdefault(b.get("id") or b["name"], {"name": b["name"], "kills": 0, "first": None})
                if b.get("ok"):
                    e["kills"] += 1
                    e["first"] = e["first"] or b.get("t") or r["start_ts"]
        out = []
        for inst in seen.values():
            known = (catalog.instances().get(inst["id"] or 0) or {}).get("bosses") or []
            order = {b["name"]: i for i, b in enumerate(known)}
            for b in known:
                inst["bosses"].setdefault(b.get("id") or b["name"], {"name": b["name"], "kills": 0, "first": None})
            by_name: dict[str, dict] = {}
            for b in inst["bosses"].values():        # the catalog and the log may name one boss by two ids
                had = by_name.setdefault(b["name"], b)
                if had is not b:
                    had["kills"] += b["kills"]
                    had["first"] = min(filter(None, (had["first"], b["first"])), default=None)
            bosses = sorted(by_name.values(), key=lambda b: (order.get(b["name"], 99), b["name"]))
            down = sum(1 for b in bosses if b["kills"])
            if bosses:
                out.append({**inst, "bosses": bosses, "down": down, "total": len(bosses)})
        return sorted(out, key=lambda i: (-(i["size"] or 0), i["name"]))

    # ------------------------------------------------------------------ sign-ups and plans (game and website)

    @cached_property
    def signups(self) -> dict[str, dict]:
        """member -> {member, name, at, off, rec, src}: the newer of the game's and the website's counts, and a player's
        characters are read as one sign-up (alts.merge)."""
        out: dict[str, dict] = {}
        for r in self.db.a("SELECT member, name, at, off, rec FROM raid_signups WHERE guild=?", (self.key,)):
            out[r["member"]] = {"member": r["member"], "name": r["name"], "at": r["at"] or 0, "off": bool(r["off"]),
                                "rec": loads(r["rec"], {}) or {}, "src": "game"}
        for r in self.db.w("SELECT member, name, at, off, rec FROM signups"):
            had = out.get(r["member"])
            if had is None or r["at"] >= had["at"]:
                out[r["member"]] = {"member": r["member"], "name": r["name"], "at": r["at"], "off": bool(r["off"]),
                                    "rec": loads(r["rec"], {}) or {}, "src": "web"}
        return alts.merge(out, self.owner, self.name, self.index.__contains__)

    def signup_of(self, member: str) -> dict | None:
        """This character's sign-up; when only another of the player's characters is signed up, theirs, not raiding here."""
        su = self.signups.get(member)
        if su and not su["off"]:
            return su
        for other in self.player(member):
            o = self.signups.get(other)
            if o and not o["off"]:
                return {**o, "member": member, "name": self.name(member), "rec": {**o["rec"], "p": 0}}
        return su

    def player(self, member: str) -> list[str]:
        """The player's other characters (member keys)."""
        main = self.owner(member)
        return [k for k in [main, *self.chars_of.get(main, [])] if k != member]

    def raid_chars(self, member: str) -> list[str]:
        """The player's other characters that may sign up, the highest level first (the hub's Alts.Others)."""
        ms = [m for m in (self.index.get(k) for k in self.player(member)) if m and m["in_guild"] and (m["level"] or 0) >= 58]
        return [m["member"] for m in sorted(ms, key=lambda m: (-m["level"], m["name"]))[:len(alts.FIELDS)]]

    def plan(self, week: int) -> dict | None:
        """The published week: {week, rev, at, by, plan, answers, src}; the newer of game and website."""
        best = None
        r = self.db.a1("SELECT week, rev, at, by, plan, answers FROM raid_plans WHERE guild=? AND week=?", (self.key, week))
        if r:
            best = {"week": week, "rev": r["rev"], "at": r["at"] or 0, "by": short(r["by"]), "src": "game",
                    "plan": loads(r["plan"], {}) or {}, "answers": loads(r["answers"], {}) or {}}
        w = self.db.w1("SELECT * FROM plans WHERE week=? AND state='published'", (week,))
        if w and (best is None or w["at"] >= best["at"]):
            best = {"week": week, "rev": w["rev"], "at": w["at"], "by": w["by"], "src": "web",
                    "plan": loads(w["plan"], {}) or {}, "answers": (best or {}).get("answers", {})}
        if best is None:
            return None
        answers = best["answers"] if isinstance(best["answers"], dict) else {}
        best["answers"] = {rid: dict(v) for rid, v in answers.items() if isinstance(v, dict)}
        for a in self.db.w("SELECT raid, member, a, at FROM answers WHERE week=?", (week,)):
            for raid in raids_of(best["plan"]):
                if raid["id"] != a["raid"]:
                    continue
                for s in seats_of(raid):
                    if mkey(s["k"]) == a["member"]:
                        had = best["answers"].setdefault(raid["id"], {}).get(s["k"])
                        if not isinstance(had, dict) or (had.get("t") or 0) <= a["at"]:
                            best["answers"][raid["id"]][s["k"]] = {"a": a["a"], "t": a["at"], "web": True}
        return best

    # ------------------------------------------------------------------ professions and bank

    @cached_property
    def profs(self) -> list[dict]:
        """One row per character and profession. `name` is the profession's name and `who` the character's
        (the archive's own `name` column holds the character); `skill` is None where only the game's roster told
        of the profession and no addon sent the numbers."""
        out = []
        for r in self.db.a("SELECT member, prof, name, skill, max, spec, recipes, extra, src, seen_at FROM hub_profs WHERE guild=?",
                           (self.key,)):
            d = dict(r)
            m = self.index.get(r["member"])
            if m is not None and not m["in_guild"]:
                continue
            d["recipes"] = [int(x) for x in as_list(loads(r["recipes"], [])) if str(x).lstrip("-").isdigit()]
            d["cls"] = (m or {}).get("cls", "")
            d["who"] = self.name(r["member"]) if m else (r["name"] or short(r["member"]))
            d["name"] = prof_name(r["prof"])
            d["secondary"] = r["prof"] in SECONDARY
            out.append(d)
        out.sort(key=lambda p: (p["secondary"], p["name"], -(p["skill"] or 0), p["who"].lower()))
        return out

    def profs_of(self, member: str) -> list[dict]:
        return [p for p in self.profs if p["member"] == member]

    def crafters(self, spell: int) -> list[dict]:
        return [p for p in self.profs if spell in p["recipes"]]

    @cached_property
    def bank(self) -> dict:
        tabs = []
        for r in self.db.a("SELECT tab, name, read_at, read_by, slots FROM bank_tabs WHERE guild=? ORDER BY tab", (self.key,)):
            slots = []
            for s in as_list(loads(r["slots"], [])):
                if isinstance(s, list) and len(s) >= 3 and s[1]:
                    slots.append({"slot": s[0], "item_id": int(s[1]), "count": int(s[2] or 1),
                                  "name": catalog.name_of(s[1]), "quality": catalog.quality_of(s[1])})
            tabs.append({"tab": r["tab"], "name": r["name"] or f"Tab {r['tab']}", "read_at": r["read_at"],
                         "read_by": short(r["read_by"]), "slots": sorted(slots, key=lambda s: s["slot"])})
        money = self.db.a1("SELECT read_at, copper, read_by FROM bank_money WHERE guild=?", (self.key,))
        read = {t["tab"]: t for t in tabs}
        newer = []                                      # not in `tabs` and `stock`: nobody plans with what is not confirmed
        for u in self.unconfirmed("bank_tab"):
            t = read.get(int(u["id"]))
            if not t or u["t"] > t["read_at"]:
                newer.append({"tab": int(u["id"]), "name": u["name"] or (t or {}).get("name") or f"Tab {u['id']}", "read_at": u["t"],
                              "read_by": u["by"], "slots": [{"item_id": i, "count": n, "name": catalog.name_of(i),
                                                             "quality": catalog.quality_of(i)} for _, i, n in u["slots"]]})
        gold = next((u for u in self.unconfirmed("bank_money") if not money or u["t"] > money["read_at"]), None)
        stock: dict[int, int] = {}
        for t in tabs:
            for s in t["slots"]:
                stock[s["item_id"]] = stock.get(s["item_id"], 0) + s["count"]
        return {"tabs": tabs, "money": dict(money) if money else None, "stock": stock,
                "newer": sorted(newer, key=lambda t: t["tab"]), "newer_money": gold}

    def bank_log(self, limit: int = 100) -> list[dict]:
        out = [dict(r) for r in self.db.a("SELECT * FROM bank_log WHERE guild=? ORDER BY ts_utc DESC LIMIT ?", (self.key, limit))]
        out += [{"ts_utc": u["t"], "who": u["n"], "kind": u["ty"], "item_id": u["item"], "count": u["c"], "copper": u["g"], "from": u["by"]}
                for u in self.unconfirmed("bank_log")]
        out = sorted(out, key=lambda r: -r["ts_utc"])[:limit]
        for r in out:
            r["item_name"] = catalog.name_of(r["item_id"]) if r.get("item_id") else None
            r["quality"] = catalog.quality_of(r.get("item_id"))
        return out

    # ------------------------------------------------------------------ items: where they drop

    def sources(self, item_id: int) -> list[dict]:
        """Where the guild saw it drop, then where only a public loot list says so (count 0)."""
        out = [dict(r) for r in self.db.a(
            "SELECT instance_id, encounter_id, instance_name, kind, encounter_name, exact, count, last_ts FROM item_sources"
            " WHERE guild=? AND item_id=? ORDER BY count DESC", (self.key, item_id))]
        have = {(r["instance_id"], r["encounter_id"]) for r in out}
        for u in self.unconfirmed("drop", 5000):
            if u["item"] == item_id and (u["inst"], u["enc"]) not in have:
                have.add((u["inst"], u["enc"]))
                out.append({"instance_id": u["inst"], "encounter_id": u["enc"], "instance_name": u["iname"], "kind": "",
                            "encounter_name": u["ename"], "exact": 0, "count": 0, "last_ts": u["t"], "from": u["by"]})
        return out + [{**r, "count": 0, "last_ts": 0} for r in catalog.listed()
                      if r["item"] == item_id and (r["instance"], r["encounter"]) not in have]

    def drops_of(self, instance_id: int) -> dict[str, list[dict]]:
        """boss name -> items seen dropping there, then those only a public loot list names (count 0); bosses in raid order."""
        out: dict[str, list[dict]] = {}
        bosses = [b["name"] for b in (catalog.instances().get(instance_id) or {}).get("bosses") or []]
        for r in self.db.a("SELECT item_id, encounter_name, count FROM item_sources WHERE guild=? AND instance_id=?"
                           " ORDER BY count DESC", (self.key, instance_id)):
            out.setdefault(r["encounter_name"] or "Trash", []).append(
                {"item_id": r["item_id"], "name": catalog.name_of(r["item_id"]),
                 "quality": catalog.quality_of(r["item_id"]), "count": r["count"]})
        for r in catalog.listed():
            rows = out.setdefault(r["encounter_name"] or "Trash", []) if r["instance"] == instance_id else None
            if rows is not None and all(x["item_id"] != r["item"] for x in rows):
                rows.append({"item_id": r["item"], "name": catalog.name_of(r["item"]), "quality": catalog.quality_of(r["item"]), "count": 0})
        return dict(sorted(out.items(), key=lambda kv: (bosses.index(kv[0]) if kv[0] in bosses else 999, kv[0])))

    # ------------------------------------------------------------------ the feed

    def hidden(self) -> set[str]:
        """Characters of members who asked not to be shown in the feed."""
        ids = {r["id"] for r in self.db.w("SELECT id FROM users WHERE hide_feed=1")}
        return {mkey(link["name"]) for link in self.links if link["discord_user_id"] in ids}

    def feed(self, limit: int = 40, since: int = 0) -> list[dict]:
        hide, out = self.hidden(), []
        for r in self.db.a("SELECT ts_utc, kind, name, actor, detail FROM events WHERE guild=? AND ts_utc>=?"
                           " AND superseded_by IS NULL ORDER BY ts_utc DESC LIMIT ?", (self.key, since, limit)):
            if mkey(r["name"]) not in hide:
                out.append({"t": r["ts_utc"], "kind": r["kind"], "name": r["name"], "actor": r["actor"],
                            "detail": r["detail"], "cls": (self.index.get(mkey(r["name"])) or {}).get("cls", "")})
        for r in self.loot(limit=limit, since=since, min_quality=4):
            if r["member"] not in hide:
                out.append({"t": r["ts_utc"], "kind": "loot", "name": r["name"], "cls": r["cls"], "item_id": r["item_id"],
                            "item_name": r["item_name"], "quality": r["quality"], "detail": r["raid"]})
        first: set[tuple] = set()
        kills = []
        for r in sorted(self.raids(limit=200), key=lambda r: r["start_ts"]):
            for b in r["bosses"]:
                if b.get("ok"):
                    key = (r["instance_id"], b.get("name"))
                    kills.append({"t": b.get("t") or r["start_ts"], "kind": "first" if key not in first else "kill",
                                  "name": b.get("name"), "detail": r["name"], "raid": r["id"]})
                    first.add(key)
        out += [k for k in kills if k["t"] >= since and k["kind"] == "first"]
        for r in self.db.w("SELECT created, name, title, id FROM media WHERE removed=0 AND created>=? ORDER BY created DESC LIMIT 10", (since,)):
            out.append({"t": r["created"], "kind": "media", "name": r["name"], "detail": r["title"], "id": r["id"], "cls": ""})
        for r in self.db.w("SELECT updated, updated_by, title, slug FROM guides WHERE published=1 AND updated>=? AND updated_by IS NOT NULL"
                           " ORDER BY updated DESC LIMIT 5", (since,)):
            out.append({"t": r["updated"], "kind": "guide", "name": r["updated_by"], "detail": r["title"], "slug": r["slug"], "cls": ""})
        out.sort(key=lambda e: -e["t"])
        return out[:limit]

    # ------------------------------------------------------------------ chat archive (members: the guild channel), collectors, errors

    def chat(self, streams: tuple[str, ...] | list[str] = (), text: str = "", before: int = 0, limit: int = 200) -> list[dict]:
        """Chat lines, newest first, of the given channels (`STREAMS` letters; none = all). Each line knows its
        writer's class and, when an alt wrote it, the main."""
        sql, args = "SELECT ts_utc, stream, author, text, from_discord FROM chat WHERE guild=? AND deleted=0", [self.key]
        if streams:
            sql += f" AND stream IN ({','.join('?' * len(streams))})"
            args += list(streams)
        if text:
            sql += " AND (text LIKE ? ESCAPE '\\' OR author LIKE ? ESCAPE '\\')"
            like = "%" + text.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"
            args += [like, like]
        if before:
            sql += " AND ts_utc<?"
            args.append(before)
        rows = [dict(r) for r in self.db.a(sql + " ORDER BY ts_utc DESC LIMIT ?", (*args, limit))]
        if not streams or "g" in streams:
            find = text.lower()
            rows += [{"ts_utc": u["t"], "stream": "g", "author": u["a"], "text": u["m"], "from_discord": u["fd"], "from": u["by"]}
                     for u in self.unconfirmed("chat", 5000)
                     if (not before or u["t"] < before) and (find in u["m"].lower() or find in u["a"].lower())]
            rows = sorted(rows, key=lambda r: -r["ts_utc"])[:limit]
        out = []
        for d in rows:
            k = mkey(d["author"])
            m, own = self.index.get(k), self.owner(k)
            d["who"] = m["name"] if m else short(d["author"])
            d["cls"] = (m or {}).get("cls", "")
            d["main"] = self.name(own) if (m and own != k) else ""
            d["channel"] = STREAMS.get(d["stream"], d["stream"])
            out.append(d)
        return out

    def chat_streams(self) -> list[str]:
        return [r[0] for r in self.db.a("SELECT DISTINCT stream FROM chat WHERE guild=? ORDER BY stream", (self.key,))]

    def freshness(self) -> dict[str, Any]:
        def newest(sql):
            r = self.db.a1(sql, (self.key,))
            return r[0] if r else None
        return {
            "chat": newest("SELECT MAX(ts_utc) FROM chat WHERE guild=?"),
            "roster": newest("SELECT MAX(last_seen) FROM members WHERE guild=?"),
            "points": newest("SELECT MAX(seen_at) FROM standings WHERE guild=?"),
            "bank": newest("SELECT MAX(read_at) FROM bank_tabs WHERE guild=?"),
            "sign-ups": newest("SELECT MAX(at) FROM raid_signups WHERE guild=?"),
            "raid plan": newest("SELECT MAX(at) FROM raid_plans WHERE guild=?"),
            "professions": newest("SELECT MAX(seen_at) FROM hub_profs WHERE guild=?"),
            "collectors": [dict(r) for r in self.db.a("SELECT name, created_at, first_upload_at FROM collectors ORDER BY name")],
        }

    def beacons(self, days: int = 14) -> list[dict]:
        return [dict(r) for r in self.db.a(
            "SELECT sig, feature, version, COUNT(*) n, COUNT(DISTINCT sender) who, MAX(ts_utc) last FROM beacons"
            " WHERE guild=? AND ts_utc>=? GROUP BY sig, feature, version ORDER BY last DESC LIMIT 50",
            (self.key, int(time.time()) - days * 86400))]

    def pending_claims(self) -> list[dict]:
        return [dict(r) for r in self.db.a("SELECT id, user_id, name, class, created_at FROM claim_pending WHERE status='open'"
                                           " ORDER BY created_at")]

    def unlinked(self) -> list[dict]:
        linked = set(self.uid_by_member)
        return [m for m in self.members if m["member"] not in linked and self.owner(m["member"]) not in linked]
