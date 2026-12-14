"""Luacheck with a baseline (cleanup C6): the warnings that exist today are allowed, a new one fails.

Checked: addon/GuildLedger, addon/AmazingHubDev and the hub's Features/, Core/ and UI/ (upstream's files and ours), with the
repository's
.luacheckrc. The baseline (tools/luacheck-baseline.txt) counts warnings per file and per kind, not per line, so
moving code inside a file changes nothing. Warnings about globals (W1xx) are counted per file, kind AND name: a file
that reads `strlower` 81 times cannot swap one read for an invented API unnoticed (CLAUDE.md hard rule 1).

    python tools/luacheck-baseline.py           # compare; exit 1 on a new warning or a stale baseline
    python tools/luacheck-baseline.py --update  # rewrite the baseline (only after fixing warnings, or for a
                                                # new global that is documented for 1.60.1: better add it to
                                                # read_globals in .luacheckrc)

luacheck comes from the LUACHECK environment variable or the PATH (CI installs 1.2.0, pinned in
.github/workflows/tests.yml). On Windows, into a folder outside the repository:
    gh release download v1.2.0 -R lunarmodules/luacheck -p luacheck.exe
    sha256 of luacheck.exe: 0f1c69c4d09f1ebb4d8df14c215e4553e2e639bd4cb7bf3c639b0daa6198317b
then set LUACHECK to its full path (backslashes if passing a config path by hand). Exit 2: luacheck missing, crashed or found a syntax error (never baselined).
Standard library only. Tests: tools/tests/test_luacheck_baseline.py.
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASELINE = ROOT / "tools" / "luacheck-baseline.txt"
TARGETS = ["addon/GuildLedger", "addon/AmazingHubDev", "addon/AmazingHub/Features", "addon/AmazingHub/Core", "addon/AmazingHub/UI"]
LINE = re.compile(r"^(?P<path>.+?):(?P<line>\d+):(?P<col>\d+)(?:-\d+)?: \((?P<code>[WE]\d+)\) (?P<msg>.*)$")
HEADER = (
    "# luacheck baseline (cleanup C6): warnings allowed today, per file, kind (and global name for W1xx).\n"
    "# Made by `python tools/luacheck-baseline.py --update`; do not edit by hand. A count may only go down.\n"
)


def key(line: str) -> str | None:
    """'path code' or, for a warning about a global, 'path code name'. None for a line that is no finding."""
    m = LINE.match(line.strip())
    if not m:
        return None
    path, code = m["path"].replace("\\", "/"), m["code"]
    if code.startswith("W1"):
        name = re.search(r"'([^']+)'", m["msg"])
        if name:
            return f"{path} {code} {name.group(1)}"
    return f"{path} {code}"


def count(lines: list[str]) -> Counter:
    return Counter(k for k in map(key, lines) if k)


def find_luacheck() -> str | None:
    return os.environ.get("LUACHECK") or shutil.which("luacheck")


def run_luacheck(exe: str) -> list[str]:
    """The findings of one luacheck run over TARGETS. Raises RuntimeError on a crash or a syntax error."""
    run = subprocess.run([exe, *TARGETS, "--no-color", "--codes", "--formatter", "plain"],
                         capture_output=True, text=True, cwd=ROOT)
    lines = [ln for ln in (run.stdout or "").splitlines() if ln.strip()]
    errors = [ln for ln in lines if (m := LINE.match(ln)) and m["code"].startswith("E")]
    if run.returncode > 1 or errors:
        raise RuntimeError(f"luacheck exit {run.returncode}:\n" + "\n".join(errors or lines[:20])
                           + (run.stderr or ""))
    return lines


def load(path: Path = BASELINE) -> Counter:
    base: Counter = Counter()
    for raw in path.read_text("utf-8").splitlines():
        if raw.strip() and not raw.startswith("#"):
            k, n = raw.rsplit(" ", 1)
            base[k] = int(n)
    return base


def dump(counts: Counter) -> str:
    return HEADER + "".join(f"{k} {n}\n" for k, n in sorted(counts.items()))


def compare(base: Counter, now: Counter) -> tuple[list[tuple[str, int, int]], list[tuple[str, int, int]]]:
    """(more than the baseline allows, fewer than it says): each (key, baseline, now)."""
    more = [(k, base.get(k, 0), n) for k, n in sorted(now.items()) if n > base.get(k, 0)]
    fewer = [(k, n, now.get(k, 0)) for k, n in sorted(base.items()) if now.get(k, 0) < n]
    return more, fewer


def report(lines: list[str], base: Counter) -> tuple[int, str]:
    """(exit code, text) for the findings `lines` against `base`."""
    more, fewer = compare(base, count(lines))
    out = []
    if more:
        bad = {k for k, _, _ in more}
        out.append("New luacheck warnings (more than tools/luacheck-baseline.txt allows):")
        out += [f"  {k}: {b} allowed, {n} now" for k, b, n in more]
        out.append("The lines of those kinds (fix the new one; a new global: check CLAUDE.md hard rule 1, then add "
                   "it to read_globals in .luacheckrc):")
        out += ["  " + ln for ln in lines if key(ln) in bad]
    if fewer:
        out.append("Fewer warnings than the baseline says (good): run `python tools/luacheck-baseline.py --update` "
                   "and commit tools/luacheck-baseline.txt so the baseline stays tight:")
        out += [f"  {k}: {b} in the baseline, {n} now" for k, b, n in fewer]
    return (1 if out else 0), "\n".join(out)


def main(argv: list[str]) -> int:
    exe = find_luacheck()
    if not exe:
        print("luacheck not found: set LUACHECK or put luacheck on the PATH", file=sys.stderr)
        return 2
    try:
        lines = run_luacheck(exe)
    except RuntimeError as exc:
        print(exc, file=sys.stderr)
        return 2
    if "--update" in argv:
        counts = count(lines)
        assert all(" " not in k.split(" ", 1)[0] for k in counts), "a path with a space breaks the file format"
        BASELINE.write_bytes(dump(counts).encode("utf-8"))
        print(f"{BASELINE.relative_to(ROOT)}: {sum(counts.values())} warnings in {len(counts)} entries")
        return 0
    code, text = report(lines, load())
    print(text or f"luacheck: {len(lines)} warnings, none new")
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
