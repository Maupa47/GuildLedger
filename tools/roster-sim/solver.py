"""The raid planner in Python: the website's roster builder and the simulations.

Pure logic, no game calls. A player may bring several characters (`player`, `prio`; admin, 2026-12-26): they
share the nights, and each raid size counts once for the player, but see second_seats. A raid week runs Wednesday to Tuesday. Each player gives, per weekday,
one of four states: W (want), C (can), B (backup only), N (no). The solver fills the 40 first, then
the 20s, then the 10s, as the guild asked. A group that the guild cannot fill keeps open seats.

Began as the prototype of the hub's planner (2026-12-01). Since 2026-12-25 it follows the hub's
`addon/AmazingHub/Features/Raids/OrgSolver.lua` again: the same players, settings and seed give the
same week, seat for seat (addon/tests/test_hub_raids.py compares them). Change both together (its last steps are in `OrgSeats.lua`), then
copy this file to web/amazing_web/solver.py. Only in the hub: pins, closed nights, "keep groups" as
officers use it. Raid hours are no matter of the solver: they are set after the seats (Plan.Window
there, window() in web/amazing_web/planner.py).
"""
from dataclasses import dataclass, field


class Random:
    """The hub's generator (Park-Miller): the same seed gives the same chances here and in the game."""

    def __init__(self, seed=1):
        self.seed(seed)

    def seed(self, seed):
        self.x = int(seed) % 2147483647 or 2147483646

    def random(self):
        self.x = self.x * 48271 % 2147483647
        return self.x / 2147483647


_rng = Random(7)
seed_rng = _rng.seed      # before a week: the hub takes the week's number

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
    "reliable": 8,       # taken off for ten strikes or more (declines, no-shows), less for fewer; 0 = off
    "stay": 0,           # same group as last week (0 in the start phase)
    "buddy": 5,          # everybody under "I'd like to raid with ..." is in the group; one of two names: half of it
    "class_missing": 20, # a new class while a 10 has fewer than CLASS_CUT classes
    "class_extra": 3,    # a new class above that
    "scarce": 6,         # a possible tank or healer used up as damage while those are short
    "seat_missing": 15,  # an empty healer seat
    "tank_missing": 40,  # an empty tank seat
    "lead_missing": 25,  # a raid without a lead, in the week's value
    "lead_reserve": 10,  # a raid led by a reserve lead, in the week's value
    "style": 6,          # competitive ("C") or relaxed ("R") players together
    "prio": [6, 3, 0],   # the character is their first choice, also good, only if needed
}
STRIKES = 10      # more strikes than this take no more off
CLASS_CUT = 5     # a 10 wants this many classes
SEAT_LEVEL = 60   # seated only from this level
MIN_FILL = {40: 0.6, 20: 0.9, 10: 0.9}   # a group needs this share of its seats from the guild, a tank, a healer


class Me:
    """The player behind the characters: their nights and the raid sizes they have, whichever character it is."""

    def __init__(self, id):
        self.id, self.nights, self.placed = id, set(), set()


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
    strikes: float = 0     # for declines and no-shows (reliability.py)
    buddies: list = field(default_factory=list)  # ids of those they would like to raid with, at most three
    reserve: bool = False  # leads only when nobody else does
    style: str = None      # "C" or "R"; None = either, both or nothing said
    signed: int = None     # when they signed up: first come, first served
    level: int = None
    last: dict = field(default_factory=dict)     # size -> group id of last week
    player: object = None  # the same for all characters of one player; None = only this one
    prio: int = 1          # 1 first choice, 2 also good, 3 only for a seat that would stay empty
    placed: dict = field(default_factory=dict)   # solve state: size -> (group id, night, role)
    me: Me = None                                # solve state, shared by the player's characters (join)

    def __post_init__(self):
        if self.player is None:
            self.player = self.id
        self.me = Me(self.player)


def join(players):
    """Before a solve: nobody has a seat, a player's characters share one Me, a wish names a character and means its player."""
    mes = {}
    for p in players:
        p.me, p.placed = mes.setdefault(p.player, Me(p.player)), {}
    owner = {p.id: p.me.id for p in players}
    for p in players:
        p.buddies = [owner.get(b, b) for b in p.buddies]


def seat(p, size, gid, night, role):
    p.me.nights.add(night)
    p.me.placed.add(size)
    p.placed[size] = (gid, night, role)


def unseat(p, size, night):
    p.me.nights.discard(night)
    p.me.placed.discard(size)
    p.placed.pop(size, None)


class Roster:
    def __init__(self, size, night, gid):
        self.size, self.night, self.gid = size, night, gid
        self.members = []          # (player, role)
        self.ids = set()           # the characters
        self.who = set()           # and their players
        self.classes = set()
        self.count = {"T": 0, "H": 0, "D": 0}
        self.styles = {"C": 0, "R": 0}
        self.has_lead = self.has_reserve = False
        self.score = 0.0

    def add(self, p, role, s):
        self.members.append((p, role))
        self.ids.add(p.id)
        self.who.add(p.me.id)
        self.classes.add(p.cls)
        self.count[role] += 1
        if p.style:
            self.styles[p.style] += 1
        self.has_lead = self.has_lead or p.lead
        self.has_reserve = self.has_reserve or p.reserve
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
        return (len(self.members) >= MIN_FILL[self.size] * self.size - 1e-9
                and self.count["T"] >= 1 and self.count["H"] >= 1)

    def complete(self):
        return len(self.members) == self.size


def eligible(p, size, night, again=False):
    """`again`: also a character whose player has a raid of this size already."""
    return (size in p.sizes and size not in p.placed and (again or size not in p.me.placed) and p.avail[night] in "WC"
            and night not in p.me.nights and len(p.me.nights) < p.max_nights)


def friends(p, r):
    """The share (0 to 1) of a player's friends in the group: three names are worth what one is."""
    return sum(b != p.me.id and b in r.who for b in p.buddies) / len(p.buddies) if p.buddies else 0


def style_fit(p, n):
    """How well a player's style fits the others who named one: 1 all the same, -1 all the other, 0 nothing said."""
    if not p.style or n["C"] + n["R"] == 0:
        return 0
    return (n["C"] - n["R"] if p.style == "C" else n["R"] - n["C"]) / (n["C"] + n["R"])


def prio_score(p, W):
    """What a character's priority takes off, against a first choice: with one character per player nothing changes."""
    return W["prio"][p.prio - 1] - W["prio"][0]


def unreliable(W, p):
    """What a player's strikes take off: in proportion, up to STRIKES."""
    return W["reliable"] * min(p.strikes, STRIKES) / STRIKES


def seat_score(p, role, r, W, scarce):
    s = W["want"] if p.avail[r.night] == "W" else W["can"]
    s += W["role"][p.roles.index(role)]
    if p.satout:
        s += W["satout"]
    s += prio_score(p, W) - unreliable(W, p)
    if r.gid is not None and p.last.get(r.size) == r.gid:
        s += W["stay"]
    if p.cls not in r.classes:
        if r.size == 10:
            s += W["class_missing"] if len(r.classes) < CLASS_CUT else W["class_extra"]
        else:
            s += 1
    s = s + W["buddy"] * friends(p, r) + W["style"] * style_fit(p, r.styles)
    if role == "D" and scarce:
        if "T" in p.roles and scarce.get("T"):
            s -= W["scarce"]
        if "H" in p.roles and scarce.get("H"):
            s -= W["scarce"]
    if W.get("jitter"):
        s += _rng.random() * W["jitter"]
    return s


def build_roster(players, size, night, W, gid, scarce, keep=()):
    able = [p for p in players if eligible(p, size, night)]
    cands, spare = [p for p in able if p.prio < 3], [p for p in able if p.prio == 3]   # spare: only for a seat that would stay empty
    if not able:
        return None
    t = TEMPLATES[size]
    r = Roster(size, night, gid)
    # repair mode: last week's members keep their seat when they can still come
    for p, role in keep:
        if p.me.id not in r.who and eligible(p, size, night) and r.room(role):
            r.add(p, role, seat_score(p, role, r, W, scarce))

    def best(roles, pool):
        top, top_s, top_role = None, None, None
        for p in pool:
            if p.me.id in r.who:
                continue
            for role in roles:
                if role in p.roles and r.room(role):
                    s = seat_score(p, role, r, W, scarce)
                    if top_s is None or s > top_s:
                        top, top_s, top_role = p, s, role
        return top, top_s, top_role

    # 1. the raid lead, in the role they like best; else a reserve lead; else the raid is planned without one
    if not r.has_lead:
        p, s, role = best(["T", "H", "D"], [c for c in cands if c.lead])
        if p is None and not r.has_reserve:
            p, s, role = best(["T", "H", "D"], [c for c in cands if c.reserve])
        if p is not None:
            r.add(p, role, s)
    # 2. the scarce seats first: tanks to the minimum, then healers
    while r.count["T"] < t["tmin"]:
        p, s, role = best(["T"], cands)
        if p is None:
            p, s, role = best(["T"], spare)
        if p is None:
            break
        r.add(p, role, s)
    while r.count["H"] < t["heal"]:
        p, s, role = best(["H"], cands)
        if p is None:
            p, s, role = best(["H"], spare)
        if p is None:
            break
        r.add(p, role, s)
    # 3. everybody else: damage, or one more tank up to the maximum for those who tank first
    while len(r.members) < size:
        top, top_s, top_role = None, None, None
        for p in cands:
            if p.me.id in r.who:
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
            top, top_s, top_role = best(["D"], spare)
        if top is None:
            break
        r.add(top, top_role, top_s)
    o = r.open_seats()
    r.score = r.score - W["tank_missing"] * o["T"] - W["seat_missing"] * o["H"]
    # raids with a lead are formed first, then those with a reserve lead
    if not r.has_lead:
        r.score -= 10000 if r.has_reserve else 20000
    return r


def scarcity(players, size):
    pool = {}   # a player counts once, as whatever one of their characters can do
    for p in players:
        if size in p.sizes and p.prio < 3:
            pool.setdefault(p.me.id, set()).update(p.roles)
    groups = max(1, round(len(pool) / size))
    if groups <= 1:
        return {}
    t = TEMPLATES[size]
    out = {}
    out["T"] = sum("T" in roles for roles in pool.values()) < 1.5 * t["tmin"] * groups
    out["H"] = sum("H" in roles for roles in pool.values()) < 1.5 * t["heal"] * groups
    return out


def commit(r):
    for p, role in r.members:
        seat(p, r.size, r.gid, r.night, role)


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
                        if (rp != rq or p.style != q.style or p.lead or q.lead or (p.reserve and not a.has_lead)
                                or (q.reserve and not b.has_lead) or friends(p, a) > 0 or friends(q, b) > 0):
                            continue
                        if a.night != b.night:
                            if b.night in p.me.nights or a.night in q.me.nights:
                                continue
                            if rank[p.avail[b.night]] < rank[p.avail[a.night]] or rank[p.avail[b.night]] == 0:
                                continue
                            if rank[q.avail[a.night]] < rank[q.avail[b.night]] or rank[q.avail[a.night]] == 0:
                                continue
                        ca = {m.cls for k, (m, _) in enumerate(a.members) if k != i} | {q.cls}
                        cb = {m.cls for k, (m, _) in enumerate(b.members) if k != j} | {p.cls}
                        if len(ca) < min(CLASS_CUT, len(a.classes)) or len(cb) < min(CLASS_CUT, len(b.classes)):
                            continue
                        na = mean_ilvl(a) + (q.ilvl - p.ilvl) / len(a.members)
                        nb = mean_ilvl(b) + (p.ilvl - q.ilvl) / len(b.members)
                        if abs(na - nb) < gap - 0.05:
                            a.members[i], b.members[j] = (q, rp), (p, rq)
                            a.ids.discard(p.id); a.ids.add(q.id); b.ids.discard(q.id); b.ids.add(p.id)
                            a.who.discard(p.me.id); a.who.add(q.me.id); b.who.discard(q.me.id); b.who.add(p.me.id)
                            a.classes, b.classes = ca, cb
                            unseat(p, a.size, a.night); unseat(q, b.size, b.night)
                            seat(p, b.size, b.gid, b.night, rp); seat(q, a.size, a.gid, a.night, rq)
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
    if p.level is not None and p.level < SEAT_LEVEL:
        return "not level 60 yet"
    if len(p.me.nights) >= p.max_nights:
        return "maximum nights reached"
    free = [n for n in range(7) if p.avail[n] in "WC" and n not in p.me.nights]
    if not free:
        return "no free night left"
    mine = [r for r in rosters if r.size == size and r.night in free]
    if not mine:
        return "no raid on your nights"
    if any(r.room(role) for r in mine for role in p.roles):
        return "seat open, not filled"   # should not happen: a solver fault if it does
    return "no seat in your roles"


def solve(players, W=WEIGHTS, order=(40, 20, 10), do_balance=True, old=None, pinned=None):
    join(players)
    players = [p for p in players if p.level is None or p.level >= SEAT_LEVEL]
    out = {}
    for size in order:
        gids = sorted(old.get(size, ())) if old else ()
        rosters = solve_size(players, size, W, gids, (pinned or {}).get(size))
        if do_balance and len(rosters) > 1:
            balance(rosters)
        out[size] = rosters
    return out


def plan_value(plan, W=WEIGHTS):
    """What a whole week is worth, without the jitter: every seat's day and role, less the empty key seats and missing leads."""
    v = 0
    for rosters in plan.values():
        for r in rosters:
            o = r.open_seats()
            v = v - W["tank_missing"] * o["T"] - W["seat_missing"] * o["H"]
            if not r.has_lead:
                v -= W["lead_reserve"] if r.has_reserve else W["lead_missing"]
            c, x = (sum(p.style == k for p, _ in r.members) for k in "CR")
            # at most one W["style"] per raid: a filled seat is always worth more than players who fit each other
            v += W["style"] * ((c - x) ** 2 / (c + x) / r.size if c + x else 0)
            for p, role in r.members:
                x = (W["want"] if p.avail[r.night] == "W" else W["can"]) + W["role"][p.roles.index(role)]
                x += W["satout"] if p.satout else 0
                # a seat with somebody unreliable, or on a character they like less, is still worth more than an empty one
                v += max(min(x, 1), x + prio_score(p, W) - unreliable(W, p))
    return v


def snapshot(players, plan):
    return {p.id: (set(p.me.nights), set(p.me.placed), dict(p.placed)) for p in players}, plan


def restore(players, snap):
    for p in players:
        p.me.nights, p.me.placed, p.placed = (type(x)(x) for x in snap[p.id])


def _turn(p):
    """Whose turn comes first: who sat out last week and has no strikes, then the fewer strikes, then who sat out, then
    the earlier sign-up."""
    return not (p.satout and not p.strikes), p.strikes, not p.satout, p.signed


def _before(a, b):
    return bool(a.signed and b.signed) and _turn(a) < _turn(b)


def first_come(players, plan):
    """First come, first served, on the finished week: somebody without a seat takes the same role's seat from whoever
    comes after them. Never from a lead; never when a 10 would fall under CLASS_CUT classes."""
    line = sorted((p for p in players if p.signed and (p.level is None or p.level >= SEAT_LEVEL)),
                  key=lambda p: (*_turn(p), p.prio, str(p.id)))

    def swap_one():
        for size, rosters in plan.items():
            for p in (x for x in line if x.prio < 3):
                found = last = None
                for r in rosters:
                    if not eligible(p, size, r.night):
                        continue
                    for k, (q, role) in enumerate(r.members):
                        if (not _before(p, q) or role not in p.roles or q.lead or (q.reserve and not r.has_lead)
                                or (last is not None and not _before(last, q))):
                            continue
                        classes = {m.cls for i, (m, _) in enumerate(r.members) if i != k} | {p.cls}
                        if size != 10 or len(classes) >= CLASS_CUT or len(classes) >= len(r.classes):
                            found, last = (r, k, role, classes), q
                if found:
                    r, k, role, r.classes = found
                    r.members[k] = (p, role)
                    r.ids.discard(last.id)
                    r.ids.add(p.id)
                    r.who.discard(last.me.id)
                    r.who.add(p.me.id)
                    r.has_lead, r.has_reserve = r.has_lead or p.lead, r.has_reserve or p.reserve
                    unseat(last, size, r.night)
                    seat(p, size, r.gid, r.night, role)
                    return True
        return False

    swaps = 0
    while swaps < 2000 and swap_one():
        swaps += 1
    if not swaps:
        return
    # whoever lost a seat may still fit an open one; who is only there for an empty seat comes last
    for size, rosters in plan.items():
        for p in sorted(line, key=lambda p: p.prio == 3):
            for r in rosters:
                free = p.me.id not in r.who and eligible(p, size, r.night)
                role = next((x for x in p.roles if r.room(x)), None) if free else None
                if role:
                    r.add(p, role, 0)
                    seat(p, size, r.gid, r.night, role)


def second_seats(players, plan, W=WEIGHTS):
    """The same raid a second time in the week, on another character: only for the seats still open on the finished
    week (admin, 2026-12-26). Tanks and healers first, then the best fit."""
    for size, rosters in plan.items():
        for r in rosters:
            for role in "THD":
                while r.open_seats()[role] > 0 and r.room(role):
                    top, top_s = None, None
                    for p in players:
                        if (size in p.me.placed and p.me.id not in r.who and role in p.roles
                                and (p.level is None or p.level >= SEAT_LEVEL) and eligible(p, size, r.night, True)):
                            s = seat_score(p, role, r, W, None)
                            if top_s is None or s > top_s:
                                top, top_s = p, s
                    if top is None:
                        break
                    r.add(top, role, top_s)
                    seat(top, size, r.gid, r.night, role)


def solve_best_of(players, tries=30, jitter=4, **kw):
    """The plain solve, then the same with a little chance in every choice; the best week is kept,
    then the earlier sign-ups come first, then the seats still open go to second characters."""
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
    first_come(players, best_plan)
    second_seats(players, best_plan, kw.get("W", WEIGHTS))
    return best_plan


def solve_repair(players, last_plan, W=WEIGHTS, order=(40, 20, 10)):
    """Stable mode: last week's groups keep their night and everybody who can still come; only the
    holes are filled. New groups are formed from whoever is left."""
    join(players)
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
