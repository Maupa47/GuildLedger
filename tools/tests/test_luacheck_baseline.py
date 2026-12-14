"""tools/luacheck-baseline.py: the counting on synthetic luacheck output, and the real gate (cleanup C6)."""
import importlib.util
import os
from collections import Counter
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("luacheck_baseline", ROOT / "tools" / "luacheck-baseline.py")
lb = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lb)

WIN = [
    r"addon/AmazingHub/Features\Loot\A.lua:10:5: (W113) accessing undefined variable 'strlower'",
    r"addon/AmazingHub/Features\Loot\A.lua:20:5: (W113) accessing undefined variable 'strlower'",
    r"addon/AmazingHub/Features\Loot\A.lua:30:9: (W212) unused argument 'self'",
    r"addon/AmazingHub/Features\Loot\A.lua:31:9: (W212) unused argument 'x'",
]


def test_windows_and_linux_paths_give_the_same_keys():
    linux = [ln.replace("\\", "/") for ln in WIN]
    assert lb.count(WIN) == lb.count(linux) == Counter({
        "addon/AmazingHub/Features/Loot/A.lua W113 strlower": 2,
        "addon/AmazingHub/Features/Loot/A.lua W212": 2,
    })


def test_moving_code_changes_nothing_but_a_new_warning_fails():
    base = lb.count(WIN)
    moved = [ln.replace(":10:5:", ":99:1:") for ln in WIN]
    assert lb.report(moved, base) == (0, "")
    code, text = lb.report(WIN + [WIN[3].replace(":31:", ":40:")], base)
    assert code == 1 and "W212: 2 allowed, 3 now" in text and ":40:9:" in text


def test_a_global_swapped_for_another_fails_although_the_count_is_the_same():
    swapped = WIN[:1] + [WIN[1].replace("'strlower'", "'C_MadeUp'")] + WIN[2:]
    code, text = lb.report(swapped, lb.count(WIN))
    assert code == 1 and "W113 C_MadeUp: 0 allowed, 1 now" in text and "strlower: 2 in the baseline, 1 now" in text


def test_fewer_warnings_ask_for_an_update():
    code, text = lb.report(WIN[:3], lb.count(WIN))
    assert code == 1 and "--update" in text and "New luacheck" not in text


def test_the_file_format_round_trips(tmp_path):
    f = tmp_path / "b.txt"
    f.write_text(lb.dump(lb.count(WIN)), "utf-8")
    assert lb.load(f) == lb.count(WIN)


@pytest.mark.parametrize("exit_code", [1, 2])
def test_syntax_errors_are_never_baselined(monkeypatch, exit_code):
    out = "addon/GuildLedger/X.lua:1:1: (E011) expected expression near end of file\n"
    monkeypatch.setattr(lb.subprocess, "run", lambda cmd, **kw: lb.subprocess.CompletedProcess(cmd, exit_code, out, ""))
    with pytest.raises(RuntimeError, match="E011"):
        lb.run_luacheck("luacheck")


def test_a_crash_is_never_baselined(monkeypatch):
    monkeypatch.setattr(lb.subprocess, "run", lambda cmd, **kw: lb.subprocess.CompletedProcess(cmd, 3, "", "boom"))
    with pytest.raises(RuntimeError, match="boom"):
        lb.run_luacheck("luacheck")


def test_luacheck_finds_no_new_warning():
    """The gate. CI installs luacheck 1.2.0 (.github/workflows/tests.yml); there a missing luacheck fails. On a PC
    without it the test is skipped (set LUACHECK to the program's path to run it)."""
    exe = lb.find_luacheck()
    if not exe:
        if os.environ.get("CI"):
            pytest.fail("luacheck is not installed in CI: see .github/workflows/tests.yml")
        pytest.skip("luacheck not installed (set LUACHECK)")
    code, text = lb.report(lb.run_luacheck(exe), lb.load())
    assert code == 0, text
