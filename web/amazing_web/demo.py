"""A synthetic guild for tests, screenshots and trying the site without the real archive (rule 8: no real data).

`build(archive_path, db)` makes an archive with the bot's own table definitions and fills it with invented
characters, raids, loot and sign-ups; it also puts a few website things into `web.db`.
Run: `python -m amazing_web demo <folder>`.
"""

from __future__ import annotations

import json
import random
import sqlite3
import time
from pathlib import Path

from . import catalog, planner, seed
from .config import Config
from .db import DB
from .raidweek import WEEK, WEEK_ORIGIN, week_of

GUILD = "Amazing-Forever"
REALM = "Forever"
# the test sign-ins of /auth/demo/<who>: Discord ids that exist nowhere
USERS = {"admin": (900000000000000001, "Maupa (demo)"), "officer": (900000000000000002, "Veyra (demo)"),
         "lead": (900000000000000003, "Tolkar (demo)"), "member": (900000000000000004, "Mirel (demo)"),
         "unlinked": (900000000000000005, "Newcomer (demo)"), "guest": (900000000000000006, "Guest (demo)"),
         "stranger": (900000000000000007, "Stranger (demo)"),            # signed in with Discord, not on our server
         "arrived": (900000000000000008, "Just arrived (demo)")}         # on our server, no character named yet
NAMES = """Aldren Brisa Corvan Dalia Edrik Fenna Garrow Halia Ivor Jessa Kelden Lyra Morvan Nessa Orin Petra Quill Rhea Soren
Tamsin Ulric Vanya Wendel Xara Yorick Zelda Arlen Bryn Cael Dessa Emrys Faye Gideon Hesper Idris Juna Kasimir Lenore Maddox
Nyra Osric Perrin Quenby Rowan Sable Thorne Una Varric Willa Xavian Ysolde Zarek Ansel Bellamy Cyra Dorian Elowen Fintan
Greer Hollis Isolde Jorah""".split()
CLASSES = ["Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Mage", "Warlock", "Druid"]
# Forever's characters carry a surname: some of the made-up ones do too, as in the real roster
SURNAMES = {"Aldren": "Moonvale", "Corvan": "Ashgrove", "Fenna": "Brightwater", "Halia": "Stormhollow", "Morvan": "Yarrowmere",
            "Quill": "Underbough", "Tamsin": "Greywether", "Kasimir": "Thistledown", "Elowen": "Marrowind"}
PROF_IDS = {"Blacksmithing": 164, "Leatherworking": 165, "Alchemy": 171, "Herbalism": 182, "Mining": 186, "Tailoring": 197,
            "Engineering": 202, "Enchanting": 333, "Skinning": 393, "Cooking": 185, "First Aid": 129, "Fishing": 356}
ROLES = {"Warrior": ["TD", "DT", "D"], "Paladin": ["HT", "H", "TH", "DH"], "Hunter": ["D"], "Rogue": ["D"],
         "Priest": ["H", "HD", "DH"], "Mage": ["D"], "Warlock": ["D"], "Druid": ["HT", "TD", "DH", "H"]}
RANKS = ["Guild Master", "Council", "Officer", "Class Lead", "Raider", "Member", "Initiate"]
RAIDS = [(249, "Onyxia's Lair", 40, 4), (409, "Molten Core", 40, 2), (309, "Zul'Gurub", 20, 3), (509, "Ruins of Ahn'Qiraj", 20, 5)]
CHAT = ["Anyone for a dungeon run tonight?", "Thanks for the enchant!", "Raid invites go out at a quarter to eight.",
        "Bank has plenty of potions again.", "Grats on the new staff!", "Looking for a tank, two spots left.",
        "Can someone craft a bag for my alt?", "Good run everybody, see you on Sunday.", "Is the sign-up for next week open?",
        "World buff in ten minutes."]


def _checkout_paths() -> None:
    """In a checkout the bot lies beside `web/`: the demo borrows its table definitions."""
    import sys
    folder = Path(__file__).resolve().parents[2] / "bot"
    if folder.is_dir() and str(folder) not in sys.path:
        sys.path.insert(0, str(folder))


def _archive(path: str) -> sqlite3.Connection:
    _checkout_paths()
    from guildledger_bot.archive import beacons, hubdata
    from guildledger_bot.archive import loot as cloot
    from guildledger_bot.archive import store as cstore
    from guildledger_bot.collection import collectors, sources
    from guildledger_bot.community import link as blink
    from guildledger_bot.community import signup as bsignup
    Path(path).unlink(missing_ok=True)
    con = sqlite3.connect(path)
    for ddl in (cstore._DDL, cloot.DDL, hubdata.DDL, beacons.DDL, blink._DDL, bsignup._DDL, sources.DDL, collectors._DDL):
        con.executescript(ddl)
    return con


def build(archive_path: str, db: DB, cfg: Config, seed_no: int = 7, now: int | None = None) -> None:
    rng = random.Random(seed_no)
    now = int(now or time.time())
    con = _archive(archive_path)
    ex = con.execute
    ex("INSERT INTO guilds VALUES(?,?)", (GUILD, "Amazing"))
    def usable(it):
        name = (it.get("name") or "").lower()
        return bool(name) and name[0].isalpha() and not any(w in name for w in ("test", "deprecated", "unused", "monster", "(old)"))

    real = {i: it for i, it in catalog.items().items() if it.get("slot") and usable(it)}
    epics = sorted(i for i, it in real.items() if it.get("quality") == 4)
    rares = sorted(i for i, it in real.items() if it.get("quality") == 3)
    mats = sorted({m[0] for r in catalog.recipes().values() for m in (r.get("materials") or [])})
    by_prof: dict[str, list[int]] = {}
    for spell, r in catalog.recipes().items():
        by_prof.setdefault(str(r.get("profession")), []).append(spell)

    # ---- characters: 58 in the guild, 4 who left
    people = []
    for i, first in enumerate(NAMES):
        name = f"{first} {SURNAMES[first]}" if first in SURNAMES else first
        cls = CLASSES[i % len(CLASSES)] if i > 7 else CLASSES[i]
        rank = 0 if i == 0 else 1 if i < 3 else 2 if i < 6 else 3 if i < 9 else 4 if i < 36 else 5 if i < 52 else 6
        level = 60 if i < 46 else rng.randint(24, 59)
        joined = now - rng.randint(20, 420) * 86400
        inside = 0 if i >= 58 else 1
        p = {"i": i, "name": name, "member": name.lower(), "guid": f"Player-1-{i:08X}", "cls": cls, "rank": rank,
             "level": level, "in": inside, "joined": joined}
        people.append(p)
        ex("INSERT INTO members VALUES(?,?,?,?,?,?,?,?,?,?)",
           (GUILD, p["guid"], name, joined, now - rng.randint(0, 5) * 86400 if inside else now - 30 * 86400, inside,
            RANKS[rank], rank, level, cls.upper()))      # the game's roster gives the class as "HUNTER"
        ex("INSERT INTO events(guild,id,ts_utc,precise,kind,name,guid,actor,detail,src) VALUES(?,?,?,?,?,?,?,?,?,?)",
           (GUILD, f"join|{name}", joined, 1, "join", name, p["guid"], None, None, "sys"))
    for p in people[58:]:
        ex("INSERT INTO events(guild,id,ts_utc,precise,kind,name,guid,actor,detail,src) VALUES(?,?,?,?,?,?,?,?,?,?)",
           (GUILD, f"leave|{p['name']}", now - rng.randint(31, 60) * 86400, 1, "leave", p["name"], p["guid"], None, None, "sys"))
    for p in rng.sample(people[9:36], 6):
        ex("INSERT INTO events(guild,id,ts_utc,precise,kind,name,guid,actor,detail,src) VALUES(?,?,?,?,?,?,?,?,?,?)",
           (GUILD, f"promote|{p['name']}", now - rng.randint(1, 40) * 86400, 1, "promote", p["name"], p["guid"],
            people[rng.randint(0, 2)]["name"], "Raider", "sys"))
    raiders = [p for p in people if p["in"] and p["level"] == 60]

    # ---- Discord links: the test sign-ins first, then most raiders
    def link(p, uid):
        ex("INSERT INTO links VALUES(?,?,?,?,?,?,?)", (GUILD, p["guid"], p["name"], uid, "demo", p["joined"] + 3600, "demo"))
    link(people[0], USERS["admin"][0])
    link(people[3], USERS["officer"][0])
    link(people[47], USERS["officer"][0])          # an alt of the officer
    ex("INSERT INTO link_mains VALUES(?,?,?)", (USERS["officer"][0], GUILD, people[3]["guid"]))
    link(people[12], USERS["lead"][0])
    link(people[20], USERS["member"][0])
    ex("INSERT INTO claims VALUES(?,?,?,?,?)", (GUILD, people[55]["guid"], people[55]["name"], USERS["unlinked"][0], now - 86400))
    ex("INSERT INTO guests VALUES(?,?)", (USERS["guest"][0], now - 5 * 86400))
    for p in people:
        if p["i"] not in (0, 3, 47, 12, 20, 55) and p["in"] and rng.random() < 0.7:
            link(p, 800000000000000000 + p["i"])
    # who is on the Discord server, as the bot keeps it (shared/schema.md 6c): everybody but the stranger
    ex("CREATE TABLE IF NOT EXISTS server_members(user_id INTEGER PRIMARY KEY, since INTEGER NOT NULL)")
    for who, (uid, _) in USERS.items():
        if who != "stranger":
            ex("INSERT OR REPLACE INTO server_members VALUES(?,?)", (uid, now - 30 * 86400))
    for p in people:
        ex("INSERT OR REPLACE INTO server_members VALUES(?,?)", (800000000000000000 + p["i"], p["joined"]))
    ex("INSERT INTO alt_links(guild,alt,main,author,ts) VALUES(?,?,?,?,?)", (GUILD, f"{people[50]['name']}-{REALM}", f"{people[14]['name']}-{REALM}", people[1]["name"], now - 9 * 86400))
    ex("INSERT INTO claim_pending(user_id,name,class,created_at,status) VALUES(?,?,?,?,?)", (700000000000000001, "Brandel", "Hunter", now - 7200, "open"))
    ex("INSERT INTO collectors VALUES(?,?,?,?,?,?)", (1, 800000000000000001, people[1]["name"], now - 60 * 86400, 1, now - 59 * 86400))
    ex("INSERT INTO collectors VALUES(?,?,?,?,?,?)", (2, 800000000000000004, people[4]["name"], now - 40 * 86400, 2, now - 39 * 86400))

    # ---- raids of the last ten weeks, with loot and points
    week = week_of(now)
    points: dict[str, dict] = {p["member"]: {"cur": 30, "earned": 30, "spent": 0} for p in raiders}
    n_points = 0

    def give(p, delta, kind, reason, t):
        nonlocal n_points
        s = points[p["member"]]
        s["cur"] = min(90, s["cur"] + delta) if delta > 0 else s["cur"] + delta
        s["earned" if delta > 0 else "spent"] += abs(delta)
        n_points += 1
        ex("INSERT INTO points(guild,id,ts_utc,pool,member,name,delta,kind,reason,author) VALUES(?,?,?,?,?,?,?,?,?,?)",
           (GUILD, f"p{n_points}", t, "", p["member"], p["name"], delta, kind, reason, people[1]["name"]))

    sources_seen: dict[tuple, list] = {}
    for back in range(10, 0, -1):
        for inst, rname, size, night in RAIDS:
            if rng.random() < (0.25 if back > 3 else 0.1):
                continue
            start = WEEK_ORIGIN + (week - back) * WEEK + (night - 1) * 86400 + 16 * 3600
            if start > now:
                continue
            here = rng.sample(raiders, min(len(raiders), size if size < 40 else 38))
            bosses = (catalog.instances().get(inst) or {}).get("bosses") or [{"id": 1, "name": rname}]
            reach = len(bosses) if back < 4 else max(1, min(len(bosses), int(len(bosses) * (1.1 - back * 0.08))))
            done = []
            for bi, b in enumerate(bosses[:reach + 1]):
                ok = bi < reach
                t = start + 1200 + bi * 1500
                done.append({"id": b.get("id"), "name": b["name"], "ok": ok, "t": t})
                if not ok:
                    continue
                for p in here:
                    give(p, 10, "boss", b["name"], t)
                for _ in range(4 if size == 40 else 2):
                    item = rng.choice(epics if rng.random() < 0.8 or not rares else rares)
                    winner = rng.choice(here)
                    q = catalog.quality_of(item)
                    ex("INSERT INTO loot(guild,id,ts_utc,member,name,item_id,item_name,quality,raid) VALUES(?,?,?,?,?,?,?,?,?)",
                       (GUILD, f"l{t}{item}{winner['i']}", t + 60, winner["member"], winner["name"], item, catalog.name_of(item), q, rname))
                    give(winner, -30 if rng.random() < 0.7 else -20, "loot", catalog.name_of(item), t + 60)
                    sources_seen.setdefault((item, inst, rname, b.get("id"), b["name"]), []).append(t)
            for p in here:
                give(p, 20, "night", rname, start + 3 * 3600)
            ex("INSERT INTO raids(guild,id,instance_id,name,start_ts,end_ts,size,guild_raid,bosses,players) VALUES(?,?,?,?,?,?,?,?,?,?)",
               (GUILD, f"{inst}|{start}", inst, rname, start, start + 3 * 3600, size, 1, json.dumps(done),
                json.dumps([f"{p['name']}-{REALM}" for p in here])))
    # the cap levels everybody out, so the standings would be one flat line: a last round of wins spreads them
    for p in rng.sample(raiders, len(raiders) * 3 // 4):
        for n in range(rng.randint(1, 3)):
            item = rng.choice(epics)
            t = now - rng.randint(2, 6) * 86400 + n
            ex("INSERT INTO loot(guild,id,ts_utc,member,name,item_id,item_name,quality,raid) VALUES(?,?,?,?,?,?,?,?,?)",
               (GUILD, f"l{t}{item}{p['i']}", t, p["member"], p["name"], item, catalog.name_of(item), catalog.quality_of(item), RAIDS[0][1]))
            give(p, -30 if rng.random() < 0.6 else -20, "loot", catalog.name_of(item), t)
    for (item, inst, rname, enc, ename), ts in sources_seen.items():
        ex("INSERT OR REPLACE INTO item_sources VALUES(?,?,?,?,?,?,?,?,?,?,?)",
           (GUILD, item, inst, rname, "raid", enc, ename, 1, len(ts), min(ts), max(ts)))
    for p in raiders:
        s = points[p["member"]]
        ex("INSERT INTO standings(guild,pool,member,name,class,current,earned,spent,mode,seen_at,alts) VALUES(?,?,?,?,?,?,?,?,?,?,?)",
           (GUILD, "", p["member"], p["name"], p["cls"], max(-30, s["cur"]), s["earned"], s["spent"], "dkp", now - 3600,
            json.dumps([people[50]["name"]] if p["i"] == 14 else [])))
    drops = sorted({r["item"] for r in catalog.listed()}) or epics
    for p in rng.sample(raiders, 24):
        wish = rng.sample(drops, 3)
        rng.random(), rng.random(), rng.random()      # keeps the made-up guild after this line as it was
        ex("INSERT INTO hub_docs(guild,kind,id,at,rec) VALUES(?,?,?,?,?)",
           (GUILD, "wish", p["member"], now - rng.randint(1, 20) * 86400, json.dumps({"w": wish, "r": [wish[0], now - 86400]})))

    # ---- sign-ups, and published plans for this week and the next
    hrng = random.Random(5)
    for p in raiders:
        if rng.random() < 0.12:
            continue
        roles = rng.choice(ROLES[p["cls"]])
        w = "".join(rng.choices("WCBN", weights=(3, 3, 1, 3))[0] for _ in range(7))
        w = w[:2] + rng.choice("WWC") + rng.choice("WC") + rng.choice("WCC") + w[5:]      # most can on the raid nights
        at = now - rng.randint(1, 12) * 86400
        rec = {"v": 1, "at": at, "ok": at, "f": at - 20 * 86400, "r": roles, "s": rng.choice([7, 7, 6, 3, 5]),
               "n": rng.choice([1, 2, 2, 3]), "w": w, "d": {}}
        if p["rank"] <= 3 or rng.random() < 0.12:
            rec["l"] = True
        if rng.random() < 0.25:
            rec["b"] = rng.choice(raiders)["name"]
        if rng.random() < 0.4:
            rec["m"] = rng.choice(["C", "R", "CR"])
        if hrng.random() < 0.5:
            rec["h"] = hrng.choice(["1923", "1822", "1800", "2002", "1921"])
        ex("INSERT INTO raid_signups(guild,member,name,at,off,rec) VALUES(?,?,?,?,?,?)", (GUILD, p["member"], p["name"], at, 0, json.dumps(rec)))
    con.commit()

    from .archive import Guild
    guild = Guild(db, cfg)
    for wk in (week, week + 1):
        plan = planner.propose(guild, wk, cfg.tz, now, tries=4)
        for r in plan["raids"]:
            for s in r["seats"]:
                s["k"] = f"{s['k'].split('-')[0]}-{REALM}"
            r["lead"] = r["lead"] and f"{r['lead'].split('-')[0]}-{REALM}"
        answers = {r["id"]: {s["k"]: {"a": "yes", "t": now - 3600} for s in rng.sample(r["seats"], len(r["seats"]) // 2)}
                   for r in plan["raids"]} if wk == week else {}
        plan.pop("by", None)
        ex("INSERT INTO raid_plans(guild,week,rev,at,by,plan,answers) VALUES(?,?,?,?,?,?,?)",
           (GUILD, wk, 2, now - 2 * 86400, f"{people[1]['name']}-{REALM}", json.dumps(plan), json.dumps(answers)))

    # ---- professions, bank, chat, addon errors
    # the archive's `name` is the character's name and `prof` the game's skill-line id; a "native" row is a
    # profession the game's roster told of, without numbers or recipes
    for n, p in enumerate(rng.sample([q for q in people if q["in"]], 38)):
        for prof in rng.sample(sorted(PROF_IDS), 2):
            spells = sorted(by_prof.get(prof, []))
            native = n % 6 == 5 or not spells
            known = [] if native else rng.sample(spells, min(len(spells), rng.randint(8, 60)))
            ex("INSERT OR IGNORE INTO hub_profs(guild,member,prof,name,skill,max,spec,recipes,extra,src,seen_at) VALUES(?,?,?,?,?,?,?,?,?,?,?)",
               (GUILD, p["member"], PROF_IDS[prof], p["name"], None if native else rng.randint(150, 300), None if native else 300, None,
                json.dumps(known), "[]", "native" if native else "addon", now - 86400))
    for tab, tname in enumerate(["Consumables", "Materials", "Raid gear", "Recipes"], 1):
        pool = mats if tab < 3 else (rares or epics)
        slots = [[s, rng.choice(pool), rng.choice([1, 5, 10, 20]) if tab < 3 else 1] for s in rng.sample(range(1, 99), 30)] if pool else []
        ex("INSERT INTO bank_tabs(guild,tab,name,read_at,read_by,slots) VALUES(?,?,?,?,?,?)",
           (GUILD, tab, tname, now - 5 * 3600, f"{people[2]['name']}-{REALM}", json.dumps(slots)))
    ex("INSERT INTO bank_money(guild,read_at,copper,read_by) VALUES(?,?,?,?)", (GUILD, now - 5 * 3600, 48_735_612, people[2]["name"]))
    for i in range(40):
        who = rng.choice(raiders)
        money = rng.random() < 0.3
        ex("INSERT INTO bank_log(guild,id,ts_utc,stream,kind,who,item_id,count,copper,tab2) VALUES(?,?,?,?,?,?,?,?,?,?)",
           (GUILD, f"b{i}", now - i * 7000, "money" if money else "item", rng.choice(["deposit", "withdraw"]), who["name"],
            None if money or not mats else rng.choice(mats), None if money else rng.choice([1, 5, 20]),
            rng.randint(5, 200) * 10000 if money else None, None))
    for i in range(160):
        who = rng.choice([p for p in people if p["in"]])
        ex("INSERT INTO chat(guild,id,stream,ts_utc,author,guid,text,src) VALUES(?,?,?,?,?,?,?,?)",
           (GUILD, f"c{i}", "o" if i % 9 == 0 else "g", now - i * 1700, who["name"], who["guid"], rng.choice(CHAT), "demo"))
    for i in range(6):
        ex("INSERT INTO beacons(guild,id,ts_utc,sig,feature,version,addon_set,others,sender) VALUES(?,?,?,?,?,?,?,?,?)",
           (GUILD, f"e{i}", now - i * 30000, f"{rng.randrange(16 ** 8):08x}", rng.choice(["Raids", "Loot", "Roster"]), "0.13.0", "", "", rng.choice(raiders)["name"]))
    con.commit()
    _game_lists(con, people, now)
    _raid_nights(con, raiders, now)
    con.close()

    # ---- the website's own things
    seed.guides(db)
    for who, (uid, name) in USERS.items():
        db.x("INSERT OR IGNORE INTO users(id, name, created, seen, cal_key) VALUES(?,?,?,?,?)", (uid, name, now, now, f"demo-{who}"))
    db.x("INSERT OR IGNORE INTO roles(user_id, role, at) VALUES(?, 'lead', ?)", (USERS["lead"][0], now))
    db.x("INSERT OR IGNORE INTO roles(user_id, role, at, note) VALUES(?, 'guest', ?, 'Harrow')", (USERS["guest"][0], now))
    if not db.w1("SELECT 1 FROM notices"):
        db.x("INSERT INTO notices(title, text, name, created, pinned) VALUES(?,?,?,?,1)",
             ("Welcome to the new guild website", "Sign up for raids, look up crafters and read the guides. Tell an officer what is missing.", people[0]["name"], now - 86400))
        db.x("INSERT INTO polls(title, text, options, closes, name, created) VALUES(?,?,?,?,?,?)",
             ("Which night for the second twenty?", "We have enough sign-ups for a second group.", json.dumps(["Thursday", "Sunday", "Monday"]), now + 5 * 86400, people[1]["name"], now - 3600))
        for i, uid in enumerate([800000000000000010, 800000000000000011, 800000000000000013, USERS["officer"][0]]):
            db.x("INSERT OR IGNORE INTO poll_votes VALUES(1, ?, ?, ?)", (uid, i % 2, now))
        db.x("INSERT INTO events(title, kind, start, end, text, name, created, min_level) VALUES(?,?,?,?,?,?,?,1)",
             ("Guild meeting", "meeting", now + 3 * 86400, now + 3 * 86400 + 3600, "Voice channel, everybody welcome.", people[0]["name"], now))
        db.x("INSERT INTO events(title, kind, start, end, text, name, created, min_level) VALUES(?,?,?,?,?,?,?,3)",
             ("Dungeon evening for alts", "social", now + 6 * 86400, None, "Bring an alt below 60.", people[4]["name"], now))
        db.x("INSERT INTO orders(user_id, name, what, qty, note, state, created, updated) VALUES(?,?,?,?,?,?,?,?)",
             (USERS["member"][0], people[20]["name"], "Runecloth Bag", 2, "I have the cloth.", "open", now - 7200, now - 7200))
        db.x("INSERT INTO applications(created, name, cls, role, about, discord, exp) VALUES(?,?,?,?,?,?,?)",
             (now - 9000, "Harrow", "Priest", "Healer", "Looking for a relaxed raid guild, two nights a week.", "harrow#0", "Raided the forty before."))
        db.notify(USERS["member"][0], "roster", "The raid week is published", "You have a seat. Tell us if you can come.", "/raids")
        _pictures(db, cfg, people, now)


def _raid_nights(con, raiders, now) -> None:
    """Six weeks of recorded raids: most came, somebody always declines at once, somebody does not show up."""
    rng = random.Random(9)
    for ago in range(1, 7):
        for size, back in ((20, 2), (10, 3)):
            st = now - ago * WEEK + back * 86400
            wk, pub = week_of(st), st - 4 * 86400
            rows = {}
            for i, p in enumerate(raiders[:size]):
                row = {"p": pub, "q": pub, "h": {str(pub + 3600): "y"}, "c": True, "f": st, "l": st + 3 * 3600}
                if i == 3:
                    row = {"p": pub, "o": pub + 7200, "h": {str(pub + 1800): "n"}, "y": {"s": "s", "at": pub + 1800}}
                elif rng.random() < 0.08:
                    row = {"p": pub, "q": pub, "on": True}
                elif rng.random() < 0.08:
                    row = {"p": pub, "q": pub, "h": {str(st - 7200): "n"}}
                rows[f"{p['name']}-{REALM}"] = row
            rec = {"id": f"{wk}-{size}-0", "w": wk, "size": size, "st": st, "en": st + 3 * 3600, "at": pub,
                   "b": st, "e": st + 3 * 3600, "r": rows}
            con.execute("INSERT OR REPLACE INTO raid_nights(guild,id,week,start,rec) VALUES(?,?,?,?,?)",
                        (GUILD, rec["id"], wk, st, json.dumps(rec)))
    con.commit()


def _game_lists(con, people: list[dict], now: int) -> None:
    """The hub's calendar, orders, bank requests and needs, polls and bulletin, in the rows a companion uploads."""
    from guildledger_bot.archive import hubdata
    con.row_factory = sqlite3.Row
    key = lambda p: f"{p['name']}-{REALM}"  # noqa: E731
    boss, officer, asker, other = people[0], people[1], people[20], people[21]
    makes = {r["item"]: s for s, r in catalog.recipes().items() if r.get("item")}
    crafted = next((r["prof"], json.loads(r["recipes"])) for r in con.execute("SELECT prof, recipes FROM hub_profs WHERE recipes!='[]'"))[1]
    item = next((i for i, s in makes.items() if s in crafted and i in catalog.items()), next(iter(makes), 2589))
    rows = {
        "calevent": [{"id": "DEMO1", "rev": 2, "at": now, "rec": {
            "title": "World boss watch", "when": now + 2 * 86400, "size": 40, "note": "Meet at the harbour.", "kind": "PVP",
            "author": officer["name"], "createdAt": now, "canceled": False,
            "rsvps": {key(asker): {"name": asker["name"], "status": "yes", "ts": now}, key(other): {"name": other["name"], "status": "tentative", "ts": now}}}}],
        "craftorder": [{"id": "DEMO2", "at": now - 3600, "rec": {"who": key(asker), "item": item, "n": 2, "mode": "mats", "tip": 50000,
                        "note": "No hurry.", "st": "open", "ts": now - 3600, "at": now - 3600}}],
        "bankreq": [{"id": "DEMO3", "at": now - 7200, "rec": {"who": key(other), "item": item, "n": 5, "note": "for the raid", "st": "open",
                     "ts": now - 7200, "at": now - 7200}}],
        "bankneeds": [{"id": "needs", "rev": 1, "rec": {"needs": {str(item): {"n": 40, "note": "for the raid nights", "by": officer["name"]}}}}],
        "poll": [{"id": "DEMO4", "rev": 1, "at": now - 86400, "rec": {"question": "Start half an hour earlier?", "options": ["Yes", "No"],
                  "author": officer["name"], "ts": now - 86400, "closed": False,
                  "votes": {key(p): 1 + n % 3 // 2 for n, p in enumerate(people[20:29])}}}],
        "bulletin": [{"id": "board", "rev": 1, "rec": {"messages": [{"id": "D5", "text": "Bring fire resistance on Wednesday.",
                      "author": boss["name"], "ts": now - 5000}]}}],
    }
    for kind, r in rows.items():
        hubdata.merge(con, GUILD, kind, r, "demo")


def _pictures(db: DB, cfg: Config, people: list[dict], now: int) -> None:
    """Six drawn pictures for the gallery (gradients, no real screenshots)."""
    try:
        from PIL import Image, ImageDraw
    except ImportError:
        return
    rng = random.Random(3)
    for i, title in enumerate(["First kill", "The forty at the gates", "Sunset over the lake", "Guild meeting", "Snow day", "After the wipe"]):
        w, h = rng.choice([(1280, 720), (1280, 800), (900, 1100)])
        a, b = [tuple(rng.randint(20, 160) for _ in range(3)) for _ in range(2)]
        img = Image.new("RGB", (w, h))
        d = ImageDraw.Draw(img)
        for y in range(h):
            t = y / h
            d.line([(0, y), (w, y)], fill=tuple(int(a[k] + (b[k] - a[k]) * t) for k in range(3)))
        for _ in range(40):
            x, y, r = rng.randint(0, w), rng.randint(h // 2, h), rng.randint(8, 60)
            d.ellipse([x - r, y - r, x + r, y + r], fill=tuple(min(255, c + 30) for c in b))
        name = f"demo-{i}.jpg"
        img.save(Path(cfg.files_dir, "gallery", name), quality=80)
        img.thumbnail((480, 480))
        img.save(Path(cfg.files_dir, "thumb", name), quality=78)
        db.x("INSERT INTO media(user_id, name, kind, file, thumb, title, w, h, size, created) VALUES(?,?,?,?,?,?,?,?,?,?)",
             (USERS["member"][0], people[20 + i]["name"], "image", name, name, title, w, h, 100_000, now - i * 86400 * 3))
