"""tools/compat-collect.py (docs/dev/archive/compat-instructions.md 10): a lab round's saved files -> one report per run,
with names, GUIDs and quoted text stripped. Synthetic data only."""

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
T0 = 1794420000


def write_round(sv: Path) -> None:
    sv.mkdir(parents=True)
    (sv / "AmazingHubDev.lua").write_text(f'''
AmazingHubDevDB = {{ ["lab"] = {{ ["runs"] = {{
  ["20261130-180000-S1a"] = {{ ["set"] = "S1a", ["label"] = "EllesmereUI", ["verdict"] = "bad", ["started"] = {T0},
    ["finished"] = {T0 + 300}, ["smokeDone"] = {T0 + 60}, ["build"] = "1.60.1.70888", ["style"] = "forever",
    ["addons"] = {{ ["EllesmereUI"] = "9.9.6", ["AmazingHub"] = "0.8.0" }},
    ["steps"] = {{ {{ ["name"] = "tab now", ["records"] = {{}} }},
                  {{ ["name"] = "tab guild > chat", ["records"] = {{ {{ ["kind"] = "error", ["n"] = 2,
                     ["msg"] = "x.lua:1: attempt to index nil" }} }} }} }},
    ["manual"] = {{ ["records"] = {{ {{ ["kind"] = "blocked", ["who"] = "EllesmereUIQoL", ["what"] = "UNKNOWN()" }} }} }} }},
}} }} }}
''', "utf-8")
    (sv / "AmazingHub.lua").write_text(f'''
AmazingHubDB = {{ ["compat"] = {{ ["errors"] = {{
  {{ ["sig"] = "0a1b2c3d", ["feature"] = "Window", ["n"] = 2, ["last"] = {T0 + 30},
     ["msg"] = "Window.lua:9: bad argument \\"Somebody Secretname\\" Player-1234-00ABCDEF", ["foreign"] = "EllesmereUIBlizzardSkin" }},
  {{ ["sig"] = "ffffffff", ["feature"] = "Old", ["n"] = 1, ["last"] = {T0 - 86400}, ["msg"] = "an old one" }},
}} }} }}
''', "utf-8")
    (sv / "BugGrabber.lua").write_text(f'''
BugGrabberDB = {{ ["session"] = 7, ["errors"] = {{
  {{ ["message"] = "Interface/AddOns/AmazingHub/UI/Window.lua:9: oops \\"Whispered words\\"", ["time"] = {T0 + 31},
     ["counter"] = 3, ["session"] = 7,
     ["stack"] = "[Interface/AddOns/EllesmereUIBlizzardSkin/x.lua]:5\\n[Interface/AddOns/AmazingHub/UI/Window.lua]:9" }},
}} }}
''', "utf-8")


def test_a_round_becomes_reports_without_names(tmp_path):
    sv = tmp_path / "_forever_" / "WTF" / "Account" / "TESTACCOUNT" / "SavedVariables"
    write_round(sv)
    logs = tmp_path / "_forever_" / "Logs"
    logs.mkdir()
    (logs / "taint.log").write_text("11/30 18:00:31 Global variable Foo tainted by AmazingHub - Interface/AddOns/AmazingHub/UI/Window.lua:9\n"
                                    "11/30 18:00:32 something about another addon\n", "utf-8")
    out = tmp_path / "runs"
    res = subprocess.run([sys.executable, str(ROOT / "tools" / "compat-collect.py"), "--sv", str(sv), "--out", str(out)],
                         capture_output=True, text=True, check=True)
    assert "1 runs, 1 report(s)" in res.stdout and "S1a: bad" in res.stdout
    text = (out / "20261130-180000-S1a.md").read_text("utf-8")
    assert "Verdict: **bad**" in text
    assert "| tab guild > chat | error ×2: x.lua:1: attempt to index nil |" in text
    assert "blocked action: EllesmereUIQoL tried UNKNOWN()" in text
    assert "hub `0a1b2c3d` Window ×2" in text and "EllesmereUIBlizzardSkin" in text
    assert "BugSack ×3" in text and "our first stack line" in text
    assert "Global variable Foo tainted by AmazingHub" in text and "another addon" not in text
    assert "an old one" not in text                     # outside the run's time
    for secret in ("Somebody", "Secretname", "Whispered", "00ABCDEF", "TESTACCOUNT"):
        assert secret not in text
    # a second call writes nothing new
    res = subprocess.run([sys.executable, str(ROOT / "tools" / "compat-collect.py"), "--sv", str(sv), "--out", str(out)],
                         capture_output=True, text=True, check=True)
    assert "0 report(s)" in res.stdout
