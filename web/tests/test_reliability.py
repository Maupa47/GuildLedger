"""Officers > Data: strikes as the hub works them out, the page and the spreadsheet files."""

from __future__ import annotations

import csv
import io
import json
from pathlib import Path

import pytest

from amazing_web import reliability

CASES = json.loads((Path(__file__).resolve().parents[2] / "addon/tests/strikes_cases.json").read_text(encoding="utf-8"))["cases"]


@pytest.mark.parametrize("case", CASES, ids=lambda c: c["name"])
def test_the_same_strikes_as_in_the_game(case):
    out = reliability.strikes(case["nights"], case["now"], lambda k: case["owner"].get(k, k))
    for who, want in case["want"].items():
        assert {k: out[who][k] for k in want} == want, who
    for who, said in case["words"].items():
        assert [reliability.words(e) for e in out[who]["list"]] == said, who


def test_the_page_is_for_officers_and_opens_a_raider_and_a_night(site):
    for who in ("member", "lead"):
        assert site.client(who).get("/officer/data").status_code == 403
        assert site.client(who).get("/officer/data/raiders.csv").status_code == 403
    c = site.client("officer")
    page = c.get("/officer/data").text
    assert "No-show" in page and "?who=" in page
    who, night = page.split('?who=')[1].split('"')[0], page.split('?night=')[1].split('"')[0]
    assert "the sign-up was wrong" in c.get(f"/officer/data?who={who}").text
    assert "Declined" in c.get(f"/officer/data?night={night}").text
    assert c.get("/officer/data?who=nobody").status_code == 404
    assert c.get("/officer/data/passwords.csv").status_code == 404


def test_every_spreadsheet_opens(site):
    c = site.client("officer")
    for what in ("raiders", "results", "raids", "points", "loot", "signups"):
        r = c.get(f"/officer/data/{what}.csv")
        assert r.status_code == 200 and "attachment" in r.headers["content-disposition"]
        rows = list(csv.reader(io.StringIO(r.text.lstrip("\ufeff")), delimiter=";"))
        assert len(rows) > 5 and len({len(x) for x in rows}) == 1, what


def test_no_cell_is_a_formula():
    assert "'=1+1" in reliability.sheet(["a"], [["=1+1"]]) and "\r\n-3\r\n" in reliability.sheet(["a"], [[-3]])
