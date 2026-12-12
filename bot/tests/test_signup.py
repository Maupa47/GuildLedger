"""Sign-up, second version, phase F1 (docs/dev/archive/signup-instructions.md 7): the logic without Discord.
Synthetic data only."""

import pytest

from guildledger_bot.community.link import Links
from guildledger_bot.community.signup import (DAY_LOCKS, LOCK_SECONDS, MAX_CHARS, MAX_RESULTS, Signup, class_name)
from guildledger_bot.store import Archive

G = "42"
T0 = 1794355200
ANN, BOB, CAT = 1001, 2002, 3003


class Clock:
    def __init__(self):
        self.t = T0

    def __call__(self):
        return self.t


def member(guid, name, cls, level=30, rank=5):
    return {"g": guid, "n": name, "r": rank, "rn": "Member", "l": level, "c": cls, "ls": T0 - 3600}


ROSTER = [member("P-GM", "Gilda Master", "PALADIN", 60, rank=0),
          member("P-OFF", "Otto Officer", "PRIEST", 55, rank=1),
          member("P-ANN", "Ann One", "MAGE", 30),
          member("P-ANA", "Anaïs Two", "DRUID", 25),
          member("P-AND", "Andy Three", "ROGUE", 12),
          member("P-ANT", "Antje Four", "WARRIOR", 40),
          member("P-ANU", "Anub Five", "HUNTER", 33),
          member("P-HAN", "Hanna Six", "SHAMAN", 20),
          member("P-BOB", "Bob Seven", "WARLOCK", 44)]


@pytest.fixture
def env(tmp_path):
    a = Archive(tmp_path / "a.db")
    clock = Clock()
    links = Links(a, now=clock)
    s = Signup(a, now=clock)
    with a.db:
        a.import_roster(G, T0, ROSTER)
    yield a, links, s, clock
    a.close()


def link(links, a, user, guid, name):
    with a.db:
        a.db.execute("INSERT INTO links VALUES(?,?,?,?,?,?,?)", (G, guid, name, user, None, T0, "test"))


# ------------------------------------------------------------------ search

def test_search_order_limit_and_no_class(env):
    a, links, s, clock = env
    r = s.search("an")
    assert len(r.hits) == MAX_RESULTS and r.more                     # Ann, Anaïs, Andy, Antje, Anub start; Hanna has it
    assert [h.name for h in r.hits] == ["Anaïs Two", "Andy Three", "Ann One", "Antje Four", "Anub Five"]
    assert s.search("ana").hits[0].name == "Anaïs Two"               # accents ignored
    assert [h.name for h in s.search("anna").hits] == ["Hanna Six"]  # inside the name comes after
    assert s.search("a").hits == []                                  # at least two letters
    for h in s.search("an").hits:                                    # rule 3: no class anywhere
        assert not hasattr(h, "cls") and "MAGE" not in h.label() and "Mage" not in h.label()
    assert s.search("ann").hits[0].label() == "Ann One (level 30)"


def test_search_marks_taken_mine_and_protected(env):
    a, links, s, clock = env
    assert s.answer_class(ANN, G, "P-ANN", "MAGE").status == "claimed"
    h = s.search("ann one", user_id=BOB).hits[0]
    assert h.taken and not h.mine
    h = s.search("ann one", user_id=ANN).hits[0]
    assert h.mine and not h.taken
    assert s.search("gilda").hits[0].protected and s.search("otto").hits[0].protected
    assert not s.search("bob").hits[0].protected


def test_classes_menu_is_every_class_sorted_by_name(env):
    a, links, s, clock = env
    names = [class_name(c) for c in s.classes()]
    assert names == sorted(names) and "Mage" in names and len(names) == 9
    assert class_name("DEATHKNIGHT") == "Death Knight" and class_name("NEWCLASS") == "Newclass"


# ------------------------------------------------------------------ the class question

def test_right_class_makes_a_claim_and_ends_guest(env):
    a, links, s, clock = env
    s.set_guest(ANN)
    r = s.answer_class(ANN, G, "P-ANN", "mage")
    assert r.status == "claimed" and r.name == "Ann One"
    assert not s.is_guest(ANN)
    chars = s.characters(ANN)
    assert [(c["name"], c["verified"]) for c in chars] == [("Ann One", False)]
    assert s.answer_class(ANN, G, "P-ANN", "MAGE").status == "mine"
    assert s.answer_class(BOB, G, "P-ANN", "MAGE").status == "taken"


def test_wrong_class_twice_closes_the_character_for_a_day(env):
    a, links, s, clock = env
    r = s.answer_class(BOB, G, "P-ANN", "PRIEST")
    assert r.status == "wrong" and r.tries_left == 1 and not r.officers
    r = s.answer_class(BOB, G, "P-ANN", "ROGUE")
    assert r.status == "closed" and "Ann One" in r.officers and "MAGE" not in r.officers
    assert s.answer_class(BOB, G, "P-ANN", "MAGE").status == "locked"   # even the right answer now
    assert s.answer_class(ANN, G, "P-ANN", "MAGE").status == "claimed"  # someone else is not affected
    clock.t += LOCK_SECONDS + 1
    assert s.check(BOB, G, "P-AND").status == "ok"


def test_three_closed_characters_close_the_sign_up_for_a_day(env):
    a, links, s, clock = env
    for guid in ("P-ANN", "P-ANA", "P-AND")[:DAY_LOCKS]:
        s.answer_class(BOB, G, guid, "EVOKER")
        last = s.answer_class(BOB, G, guid, "EVOKER")
    assert last.status == "day_closed" and "closed for a day" in last.officers
    assert s.locked_until(BOB) == T0 + LOCK_SECONDS
    assert s.answer_class(BOB, G, "P-BOB", "WARLOCK").status == "locked"
    clock.t += LOCK_SECONDS + 1
    assert s.locked_until(BOB) is None
    assert s.answer_class(BOB, G, "P-BOB", "WARLOCK").status == "claimed"


def test_protected_rank_cannot_be_claimed_and_the_setting_moves_it(env):
    a, links, s, clock = env
    assert s.answer_class(ANN, G, "P-GM", "PALADIN").status == "protected"
    assert s.answer_class(ANN, G, "P-OFF", "PRIEST").status == "protected"
    a.set_state("setup.signup.protected_rank_index", "0")
    assert s.answer_class(ANN, G, "P-OFF", "PRIEST").status == "claimed"


def test_at_most_ten_characters(env):
    a, links, s, clock = env
    extra = [member(f"P-X{i}", f"Extra Number{i}", "MAGE", 10) for i in range(MAX_CHARS)]
    with a.db:
        a.import_roster(G, T0 + 1, ROSTER + extra)
    for i in range(MAX_CHARS):
        assert s.answer_class(CAT, G, f"P-X{i}", "MAGE").status == "claimed"
    assert s.answer_class(CAT, G, "P-ANN", "MAGE").status == "limit"


def test_a_character_that_left_the_guild_cannot_be_claimed(env):
    a, links, s, clock = env
    with a.db:
        a.db.execute("UPDATE members SET in_guild=0 WHERE guid='P-BOB'")
    assert s.answer_class(BOB, G, "P-BOB", "WARLOCK").status == "gone"


# ------------------------------------------------------------------ links and claims

def test_a_link_displaces_a_claim_and_a_claim_never_a_link(env):
    a, links, s, clock = env
    assert s.answer_class(BOB, G, "P-ANN", "MAGE").status == "claimed"   # Bob grabs Ann's character
    link(links, a, ANN, "P-ANN", "Ann One")
    assert s.on_linked(ANN, G, "P-ANN") == [BOB]                         # Bob is told
    assert s.characters(BOB) == []
    assert [(c["name"], c["verified"]) for c in s.characters(ANN)] == [("Ann One", True)]
    assert s.answer_class(BOB, G, "P-ANN", "MAGE").status == "taken"     # a claim never displaces a link
    # the owner's own claim simply becomes the link
    s.answer_class(ANN, G, "P-AND", "ROGUE")
    link(links, a, ANN, "P-AND", "Andy Three")
    assert s.on_linked(ANN, G, "P-AND") == []
    assert all(c["verified"] for c in s.characters(ANN))


def test_main_with_claims_only_and_a_chosen_main(env):
    a, links, s, clock = env
    s.answer_class(ANN, G, "P-AND", "ROGUE")       # level 12, claimed first
    clock.t += 5
    s.answer_class(ANN, G, "P-ANT", "WARRIOR")     # level 40
    assert links.main_name(ANN) == "Andy Three"     # no link: the first claim
    assert links.set_main(ANN, "Antje Four") == "Main character: Antje Four."
    assert links.main_name(ANN) == "Antje Four"
    link(links, a, ANN, "P-ANN", "Ann One")
    assert links.main_name(ANN) == "Antje Four"     # a chosen claimed main stays
    links.set_main(ANN, None)
    assert links.main_name(ANN) == "Ann One"        # else the highest-level linked character
    assert "not one of your characters" in links.set_main(ANN, "Bob Seven")


# ------------------------------------------------------------------ not on the list

def test_pending_approved_by_an_officer_then_by_the_member_list(env):
    a, links, s, clock = env
    pid = s.add_pending(CAT, "  Newbie   Person ", "monk")
    s.set_guest(CAT)
    assert s.pending(pid)["name"] == "Newbie Person" and s.pending(pid)["class"] == "MONK"
    assert s.has_record(CAT)
    p = s.approve_pending(pid, officer_id=9)
    assert p["status"] == "approved" and p["decided_by"] == 9 and not s.is_guest(CAT)
    assert s.approve_pending(pid, 9) is None                               # decided once
    assert [c["pending"] for c in s.characters(CAT)] == ["approved"]
    with a.db:
        a.import_roster(G, T0 + 60, ROSTER + [member("P-NEW", "Newbie Person", "DRUID", 2)])
    assert s.resolve_pending() == [(CAT, "Newbie Person")]                 # approved: the name is enough
    assert [(c["name"], c["verified"]) for c in s.characters(CAT)] == [("Newbie Person", False)]


def test_pending_resolves_by_itself_only_with_the_right_class(env):
    a, links, s, clock = env
    p1 = s.add_pending(CAT, "Late Joiner", "SHAMAN")
    p2 = s.add_pending(BOB, "Late Joiner", "MAGE")                         # someone guessing
    with a.db:
        a.import_roster(G, T0 + 60, ROSTER + [member("P-LATE", "Late Joiner", "SHAMAN", 5)])
    assert s.resolve_pending() == [(CAT, "Late Joiner")]
    assert s.pending(p1)["status"] == "done" and s.pending(p2)["status"] == "open"
    assert s.resolve_pending() == []


def test_decline(env):
    a, links, s, clock = env
    pid = s.add_pending(CAT, "Nobody Known", "MAGE")
    assert s.decline_pending(pid, 9)["status"] == "declined"
    assert s.is_guest(CAT) and s.characters(CAT) == []


# ------------------------------------------------------------------ state, records, leaving

def test_state_and_records(env):
    a, links, s, clock = env
    assert s.get_state(ANN) == ("start", {})
    s.set_state(ANN, "class", {"guid": "P-ANN"})
    assert s.get_state(ANN) == ("class", {"guid": "P-ANN"})
    assert not s.has_record(ANN)                   # rule 7: a state alone is no record
    s.set_guest(BOB)
    s.answer_class(ANN, G, "P-ANN", "MAGE")
    assert set(s.users_with_record()) == {ANN, BOB}


def test_release_after_leaving_the_server(env):
    a, links, s, clock = env
    s.answer_class(ANN, G, "P-AND", "ROGUE")
    link(links, a, ANN, "P-ANN", "Ann One")
    s.set_state(ANN, "done")
    s.left_server(ANN)
    assert s.due_for_release() == []
    clock.t += 7 * 86400
    assert s.due_for_release() == [ANN]
    assert sorted(s.release(ANN)) == ["Andy Three", "Ann One"]
    assert not s.has_record(ANN) and s.get_state(ANN)[0] == "start" and s.due_for_release() == []
    assert s.answer_class(BOB, G, "P-ANN", "MAGE").status == "claimed"     # free again


def test_coming_back_stops_the_release(env):
    a, links, s, clock = env
    s.answer_class(ANN, G, "P-AND", "ROGUE")
    s.left_server(ANN)
    s.back_on_server(ANN)
    clock.t += 8 * 86400
    assert s.due_for_release() == []


def test_in_guild_since(env):
    a, links, s, clock = env
    s.answer_class(ANN, G, "P-AND", "ROGUE")
    assert s.in_guild_since(ANN)[0] is True
    with a.db:
        a.db.execute("UPDATE members SET in_guild=0 WHERE guid='P-AND'")
    out, last = s.in_guild_since(ANN)
    assert out is False and last == T0 - 3600
