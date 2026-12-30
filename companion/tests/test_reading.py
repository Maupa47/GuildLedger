"""Part 5 of companion.py: reading the Lua files that the game saves."""

import math
import time

import pytest
from companion import entries, read_lua, table


@pytest.fixture
def tricky(fixtures):
    return read_lua((fixtures / "tricky_strings.lua").read_bytes())


def test_top_level_names(tricky):
    assert set(tricky) == {"TrickyDB", "SecondVar"}
    assert tricky["SecondVar"] == 7


@pytest.mark.parametrize("key,expected", [
    ("quote", 'she said "hi"'),
    ("backslash", "C:\\Games\\WoW"),
    ("newline", "line1\nline2"),
    ("decimal", "Mädchen"),
    ("raw_utf8", "Testmagø 🙂"),
    ("brackets", "not a long string ]] [[ nope"),
    ("link", "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury, Blessed Blade of the Windseeker]|h|r"),
    ("single", "single 'quoted'"),
    ("tab", "a\tb"),
    ("pipes", "a || b"),
])
def test_strings(tricky, key, expected):
    assert tricky["TrickyDB"][key] == expected


def test_numbers_and_bools(tricky):
    t = tricky["TrickyDB"]
    assert t["neg"] == -42
    assert t["float"] == 3.25
    assert t["exp"] == 1794422681300000 and isinstance(t["exp"], int)
    assert math.isclose(t["negexp"], -0.0015)
    assert t["yes"] is True and t["no"] is False
    assert "gone" not in t


def test_tables(tricky):
    t = tricky["TrickyDB"]
    assert t["list"] == ["a", "b", "c"]
    assert t["sparse"] == {1: "x", 3: "z"}
    assert entries(t["sparse"]) == ["x", "z"]
    assert t["mixed"] == {1: "pos1", "k": "v"}
    assert t["empty"] == {} and entries(t["empty"]) == [] and table(t["empty"]) == {}
    assert t["nested"]["deeper"]["deepest"] == [1, 2]


def test_bom_and_crlf():
    assert read_lua(b'\xef\xbb\xbfX = {\r\n["a"] = "b",\r\n}\r\n') == {"X": {"a": "b"}}


def test_invalid_utf8_is_replaced():
    assert read_lua(b'X = "bad \xff byte"')["X"] == "bad \ufffd byte"


@pytest.mark.parametrize("src", [
    'X = {',
    'X = "unterminated',
    'X = {["a"] "b"}',
    '= 5',
    'X = @',
    'X = "\\300"',
])
def test_errors(src):
    with pytest.raises(ValueError):
        read_lua(src.encode())


def test_large_input_is_fast():
    rows = ",\n".join(
        '{\n["id"] = "1794420000%06d:1",\n["t"] = 1794420000,\n["a"] = "Some Name",\n["m"] = "text \\"q\\" %d",\n}' % (i, i)
        for i in range(20000)
    )
    src = "GuildLedgerDB = {\n[\"chat\"] = {\n" + rows + "\n},\n}\n"
    start = time.perf_counter()
    out = read_lua(src.encode())
    assert len(out["GuildLedgerDB"]["chat"]) == 20000
    assert time.perf_counter() - start < 10
