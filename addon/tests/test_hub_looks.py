"""Amazing Hub, the looks on trial (UI/Style/Looks.lua, Ink.lua, SideMenu.lua, Banners.lua; 2027-01-02): chosen, saved,
taken back, and the real window built in each of them on the preview's client (tools/ui-preview), without a picture."""

from __future__ import annotations

import sys

import pytest

from test_hub import HUB

sys.path.insert(0, str(HUB.parents[1] / "tools" / "ui-preview"))
import hub as preview  # noqa: E402

LOOKS = ["bronze", "wartable", "book"]
NIGHT = """
    local Plan, Org = AmazingHub.OrgPlan, AmazingHub.Org
    local week, realm = Plan.WeeksNow()[1], Org.MyKey():match("%-(.*)$")
    local seats = {}
    for i = 1, 10 do seats[i] = { k = "Member0" .. (i % 10) .. "-" .. realm, r = i < 3 and "T" or i < 5 and "H" or "D" } end
    Org.DB().plans[week] = { rev = 1, at = GetServerTime(), by = "Testa", v = { week = week, raids = { {
        id = Plan.RaidId(week, 10, 1), size = 10, night = Org.Today() - Org.WeekFirstDay(week) + 1, seats = seats } } } }
    AmazingHub.Calendar:Create("Barrow Deeps", GetServerTime() + 7500, 10, "", "raid")
"""


def scene(style, tab="home", sub=None, after="", before=NIGHT, width=None):
    s = preview.render_scene(preview.Options(tab=tab, sub=sub, style=style, before=[before], width=width,
                                             after=[after] if after else []))
    assert s.errors == []
    return s


def texts(s):
    return [e["text"] for e in s.items if e["kind"] == "FontString" and e.get("text")]


@pytest.mark.parametrize("style", LOOKS)
def test_each_look_draws_the_raid_night_with_every_name_once_by_role(style):
    s = scene(style, "raids", "night")
    words = texts(s)
    assert [w for w in ("Tanks", "Healers", "Damage") if words.count(w) != 1] == []
    assert words.count("Member02") == 1 and words.count("1 of 2") == 2      # tanks and healers, one of each on line


def test_wartable_has_a_side_menu_and_the_next_raid_on_top_in_place_of_its_widget():
    s = scene("wartable")
    by = {e["text"]: e for e in s.items if e["kind"] == "FontString" and e.get("text")}
    for group in ("Raiding", "Guild", "Officers"):
        assert group in by
    assert by["Now"]["x"] == pytest.approx(by["Raids"]["x"], abs=1) and by["Now"]["y"] < by["Raids"]["y"]
    assert "Your next raid" in by and "Next raid" not in by
    narrow = {e["text"]: e for e in scene("wartable", width=700).items if e["kind"] == "FontString" and e.get("text")}
    assert narrow["Now"]["y"] == pytest.approx(narrow["Raids"]["y"], abs=3)      # too narrow: the tabs on top again


def test_classic_keeps_its_page():
    words = texts(scene("classic"))
    assert "Your next raid" not in words and "NEXT RAID" in [w.upper() for w in words]


def test_a_look_is_saved_beside_the_style_and_every_other_choice_takes_it_back():
    scene("classic", after="""
        local db, Style = AmazingHubDB, AmazingHub.Style
        Style:Choose("book")
        assert(db.style == "forever" and db.look == "book" and Style:Picked() == "forever", "from the next /reload on")
        Style:Choose("amazinghub")
        assert(db.style == "amazinghub" and db.look == nil, "taken back")
    """)


def test_the_ink_is_dark_on_paper_and_as_asked_on_dark():
    check = """
        local Ink = AmazingHub.StyleLooks.Ink
        local function luma(r, g, b) return 0.2126 * r ^ 2.2 + 0.7152 * g ^ 2.2 + 0.0722 * b ^ 2.2 end
        for class, c in pairs(AmazingHub.ClassColors) do
            assert(luma(Ink.Of(c.r, c.g, c.b)) < 0.1, class)
        end
        assert(luma(Ink.Of(1, 1, 1)) < 0.03 and Ink.Of(0.1, 0.05, 0) == 0.1)
        local seen = {}
        issecretvalue = function(v) return v == "SECRET" end
        local parent = { __ink = "paper" }
        local fs = { GetObjectType = function() return "FontString" end, GetParent = function() return parent end,
            SetTextColor = function(_, r) seen.r = r end, SetText = function(_, s) seen.text = s end,
            GetText = function() return seen.text end, SetFormattedText = function(_, f, v) seen.form = { f, v } end }
        Ink.Attach(fs)
        fs:SetTextColor(1, 1, 1)
        fs:SetText("|cffffffffwhite|r")
        assert(seen.r < 0.2 and not seen.text:find("ffffff"), "dark words and codes")
        assert(fs:GetText() == "|cffffffffwhite|r", "what was asked for is kept")
        parent.__ink = "dark"
        Ink.Refresh(fs)
        assert(seen.r == 1 and seen.text == "|cffffffffwhite|r", "as asked on a dark surface")
        fs:SetText("SECRET")
        assert(seen.text == "SECRET")
        fs:SetFormattedText("%s x", "SECRET")
        assert(seen.form[1] == "%s x" and seen.form[2] == "SECRET", "the game puts a secret in")
        fs:SetTextColor("SECRET", 1, 1)
        assert(seen.r == "SECRET")
    """
    scene("book", after=check)
