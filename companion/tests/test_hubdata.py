"""Hub data outside the game (shared/schema.md 8): professions, guild bank, alt links from AmazingHub.lua.
Synthetic data only."""

from guildledger import hubdata
from guildledger.store import Spool
from guildledger.svparse import parse, parse_file
from hub_fixture import FIX, T0


def hubdata_lua(bank_t=T0 + 100, skill=150, unlink=False, ledger_extra=False):
    alt = ('{ ["removed"] = true, ["author"] = "Offi Cer-Forever", ["ts"] = %d }' % (T0 + 50) if unlink
           else '{ ["main"] = "Alia Testwood-Forever", ["author"] = "Offi Cer-Forever", ["ts"] = %d }' % (T0 + 10))
    extra_line = ('{ ["k"] = 0, ["t"] = %d, ["ty"] = "d", ["n"] = "Bram Exampleson", ["g"] = 50000 },' % (T0 + 300)
                  if ledger_extra else "")
    return f'''
AmazingHubDB = {{
["Synthetic Guild-Forever"] = {{
  ["professions"] = {{
    ["Alia Testwood-Forever"] = {{ ["src"] = "addon", ["ts"] = {T0 + skill}, ["profs"] = {{
        [197] = {{ ["rank"] = {skill}, ["max"] = 225, ["h"] = 1, ["n"] = 3, ["recipes"] = {{ 2387, 2389, 3915 }}, ["extra"] = {{}} }},
        [186] = {{ ["rank"] = 40, ["max"] = 75, ["h"] = 2, ["n"] = 0, ["recipes"] = {{}}, ["extra"] = {{}} }},
    }} }},
    ["Bram Exampleson-Forever"] = {{ ["src"] = "native", ["ts"] = {T0}, ["profs"] = {{ [164] = {{}} }} }},
  }},
  ["guildBank"] = {{
    ["tabs"] = {{
      {{ ["name"] = "Mats", ["ts"] = {bank_t}, ["by"] = "Offi Cer", ["slots"] = {{
          [1] = {{ ["id"] = 2589, ["c"] = 20 }}, [7] = {{ ["id"] = 2592, ["c"] = 5 }} }} }},
    }},
    ["moneyNow"] = 1234567, ["moneyTs"] = {bank_t}, ["moneyBy"] = "Offi Cer",
    ["ledger"] = {{
      {{ ["k"] = 1, ["t"] = {T0 + 200}, ["ty"] = "d", ["n"] = "Alia Testwood", ["id"] = 2589, ["c"] = 20 }},
      {{ ["k"] = 1, ["t"] = {T0 + 200}, ["ty"] = "d", ["n"] = "Alia Testwood", ["id"] = 2589, ["c"] = 20 }},
      {extra_line}
    }},
  }},
  ["altSync"] = {{ ["v"] = 1, ["rev"] = {{}}, ["links"] = {{ ["Cora Sample-Forever"] = {alt} }} }},
}},
}}
'''


def spool(tmp_path):
    s = Spool(tmp_path / "s.db")
    s.import_sv(parse_file(str(FIX / "basic.lua")), "Testa Collector")
    return s


def n(s, table):
    return s.db.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]


def test_rows_from_the_hub_tables():
    rows = hubdata.rows_from_hub(parse(hubdata_lua())["AmazingHubDB"]["Synthetic Guild-Forever"])
    profs = {(r["member"], r["prof"]): r for r in rows["prof"]}
    assert profs[("alia testwood", 197)]["recipes"] == [2387, 2389, 3915] and profs[("alia testwood", 197)]["skill"] == 150
    assert profs[("bram exampleson", 164)]["src"] == "native" and profs[("bram exampleson", 164)]["skill"] is None
    assert profs[("alia testwood", 197)]["name"] == "Alia Testwood"           # the surname is kept, the realm dropped
    tab = rows["bank_tab"][0]
    assert tab["tab"] == 1 and tab["slots"] == [[1, 2589, 20], [7, 2592, 5]]
    assert rows["bank_money"] == [{"t": T0 + 100, "copper": 1234567, "by": "Offi Cer"}]
    assert [r["id"][16:] for r in rows["bank_log"]] == ["", "#2"]  # two equal deposits stay two
    assert rows["altlink"][0]["main"] == "Alia Testwood-Forever"


def test_import_twice_adds_nothing_and_newer_data_replaces(tmp_path):
    s = spool(tmp_path)
    first = hubdata.import_hub(s.db, parse(hubdata_lua()), s.guild_names(), "Testa Collector")
    assert first.profs == 3 and first.tabs == 1 and first.money == 1 and first.log_new == 2 and first.alts == 1
    assert len(hubdata.pending(s.db, s.guild_names() and next(iter(s.guild_names())))) == 8
    g = next(iter(s.guild_names()))
    hubdata.mark_uploaded(s.db, g, hubdata.pending(s.db, g))
    again = hubdata.import_hub(s.db, parse(hubdata_lua()), s.guild_names(), "Testa Collector")
    assert again.changed == 0 and hubdata.pending(s.db, g) == []
    # an older bank picture changes nothing; a newer skill, a new ledger line and an unlink do
    later = hubdata.import_hub(s.db, parse(hubdata_lua(bank_t=T0 + 50, skill=160, unlink=True, ledger_extra=True)),
                               s.guild_names(), "Testa Collector")
    assert later.tabs == 0 and later.money == 0 and later.profs == 1 and later.log_new == 1 and later.alts == 1
    kinds = sorted(k for k, _ in hubdata.pending(s.db, g))
    assert kinds == ["altlink", "bank_log", "prof"]
    assert s.db.execute("SELECT removed FROM alt_links").fetchone()[0] == 1
    assert n(s, "hub_profs") == 3 and n(s, "bank_log") == 3


def org_lua(at=T0 + 10, rev=1, answers=True, extra_field=False):
    """The raid organisation part of an AmazingHub.lua (docs/dev/archive/organisation-instructions.md 8)."""
    future = ', ["zz"] = "a later field"' if extra_field else ""
    ans = ('["answers"] = { [1094] = { ["1094-10-0"] = { ["Alia Testwood-Forever"] = { ["a"] = "yes", ["t"] = %d } } } },'
           % (T0 + 20)) if answers else ""
    return f'''
AmazingHubDB = {{
["Synthetic Guild-Forever"] = {{
  ["org"] = {{
    ["signups"] = {{
      ["Alia Testwood-Forever"] = {{ ["rec"] = {{ ["v"] = 1, ["at"] = {at}, ["ok"] = {at}, ["r"] = "HD", ["s"] = 1, ["n"] = 2,
          ["w"] = "WCNNNNN", ["d"] = {{ ["20261224"] = "N" }}{future} }}, ["src"] = "own", ["got"] = {at} }},
      ["Bram Exampleson-Forever"] = {{ ["rec"] = {{ ["v"] = 1, ["at"] = {T0}, ["off"] = true }}, ["src"] = "relay" }},
    }},
    ["plans"] = {{ [1094] = {{ ["rev"] = {rev}, ["at"] = {T0 + rev}, ["by"] = "Offi Cer", ["v"] = {{ ["week"] = 1094,
        ["raids"] = {{ {{ ["id"] = "1094-10-0", ["size"] = 10, ["gid"] = 0, ["night"] = 1,
            ["seats"] = {{ {{ ["k"] = "Alia Testwood-Forever", ["r"] = "H" }} }} }} }} }} }} }},
    {ans}
    ["statsDoc"] = {{ ["rev"] = 1, ["at"] = {T0 + 30}, ["by"] = "Offi Cer", ["v"] = {{ ["by"] = {{
        ["Alia Testwood-Forever"] = {{ ["seated"] = 1, ["came"] = 1 }} }} }} }},
  }},
}},
}}
'''


def test_raid_signups_weeks_and_counts_are_kept_whole_and_merge_newest(tmp_path):
    s = spool(tmp_path)
    g = next(iter(s.guild_names()))
    first = hubdata.import_hub(s.db, parse(org_lua(extra_field=True)), s.guild_names(), "Testa Collector")
    assert first.signups == 2 and first.plans == 1 and first.stats == 1
    rec = __import__("json").loads(s.db.execute("SELECT rec FROM raid_signups WHERE member='alia testwood'").fetchone()[0])
    assert rec["r"] == "HD" and rec["d"] == {"20261224": "N"} and rec["zz"] == "a later field"   # kept whole
    assert s.db.execute("SELECT off FROM raid_signups WHERE member='bram exampleson'").fetchone()[0] == 1
    plan = s.db.execute("SELECT plan, answers FROM raid_plans WHERE week=1094").fetchone()
    assert '"1094-10-0"' in plan[0] and '"yes"' in plan[1]
    kinds = sorted({k for k, _ in hubdata.pending(s.db, g)} & {"signup", "raidplan", "raidstats"})
    assert kinds == ["raidplan", "raidstats", "signup"]
    hubdata.mark_uploaded(s.db, g, hubdata.pending(s.db, g))
    again = hubdata.import_hub(s.db, parse(org_lua(extra_field=True)), s.guild_names(), "Testa Collector")
    assert again.signups == 0 and again.plans == 0 and again.stats == 0
    older = hubdata.import_hub(s.db, parse(org_lua(at=T0 + 5, answers=False)), s.guild_names(), "Testa Collector")
    assert older.signups == 0 and older.plans == 0          # an older sign-up and fewer answers change nothing
    newer = hubdata.import_hub(s.db, parse(org_lua(at=T0 + 99, rev=2)), s.guild_names(), "Testa Collector")
    assert newer.signups == 1 and newer.plans == 1
    assert s.db.execute("SELECT rev FROM raid_plans WHERE week=1094").fetchone()[0] == 2


def test_raid_nights_of_two_collectors_become_one(tmp_path):
    key, seat = "Alia Testwood-Forever", {"p": T0, "q": T0}
    base = {"id": "1094-10-0", "w": 1094, "size": 10, "st": T0 + 90000, "en": T0 + 100800, "at": T0}
    one = {**base, "r": {key: {**seat, "h": {str(T0 + 60): "n"}}}}
    two = {**base, "b": T0 + 90000, "e": T0 + 99000, "r": {key: {**seat, "h": {str(T0 + 90): "y"}, "y": {"s": "s", "at": T0 + 60}, "c": True, "f": T0 + 90000},
                                                          "Bram Exampleson-Forever": {"c": True, "f": T0 + 90100}}}
    dbs = []
    for i, order in enumerate(((one, two), (two, one), (one, two, one))):
        (tmp_path / str(i)).mkdir()
        s = spool(tmp_path / str(i))
        g = next(iter(s.guild_names()))
        for rec in order:
            hubdata.merge(s.db, g, "raidnight", [{"id": rec["id"], "week": 1094, "rec": rec}], "Testa Collector")
        dbs.append(s.db.execute("SELECT rec FROM raid_nights").fetchone()[0])
    assert dbs[0] == dbs[1] == dbs[2]
    row = __import__("json").loads(dbs[0])["r"][key]
    assert row["y"]["s"] == "s" and row["c"] and row["h"] == {str(T0 + 60): "n", str(T0 + 90): "y"}
    assert hubdata.merge(s.db, g, "raidnight", [{"id": one["id"], "week": 1094, "rec": one}], None).nights == 0
    rows = [r for r in hubdata.pending(s.db, g) if r[0] == "raidnight"]
    assert len(rows) == 1
    hubdata.mark_uploaded(s.db, g, rows)
    assert not [r for r in hubdata.pending(s.db, g) if r[0] == "raidnight"]


def test_raid_nights_are_read_from_the_saved_file():
    lua = """AmazingHubDB = { ["Synthetic Guild-Forever"] = { ["org"] = { ["nights"] = { ["1094-10-0"] = { ["id"] = "1094-10-0",
      ["w"] = 1094, ["size"] = 10, ["st"] = 100, ["en"] = 200, ["at"] = 50, ["r"] = { ["Alia Testwood-Forever"] = {
      ["p"] = 50, ["q"] = 50, ["h"] = { [1796900060] = "n" } } } } } } } }"""
    rows = hubdata.rows_from_hub(next(iter(parse(lua)["AmazingHubDB"].values())) if "AmazingHubDB" in parse(lua) else next(iter(parse(lua).values())))
    rec = rows["raidnight"][0]["rec"]
    assert {str(t): a for t, a in rec["r"]["Alia Testwood-Forever"]["h"].items()} == {"1796900060": "n"}
