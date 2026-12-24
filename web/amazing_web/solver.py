"""Roster solver prototype (concept test, 2026-12-01).

Pure logic, no game calls. A raid week runs Wednesday to Tuesday. Each player gives, per weekday,
one of four states: W (want), C (can), B (backup only), N (no). The solver fills the 40 first, then
the 20s, then the 10s, as the guild asked. A group that the guild cannot fill keeps open seats.
"""
from dataclasses import dataclass, field
import random

_rng = random.Random(7)

DAYS = ["Wed", "Thu", "Fri", "Sat", "Sun", "Mon", "Tue"]

# Seats per raid size. Tanks are a range; healers are 2 per ten; the rest is damage.
TEMPLATES = {
    40: {"tmin": 4, "tmax": 6, "heal": 8},
    20: {"tmin": 3, "tmax": 4, "heal": 4},
    10: {"tmin": 2, "tmax": 2, "heal": 2},
}

WEIGHTS = {
    "want": 10,          # seated on a day marked "want"
    "can": 3,            # seated on a day marked "can"
    "role": [4, 2, 0],   # first, second, third choice of role
    "satout": 8,         # sat out last week: placed first
    "stay": 0,           # same group as last week (0 in the start phase)
    "buddy": 5,          # "I'd like to raid with ..." is in the group
    "class_missing": 20, # a new class while a 10 has fewer than six
    "class_extra": 3,    # a new class above six
    "scarce": 6,         # a possible tank or healer used up as damage while those are short
    "seat_missing": 15,  # an empty tank or healer seat
}
MIN_FILL = {40: 0.6, 20: 0.9, 10: 0.9}   # a group needs this share of its seats from the guild, a lead, a tank, a healer


@dataclass
class Player:
    id: int
    name: str
    cls: str
    roles: list            # in order of preference, from "T", "H", "D"
    lead: bool
    sizes: set             # which raids they want: 10, 20, 40
    max_nights: int
    avail: list            # seven states, Wednesday first
    ilvl: float
    satout: bool = False
    buddy: int = None
    last: dict = field(default_factory=dict)     # size -> group id of last week
    nights: set = field(default_factory=set)     # solve state
    placed: dict = field(default_factory=dict)   # size -> (group id, night, role)


class Roster:
    def __init__(self, size, night, gid):
        self.size, self.night, self.gid = size, night, gid
        self.members = []          # (player, role)
        self.ids = set()
        self.classes = set()
        self.count = {"T": 0, "H": 0, "D": 0}
        self.has_lead = False
        self.score = 0.0

    def add(self, p, role, s):
        self.members.append((p, role))
        self.ids.add(p.id)
        self.classes.add(p.cls)
        self.count[role] += 1
        self.has_lead = self.has_lead or p.lead
        self.score += s

    def room(self, role):
        t = TEMPLATES[self.size]
        if len(self.members) >= self.size:
            return False
        if role == "T":
            return self.count["T"] < t["tmax"] and self._flex_left() > 0 or self.count["T"] < t["tmin"]
        if role == "H":
            return self.count["H"] < t["heal"]
        return self._flex_left() > 0

    def _flex_left(self):
        # Seats that are neither reserved for the minimum of tanks nor for the healers.
        t = TEMPLATES[self.size]
        extra_tanks = max(0, self.count["T"] - t["tmin"])
        return self.size - t["tmin"] - t["heal"] - self.count["D"] - extra_tanks

    def open_seats(self):
        t = TEMPLATES[self.size]
        mt = max(0, t["tmin"] - self.count["T"])
        mh = max(0, t["heal"] - self.count["H"])
        return {"T": mt, "H": mh, "D": self.size - len(self.members) - mt - mh}

    def viable(self):
        return (self.has_lead and len(self.members) >= MIN_FILL[self.size] * self.size - 1e-9
                and self.count["T"] >= 1 and self.count["H"] >= 1)

    def complete(self):
        return len(self.members) == self.size


def eligible(p, size, night):
    return (size in p.sizes and size not in p.placed and p.avail[night] in "WC"
            and night not in p.nights and len(p.nights) < p.max_nights)


def seat_score(p, role, r, W, scarce):
    s = W["want"] if p.avail[r.night] == "W" else W["can"]
    s += W["role"][p.roles.index(role)]
    if p.satout:
        s += W["satout"]
    if r.gid is not None and p.last.get(r.size) == r.gid:
        s += W["stay"]
    if p.cls not in r.classes:
        if r.size == 10:
            s += W["class_missing"] if len(r.classes) < 6 else W["class_extra"]
        else:
            s += 1
    if p.buddy is not None and p.buddy in r.ids:
        s += W["buddy"]
    if role == "D" and scarce:
        if "T" in p.roles and scarce.get("T"):
            s -= W["scarce"]
        if "H" in p.roles and scarce.get("H"):
            s -= W["scarce"]
    if W.get("jitter"):
        s += _rng.uniform(0, W["jitter"])
    return s


def build_roster(players, size, night, W, gid, scarce, keep=()):
    cands = [p for p in players if eligible(p, size, night)]
    if not cands:
        return None
    t = TEMPLATES[size]
    r = Roster(size, night, gid)
    # repair mode: last week's members keep their seat when they can still come
    for p, role in keep:
        if eligible(p, size, night) and r.room(role):
            r.add(p, role, seat_score(p, role, r, W, scarce))

    def best(roles, pool):
        top, top_s, top_role = None, None, None
        for p in pool:
            if p.id in r.ids:
                continue
            for role in roles:
                if role in p.roles and r.room(role):
                    s = seat_score(p, role, r, W, scarce)
                    if top_s is None or s > top_s:
                        top, top_s, top_role = p, s, role
        return top, top_s, top_role

    # 1. the raid lead, in the role they like best
    if not r.has_lead:
        p, s, role = best(["T", "H", "D"], [c for c in cands if c.lead])
        if p is None:
            return None
        r.add(p, role, s)
    # 2. the scarce seats first: tanks to the minimum, then healers
    while r.count["T"] < t["tmin"]:
        p, s, role = best(["T"], cands)
        if p is None:
            break
        r.add(p, role, s)
    while r.count["H"] < t["heal"]:
        p, s, role = best(["H"], cands)
        if p is None:
            break
        r.add(p, role, s)
    # 3. everybody else: damage, or one more tank up to the maximum for those who tank first
    while len(r.members) < size:
        top, top_s, top_role = None, None, None
        for p in cands:
            if p.id in r.ids:
                continue
            options = []
            if "D" in p.roles and r.room("D"):
                options.append("D")
            if p.roles[0] == "T" and r.count["T"] >= t["tmin"] and r.room("T"):
                options.append("T")
            for role in options:
                s = seat_score(p, role, r, W, scarce)
                if top_s is None or s > top_s:
                    top, top_s, top_role = p, s, role
        if top is None:
            break
        r.add(top, top_role, top_s)
    o = r.open_seats()
    r.score -= W["seat_missing"] * (o["T"] + o["H"])
    return r


def scarcity(players, size):
    pool = [p for p in players if size in p.sizes]
    groups = max(1, round(len(pool) / size))
    if groups <= 1:
        return {}
    t = TEMPLATES[size]
    out = {}
    out["T"] = sum("T" in p.roles for p in pool) < 1.5 * t["tmin"] * groups
    out["H"] = sum("H" in p.roles for p in pool) < 1.5 * t["heal"] * groups
    return out


def commit(r):
    for p, role in r.members:
        p.nights.add(r.night)
        p.placed[r.size] = (r.gid, r.night, role)


def solve_size(players, size, W, old_gids=(), pinned=None, first_gid=None):
    """Builds groups of one size, best first, until no further group is viable."""
    scarce = scarcity(players, size)
    rosters, todo, next_gid = [], list(old_gids), (max(old_gids) + 1 if old_gids else 0)
    if first_gid is not None:
        next_gid = first_gid
    while True:
        best = None
        for gid in todo + [None]:
            nights = [pinned[gid]] if (pinned and gid in pinned) else range(7)
            for night in nights:
                r = build_roster(players, size, night, W, gid, scarce)
                if r and r.viable() and (best is None or r.score > best.score):
                    best = r
        if best is None:
            break
        if best.gid is None:
            best.gid = next_gid
            next_gid += 1
        else:
            todo.remove(best.gid)
        commit(best)
        rosters.append(best)
    return rosters


def mean_ilvl(r):
    return sum(p.ilvl for p, _ in r.members) / len(r.members)


def balance(rosters, max_steps=400):
    """Swaps two players of the same role between two groups when that brings the groups' gear
    closer and costs nothing: both must be free on the other night in the same state or a better one."""
    rank = {"W": 2, "C": 1, "B": 0, "N": 0}
    steps = 0
    improved = True
    while improved and steps < max_steps:
        improved = False
        for a in rosters:
            for b in rosters:
                if a is b or a.size != b.size:
                    continue
                gap = abs(mean_ilvl(a) - mean_ilvl(b))
                for i, (p, rp) in enumerate(a.members):
                    for j, (q, rq) in enumerate(b.members):
                        if rp != rq or p.lead or q.lead or p.buddy in a.ids or q.buddy in b.ids:
                            continue
                        if a.night != b.night:
                            if b.night in p.nights or a.night in q.nights:
                                continue
                            if rank[p.avail[b.night]] < rank[p.avail[a.night]] or rank[p.avail[b.night]] == 0:
                                continue
                            if rank[q.avail[a.night]] < rank[q.avail[b.night]] or rank[q.avail[a.night]] == 0:
                                continue
                        ca = {m.cls for k, (m, _) in enumerate(a.members) if k != i} | {q.cls}
                        cb = {m.cls for k, (m, _) in enumerate(b.members) if k != j} | {p.cls}
                        if len(ca) < min(6, len(a.classes)) or len(cb) < min(6, len(b.classes)):
                            continue
                        na = mean_ilvl(a) + (q.ilvl - p.ilvl) / len(a.members)
                        nb = mean_ilvl(b) + (p.ilvl - q.ilvl) / len(b.members)
                        if abs(na - nb) < gap - 0.05:
                            a.members[i], b.members[j] = (q, rp), (p, rq)
                            a.ids.discard(p.id); a.ids.add(q.id); b.ids.discard(q.id); b.ids.add(p.id)
                            a.classes, b.classes = ca, cb
                            p.nights.discard(a.night); q.nights.discard(b.night)
                            p.nights.add(b.night); q.nights.add(a.night)
                            p.placed[a.size] = (b.gid, b.night, rp)
                            q.placed[a.size] = (a.gid, a.night, rq)
                            gap = abs(na - nb)
                            improved = True
                            steps += 1
                            break
                    else:
                        continue
                    break
    return steps


def why_not(p, size, rosters):
    """One plain reason for a player who wanted a raid of this size and got none."""
    if len(p.nights) >= p.max_nights:
        return "maximum nights reached"
    free = [n for n in range(7) if p.avail[n] in "WC" and n not in p.nights]
    if not free:
        return "no free night left"
    mine = [r for r in rosters if r.size == size and r.night in free]
    if not mine:
        return "no group on your nights"
    if any(r.room(role) for r in mine for role in p.roles):
        return "seat open, not filled"   # should not happen: a solver fault if it does
    return "no seat in your roles"


def solve(players, W=WEIGHTS, order=(40, 20, 10), do_balance=True, old=None, pinned=None):
    for p in players:
        p.nights, p.placed = set(), {}
    out = {}
    for size in order:
        gids = sorted(old.get(size, ())) if old else ()
        rosters = solve_size(players, size, W, gids, (pinned or {}).get(size))
        if do_balance and len(rosters) > 1:
            balance(rosters)
        out[size] = rosters
    return out


def plan_value(plan, W=WEIGHTS):
    """What a whole week is worth, without the jitter: every seat's day and role, less the empty key seats."""
    v = 0
    for rosters in plan.values():
        for r in rosters:
            o = r.open_seats()
            v -= W["seat_missing"] * (o["T"] + o["H"])
            for p, role in r.members:
                v += (W["want"] if p.avail[r.night] == "W" else W["can"]) + W["role"][p.roles.index(role)]
                v += W["satout"] if p.satout else 0
    return v


def snapshot(players, plan):
    return {p.id: (set(p.nights), dict(p.placed)) for p in players}, plan


def restore(players, snap):
    for p in players:
        p.nights, p.placed = set(snap[p.id][0]), dict(snap[p.id][1])


def solve_best_of(players, tries=30, jitter=4, **kw):
    """The plain solve, then the same with a little chance in every choice; the best week is kept."""
    best_plan = solve(players, **kw)
    best_v, best_snap = plan_value(best_plan), snapshot(players, best_plan)[0]
    W = dict(kw.get("W", WEIGHTS), jitter=jitter)
    kw2 = dict(kw, W=W)
    for _ in range(tries):
        plan = solve(players, **kw2)
        v = plan_value(plan)
        if v > best_v:
            best_v, best_plan, best_snap = v, plan, snapshot(players, plan)[0]
    restore(players, best_snap)
    return best_plan


def solve_repair(players, last_plan, W=WEIGHTS, order=(40, 20, 10)):
    """Stable mode: last week's groups keep their night and everybody who can still come; only the
    holes are filled. New groups are formed from whoever is left."""
    for p in players:
        p.nights, p.placed = set(), {}
    out = {}
    for size in order:
        scarce = scarcity(players, size)
        rosters = []
        for old in last_plan.get(size, []):
            r = build_roster(players, size, old.night, W, old.gid, scarce, keep=old.members)
            if r and r.viable():
                commit(r)
                rosters.append(r)
        nxt = max([r.gid for r in last_plan.get(size, [])] + [-1]) + 1
        rosters += solve_size(players, size, W, first_gid=nxt)
        out[size] = rosters
    return out
