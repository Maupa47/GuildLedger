"""Made-up guilds for the roster solver, and the experiments."""
import copy, random, statistics, collections, json, sys
from solver import *

CLASSES = {  # share of the guild, and how its players split over first roles
    "Warrior": 14, "Mage": 13, "Hunter": 12, "Priest": 11, "Paladin": 10,
    "Rogue": 10, "Shaman": 10, "Warlock": 10, "Druid": 10,
}
P_AVAIL = [0.55, 0.60, 0.30, 0.30, 0.60, 0.50, 0.45]   # Wed .. Tue: chance a night is want or can


def roles_for(cls, rng):
    x = rng.random()
    if cls == "Warrior":
        return ["T", "D"] if x < 0.35 else (["D", "T"] if x < 0.50 else ["D"])
    if cls == "Paladin":
        if x < 0.40: return ["H", "D"]
        if x < 0.65: return rng.choice([["T", "D"], ["T", "H", "D"]])
        return ["D", "H"] if x < 0.80 else ["D"]
    if cls == "Druid":
        if x < 0.35: return ["H", "D"]
        if x < 0.60: return rng.choice([["T", "D"], ["T", "H", "D"]])
        return rng.choice([["D", "H"], ["D", "T"], ["D"]])
    if cls == "Priest":
        return ["H", "D"] if x < 0.55 else (["D", "H"] if x < 0.80 else ["D"])
    if cls == "Shaman":
        return ["H", "D"] if x < 0.45 else (["D", "H"] if x < 0.70 else ["D"])
    return ["D"]


def make_guild(n, rng, holiday=False):
    names = list(CLASSES)
    weights = [CLASSES[c] for c in names]
    players = []
    for i in range(n):
        cls = rng.choices(names, weights)[0]
        keen = rng.uniform(0.6, 1.4)
        avail = []
        for d in range(7):
            p = min(0.95, P_AVAIL[d] * keen)
            if holiday:
                p *= 0.6
            if rng.random() < p:
                avail.append("W" if rng.random() < 0.5 else "C")
            else:
                avail.append("B" if rng.random() < 0.12 else "N")
        x = rng.random()
        sizes = {10, 20, 40} if x < 0.70 else ({10, 20} if x < 0.85 else ({10} if x < 0.95 else {40}))
        x = rng.random()
        max_nights = 2 if x < 0.30 else (3 if x < 0.80 else 4)
        players.append(Player(i, "P%02d" % (i + 1), cls, roles_for(cls, rng), rng.random() < 0.12, sizes,
                              max_nights, avail, rng.gauss(60, 5), satout=rng.random() < 0.2))
    free = [p for p in players]
    rng.shuffle(free)
    for k in range(0, min(12, len(free) - 1), 2):      # six pairs of friends
        free[k].buddies, free[k + 1].buddies = [free[k + 1].id], [free[k].id]
    return players


def measure(players, plan):
    m = {}
    m["tank_first"] = sum(p.roles[0] == "T" for p in players)
    m["tank_able"] = sum("T" in p.roles for p in players)
    m["heal_first"] = sum(p.roles[0] == "H" for p in players)
    m["heal_able"] = sum("H" in p.roles for p in players)
    m["leads"] = sum(p.lead for p in players)
    seats = want = first = 0
    for size, rosters in plan.items():
        m["groups_%d" % size] = len(rosters)
        m["full_%d" % size] = sum(r.complete() for r in rosters)
        m["guild_seats_%d" % size] = sum(len(r.members) for r in rosters)
        m["open_T_%d" % size] = sum(r.open_seats()["T"] for r in rosters)
        m["open_H_%d" % size] = sum(r.open_seats()["H"] for r in rosters)
        m["open_D_%d" % size] = sum(r.open_seats()["D"] for r in rosters)
        for r in rosters:
            for p, role in r.members:
                seats += 1
                want += p.avail[r.night] == "W"
                first += p.roles[0] == role
    m["classes_10"] = statistics.mean(len(r.classes) for r in plan[10]) if plan[10] else 0
    m["few_classes_10"] = sum(len(r.classes) < CLASS_CUT for r in plan[10])
    m["want_share"] = want / seats if seats else 0
    m["first_role_share"] = first / seats if seats else 0
    raids = collections.Counter(len(p.placed) for p in players)
    for k in range(4):
        m["players_%d_raids" % k] = raids.get(k, 0)
    reasons = collections.Counter()
    flat = [r for rs in plan.values() for r in rs]
    for p in players:
        for size in p.sizes:
            if size not in p.placed:
                reasons[why_not(p, size, flat)] += 1
    m["reasons"] = dict(reasons)
    if len(plan[10]) > 1:
        v = [mean_ilvl(r) for r in plan[10]]
        m["gear_gap_10"] = max(v) - min(v)
    return m


def average(ms):
    out = {}
    keys = set().union(*[m.keys() for m in ms]) - {"reasons"}
    for k in keys:
        vals = [m[k] for m in ms if k in m]
        out[k] = sum(vals) / len(ms) if k != "gear_gap_10" else sum(vals) / max(1, len(vals))
    rs = collections.Counter()
    for m in ms:
        rs.update(m["reasons"])
    out["reasons"] = {k: v / len(ms) for k, v in rs.items()}
    return out


def run(n, runs, holiday=False, W=WEIGHTS, order=(40, 20, 10), do_balance=True, seed=1000):
    ms = []
    for i in range(runs):
        rng = random.Random(seed + i)
        players = make_guild(n, rng, holiday)
        ms.append(measure(players, solve(players, W, order, do_balance)))
    return average(ms)


def two_weeks(n, runs, stay, seed=5000):
    """Week 1 with stay 0, then week 2 with a fifth of the nights changed: how many of each 10 stay together."""
    keep, want = [], []
    for i in range(runs):
        rng = random.Random(seed + i)
        players = make_guild(n, rng)
        plan1 = solve(players)
        before = {r.gid: set(r.ids) for r in plan1[10]}
        old = {size: [r.gid for r in rs] for size, rs in plan1.items()}
        for p in players:
            p.last = {size: v[0] for size, v in p.placed.items()}
            p.satout = len(p.placed) == 0
            for d in range(7):
                if rng.random() < 0.20:
                    x = rng.random()
                    p.avail[d] = "W" if x < 0.25 else ("C" if x < 0.5 else "N")
        W = dict(WEIGHTS, stay=stay)
        plan2 = solve(players, W, old=old)
        for r in plan2[10]:
            keep.append(max((len(r.ids & b) for b in before.values()), default=0))
        m = measure(players, plan2)
        want.append(m["want_share"])
    return statistics.mean(keep), statistics.mean(want)


def fixtures(out_dir, count=30, seed=7000):
    """Made-up guilds as JSON for the Lua solver's tests (addon/tests/test_hub_raids.py): the players, and this
    solver's weeks for them: the plain solve and the best of a few tries (plan, value and reasons)."""
    import os
    os.makedirs(out_dir, exist_ok=True)
    sizes = [40, 60, 60, 80, 100, 150]
    for i in range(count):
        rng = random.Random(seed + i)
        n = sizes[i % len(sizes)]
        players = make_guild(n, rng, holiday=(i % 5 == 4))
        for p in players:       # what sign-ups say since: more friends, a style, a reserve lead, the time, the level
            p.id = p.name
            p.buddies = ["P%02d" % (b + 1) for b in p.buddies]
        for p in players:
            if rng.random() < 0.2:
                p.buddies += [q.name for q in rng.sample(players, 2) if q is not p and q.name not in p.buddies][:3 - len(p.buddies)]
            p.style = rng.choice(["C", "R", None])
            p.reserve = not p.lead and rng.random() < 0.1
            p.signed = 1_800_000_000 + rng.randrange(40) * 3600      # some at the same time
            p.level = 60 if rng.random() < 0.95 else 59
            p.strikes = rng.choice([1, 2.5, 4, 13.5]) if i % 2 and rng.random() < 0.2 else 0
        if i % 6 == 5:          # a guild where nobody leads
            for p in players:
                p.lead = p.reserve = False
        data = {"players": [{"id": p.id, "cls": p.cls, "roles": p.roles, "lead": p.lead, "reserve": p.reserve,
                             "sizes": sorted(p.sizes), "max_nights": p.max_nights, "avail": "".join(p.avail),
                             "ilvl": p.ilvl, "satout": p.satout, "strikes": p.strikes, "buddies": p.buddies, "style": p.style,
                             "signed": p.signed, "level": p.level} for p in players], "weeks": []}
        for tries in (0, 3):
            seed_rng(7)
            plan = solve_best_of(players, tries=tries)
            flat = [r for rosters in plan.values() for r in rosters]
            data["weeks"].append({
                "tries": tries, "value": plan_value(plan),
                "plan": [{"size": r.size, "gid": r.gid, "night": r.night + 1,
                          "members": [[p.name, role] for p, role in r.members]} for r in flat],
                "reasons": {p.id: {str(size): why_not(p, size, flat) for size in sorted(p.sizes) if size not in p.placed}
                            for p in players if p.sizes - set(p.placed)}})
        with open(os.path.join(out_dir, "guild-%02d.json" % i), "w") as f:
            json.dump(data, f)
    return count


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what == "fixtures":
        print(fixtures(sys.argv[2] if len(sys.argv) > 2 else "fixtures"), "guilds written")
        sys.exit(0)
    if what in ("all", "scenarios"):
        res = {
            "60 players": run(60, 300),
            "60 players, holiday week": run(60, 300, holiday=True),
            "80 players": run(80, 300),
            "100 players": run(100, 150),
        }
        json.dump(res, open("scenarios.json", "w"), indent=1)
        for name, m in res.items():
            print("==", name)
            for k in sorted(m):
                if k != "reasons":
                    print("  %-20s %6.2f" % (k, m[k]))
            print("  reasons:", {k: round(v, 1) for k, v in sorted(m["reasons"].items(), key=lambda kv: -kv[1])})
    if what in ("all", "dials"):
        print("== order 10,20,40 instead (60 players)")
        m = run(60, 300, order=(10, 20, 40))
        print({k: round(m[k], 2) for k in ("groups_40", "guild_seats_40", "groups_20", "guild_seats_20", "groups_10", "full_10", "guild_seats_10", "want_share", "players_0_raids", "players_3_raids")})
        print("== no gear balancing vs balancing (60 players): gap between 10-man groups")
        print(round(run(60, 300, do_balance=False)["gear_gap_10"], 2), round(run(60, 300)["gear_gap_10"], 2))
        for stay in (0, 6, 12):
            k, w = two_weeks(60, 200, stay)
            print("stay weight %2d: %.1f of 10 stay together, want share %.2f" % (stay, k, w))
