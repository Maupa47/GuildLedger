"""Part 6 of companion.py: what becomes of the addons' files. Synthetic data only."""

import companion
import pytest
from hub_fixture import T0, hub_lua, hubdata_lua, org_lua

NAMES = {"100200300": "Synthetic Guild"}
LUA = f'''
AmazingHubDB = {{ ["Synthetic Guild-Forever"] = {{
  ["sync"] = {{ ["rev"] = {{ ["event"] = {{ ["E1"] = 3, ["E9"] = 5 }}, ["poll"] = {{ ["P1"] = 1 }},
      ["bulletin"] = {{ ["board"] = 4 }}, ["gbankneed"] = {{ ["needs"] = 2 }} }} }},
  ["calendar"] = {{
    ["events"] = {{ ["E1"] = {{ ["id"] = "E1", ["title"] = "Fishing", ["when"] = {T0 + 9000}, ["kind"] = "SOCIAL", ["author"] = "Offi Cer",
        ["canceled"] = false, ["shareAlliance"] = false, ["allyPending"] = {{ ["x"] = 1 }},
        ["rsvps"] = {{ ["Alia Testwood-Forever"] = {{ ["name"] = "Alia Testwood", ["status"] = "yes", ["ts"] = {T0} }} }} }},
      ["E9"] = {{ ["title"] = "Still here", ["when"] = {T0} }}, ["bad"] = 7 }},
    ["deleted"] = {{ ["E9"] = {T0 + 5} }},
  }},
  ["wishBook"] = {{ ["lists"] = {{ ["Alia Testwood-Forever"] = {{ ["at"] = {T0}, ["w"] = {{ 19019, -18832 }} }}, ["Bad-Forever"] = 3 }},
      ["sent"] = {{ ["Alia Testwood-Forever"] = 1 }} }},
  ["craftOrders"] = {{ ["O1"] = {{ ["id"] = "O1", ["who"] = "Alia Testwood-Forever", ["item"] = 2589, ["n"] = 2, ["st"] = "open",
      ["ts"] = {T0}, ["at"] = {T0}, ["rg"] = {{ 1, 2 }} }} }},
  ["guildBank"] = {{ ["requests"] = {{ ["R1"] = {{ ["id"] = "R1", ["who"] = "Bram Exampleson", ["item"] = 2589, ["n"] = 1, ["st"] = "open",
      ["ts"] = {T0}, ["at"] = {T0} }} }}, ["needs"] = {{ [2589] = {{ ["n"] = 40, ["note"] = "raid" }} }} }},
  ["polls"] = {{ ["list"] = {{ ["P1"] = {{ ["id"] = "P1", ["question"] = "Earlier?", ["options"] = {{ "Yes", "No" }}, ["ts"] = {T0},
      ["author"] = "Offi Cer", ["closed"] = false, ["votes"] = {{ ["Alia Testwood-Forever"] = 1 }} }} }} }},
  ["bulletin"] = {{ ["messages"] = {{ {{ ["id"] = "B1", ["text"] = "Hello", ["author"] = "Offi Cer", ["ts"] = {T0} }} }}, ["seen"] = {{ ["B1"] = true }} }},
}} }}
'''


def hub_rows(lua, names=NAMES):
    """{kind: [row]}"""
    out = {kind: [] for kind in companion.SENT_FROM_AMAZING_HUB}
    for guild, kind, row in companion.rows_from_amazing_hub(companion.read_lua(lua.encode()), names, T0 + 5000):
        assert guild in names
        out[kind].append(row)
    return out


def test_guildledger_rows(basic):
    rows = companion.rows_from_guildledger(basic)
    kinds = [kind for _, kind, _ in rows]
    assert {k: kinds.count(k) for k in kinds} == {"chat": 7, "event": 5, "roster": 1}
    roster = next(row for _, kind, row in rows if kind == "roster")
    assert roster["at"] == 1794420060 and roster["members"][0]["g"] == "Player-1111-0000AAAA"
    assert companion.guild_names(basic) == NAMES


def test_a_field_that_part_1_does_not_name_stays_on_the_pc(basic):
    guild = basic["GuildLedgerDB"]["guilds"]["100200300"]
    guild["links"] = [{"id": "l1", "t": T0, "k": "link", "code": "AB12CD", "n": "Alia", "by": "Bram"}]
    guild["beacons"] = [{"t": T0, "sig": "x"}]
    guild["whispers"] = [{"m": "SECRET"}]
    guild["chat"][0]["m"] = {"a table": "SECRET"}
    for place in ("chat", "ev", "links", "beacons"):
        guild[place][0]["later"] = "SECRET"
    guild["roster"]["Player-1111-0000AAAA"]["note"] = "SECRET"
    rows = companion.rows_from_guildledger(basic)
    assert {kind for _, kind, _ in rows} == {"chat", "event", "roster", "link", "beacon"} and "SECRET" not in str(rows)
    assert next(row for _, kind, row in rows if kind == "link") == {"id": "l1", "t": T0, "k": "link", "code": "AB12CD", "n": "Alia"}


@pytest.mark.parametrize("schema", [4, None, "1"])
def test_an_unknown_format_is_not_read(schema):
    with pytest.raises(ValueError):
        companion.rows_from_guildledger({"GuildLedgerDB": {"schema": schema, "guilds": {}}})


def test_an_empty_or_odd_file_gives_nothing():
    for saved in ({}, {"GuildLedgerDB": "x"}, {"GuildLedgerDB": []}, {"GuildLedgerDB": {"schema": 1, "guilds": {"5": {"chat": 7}, "6": 1}}}):
        assert companion.rows_from_guildledger(saved) == []
    for hub in (3, {}, {"points": 5, "org": [1], "calendar": "x", "guildBank": {"tabs": 1}, "raidTracker": {"sessions": {"x": 1}}}):
        assert companion.rows_from_amazing_hub({"AmazingHubDB": {"G-R": hub}}, {"1": "G"}, T0) == []


def test_hub_rows_carry_points_standings_loot_wishlists_raids():
    rows = hub_rows(hub_lua())
    assert len(rows["points"]) == 3 and {r["member"] for r in rows["points"]} == {"alia testwood", "bram exampleson"}
    assert {(r["pool"], r["name"], r["cur"]) for r in rows["standing"]} == {
        ("", "Alia Testwood", 60), ("", "Bram Exampleson", 90), ("Core A", "Cora Sample", 12)}
    assert rows["loot"][0]["item"] == 19019 and rows["loot"][0]["item_name"] == "Thunderfury"
    assert [i["item"] for i in rows["wishlist"][0]["items"]] == [19019, 18832]
    assert rows["wishlist"][0]["items"][1]["off"] is True
    raid = rows["raid"][0]
    assert raid["name"] == "Molten Core" and raid["bosses"][0]["name"] == "Ragnaros" and len(raid["players"]) == 2


def test_rows_from_the_hub_tables():
    rows = hub_rows(hubdata_lua())
    profs = {(r["member"], r["prof"]): r for r in rows["prof"]}
    assert profs[("alia testwood", 197)]["recipes"] == [2387, 2389, 3915] and profs[("alia testwood", 197)]["skill"] == 150
    assert profs[("bram exampleson", 164)]["src"] == "native" and profs[("bram exampleson", 164)]["skill"] is None
    assert profs[("alia testwood", 197)]["name"] == "Alia Testwood"           # the surname is kept, the realm dropped
    tab = rows["bank_tab"][0]
    assert tab["tab"] == 1 and tab["slots"] == [[1, 2589, 20], [7, 2592, 5]]
    assert rows["bank_money"] == [{"t": T0 + 100, "copper": 1234567, "by": "Offi Cer"}]
    assert [r["id"][16:] for r in rows["bank_log"]] == ["", "#2"]  # two equal deposits stay two
    assert rows["altlink"][0]["main"] == "Alia Testwood-Forever"


def test_the_lists_are_read_and_only_the_named_fields_leave():
    out = hub_rows(LUA)
    ev = {r["id"]: r for r in out["calevent"]}
    assert set(ev) == {"E1", "E9"} and ev["E1"]["rev"] == 3 and ev["E9"]["gone"] and ev["E9"]["rec"] == {}
    assert ev["E1"]["rec"]["rsvps"]["Alia Testwood-Forever"] == {"name": "Alia Testwood", "status": "yes", "ts": T0}
    assert "allyPending" not in ev["E1"]["rec"] and "shareAlliance" not in ev["E1"]["rec"]
    assert "rg" not in out["craftorder"][0]["rec"] and out["craftorder"][0]["at"] == T0
    assert out["bankneeds"][0]["rec"]["needs"] == {"2589": {"n": 40, "note": "raid"}} and out["bankneeds"][0]["rev"] == 2
    assert out["poll"][0]["rec"]["votes"] == {"Alia Testwood-Forever": 1} and out["poll"][0]["rec"]["options"] == ["Yes", "No"]
    assert out["wish"] == [{"id": "alia testwood", "at": T0, "rec": {"w": [19019, -18832]}}]
    assert out["bulletin"][0]["rev"] == 4 and "seen" not in out["bulletin"][0]["rec"]


def test_other_guilds_and_no_guild_stay_on_the_pc():
    assert companion.rows_from_amazing_hub(companion.read_lua(hub_lua().encode()), {}, T0) == []
    two = {"1": "Another Guild", "2": "A Third"}
    assert companion.rows_from_amazing_hub(companion.read_lua(hub_lua().encode()), two, T0) == []


def test_the_old_copy_without_a_realm_is_skipped_once_there_is_one_with():
    def hub(name):
        return {"points": {"standings": {"x": {"name": name}}}}
    saved = {"AmazingHubDB": {"G-": hub("Old"), "G-Realm": hub("New"), "_dbVersion": 2}}
    assert [row["name"] for _, _, row in companion.rows_from_amazing_hub(saved, {"1": "G"}, T0)] == ["New"]
    del saved["AmazingHubDB"]["G-Realm"]
    assert [row["name"] for _, _, row in companion.rows_from_amazing_hub(saved, {"1": "G"}, T0)] == ["Old"]


def test_points_per_player_name_the_other_characters():
    hub = {"points": {"config": {"packAlts": {"Alt One": "Main Man", "Alt Two": "Main Man", "x": 5}},
                      "standings": {"Main Man-R": {"name": "Main Man", "current": 70}, "Solo-R": {"name": "Solo", "current": 30}}}}
    rows = companion.rows_from_amazing_hub({"AmazingHubDB": {"G-R": hub}}, {"1": "G"}, T0)
    assert {row["name"]: row["alts"] for _, _, row in rows} == {"Main Man": ["Alt One", "Alt Two"], "Solo": []}


def test_raid_records_are_kept_whole():
    rows = hub_rows(org_lua(extra_field=True))
    assert rows["signup"][0]["rec"]["zz"] == "a later field" and rows["signup"][1]["off"] is True
    assert rows["raidplan"][0]["week"] == 1094 and "1094-10-0" in rows["raidplan"][0]["answers"]
    assert rows["raidstats"][0]["rev"] == 1
    night = """AmazingHubDB = { ["Synthetic Guild-Forever"] = { ["org"] = { ["nights"] = { ["1094-10-0"] = { ["id"] = "1094-10-0",
      ["w"] = 1094, ["size"] = 10, ["st"] = 100, ["en"] = 200, ["at"] = 50, ["r"] = { ["Alia Testwood-Forever"] = {
      ["p"] = 50, ["q"] = 50, ["h"] = { [1796900060] = "n" } } } } } } } }"""
    assert hub_rows(night)["raidnight"][0]["rec"]["r"]["Alia Testwood-Forever"]["h"] == {1796900060: "n"}


def test_drops_and_trainers():
    lua = """AmazingHubDB = { ["Synthetic Guild-Forever"] = { ["packSeen"] = { ["trainer"] = { [2387] = 120 }, ["trainerAt"] = 9,
      ["drops"] = { { ["t"] = 600, ["i"] = 409, ["n"] = "Molten Core", ["e"] = 672, ["b"] = "Ragnaros", ["x"] = 1,
      ["items"] = { { 19019, 5, "Thunderfury" }, { 5 } } }, { ["i"] = 409 } } } } }"""
    rows = hub_rows(lua)
    assert rows["trainer"] == [{"spell": 2387, "skill": 120, "seen": 9}]
    assert [(r["id"], r["name"], r["quality"], r["exact"]) for r in rows["drop"]] == [
        ("409|672|19019|2", "Thunderfury", 5, 1), ("409|672|5|2", "", None, 1)]
