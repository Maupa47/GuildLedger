"""After an in-game lab round (docs/dev/archive/compat-instructions.md 10 and 11): read what the round left on disk and
write one report per run to docs/dev/compat/compat-runs/<date>-<set>.md.

Reads, for the admin's account: AmazingHubDev.lua (the lab's runs, AmazingHubDevDB.lab), AmazingHub.lua (the hub's
error records), GuildLedger.lua (GuildLedger's), BugGrabber.lua (every error BugSack showed) and Logs/taint.log
when present. Never writes there. Character names, GUIDs and chat text are stripped before anything is written
(CLAUDE.md rule 7): error lines keep their first line with quoted text blanked.

    python tools/compat-collect.py                 # finds the SavedVariables folder by itself
    python tools/compat-collect.py --sv "<...>/WTF/Account/<ACCOUNT>/SavedVariables"
    python tools/compat-collect.py --all           # write every run again, not only new ones

Standard library only; reuses companion/guildledger/svparse.py and detect.py.
"""

from __future__ import annotations

import argparse
import datetime as dt
import re
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "companion"))
from guildledger import detect  # noqa: E402
from guildledger.svparse import as_dict, as_list, parse_file  # noqa: E402

OUT = ROOT / "docs" / "dev" / "compat" / "compat-runs"
OURS = ("AmazingHub", "GuildLedger")
GUID = re.compile(r"(Player|Creature|Pet|GameObject|Vehicle|Item)-[0-9A-Fa-f-]+")
QUOTED = re.compile(r"\"[^\"]*\"")


def clean(text: Any, limit: int = 240) -> str:
    """One line, safe to commit: first line, quoted text blanked, GUIDs dropped, no local paths."""
    s = str(text or "").splitlines()[0] if text else ""
    s = QUOTED.sub('"…"', s)
    s = GUID.sub(r"\1-…", s)
    s = re.sub(r"[A-Za-z]:[\\/][^ :]*[\\/](Interface[\\/])", r"\1", s)   # C:\...\Interface\ -> Interface\
    s = s.replace("|", "¦")                                              # keep Markdown tables intact
    return s[:limit]


def find_sv(explicit: str | None) -> Path:
    if explicit:
        return Path(explicit)
    best: tuple[float, Path] | None = None
    for gl in detect.find_sv_files():
        dev = gl.parent / "AmazingHubDev.lua"
        if dev.is_file():
            t = dev.stat().st_mtime
            if best is None or t > best[0]:
                best = (t, gl.parent)
    if best is None:
        sys.exit("No SavedVariables folder with AmazingHubDev.lua found. Was the developer addon on, and did the game "
                 "save (/reload or logout)? Or pass --sv.")
    return best[1]


def load(path: Path, name: str) -> Any:
    if not path.is_file():
        return None
    try:
        return parse_file(str(path)).get(name)
    except Exception as e:  # noqa: BLE001 - a half-written file is reported, not fatal
        print(f"  could not read {path.name}: {e}")
        return None


def taint_lines(sv: Path) -> list[str]:
    """Lines of Logs/taint.log that name our folders."""
    # <flavor>/WTF/Account/<ACCOUNT>/SavedVariables -> <flavor>/Logs/taint.log
    log = sv.parents[3] / "Logs" / "taint.log" if len(sv.parents) > 3 else None
    if not log or not log.is_file():
        return []
    out, seen = [], set()
    for line in log.read_text("utf-8", errors="replace").splitlines():
        if any(o in line for o in OURS):
            c = clean(line, 300)
            if c not in seen:
                seen.add(c)
                out.append(c)
    return out


def describe(rec: dict[str, Any]) -> str:
    kind = rec.get("kind")
    if kind == "blocked":
        return f"blocked action: {clean(rec.get('who'), 60)} tried {clean(rec.get('what'), 80)}"
    if kind == "error":
        return f"error ×{rec.get('n', 1)}: {clean(rec.get('msg'))}"
    if kind == "hub":
        return f"Amazing Hub recorded {rec.get('n', 1)} error(s) (see its records below)"
    if kind == "guildledger":
        return f"GuildLedger recorded {rec.get('n', 1)} error(s) (see its records below)"
    if kind == "stepback":
        return f"{rec.get('n', 1)} feature(s) stepped back (/amazing compat)"
    if kind == "lab":
        return f"the lab's own step failed: {clean(rec.get('msg'))}"
    return clean(str(rec))


def records_between(recs: Any, start: int, end: int, time_key: str) -> list[dict[str, Any]]:
    out = []
    for r in as_list(recs) if isinstance(recs, (list, dict)) else []:
        if isinstance(r, dict) and isinstance(r.get(time_key), (int, float)) and start - 5 <= r[time_key] <= end + 5:
            out.append(r)
    return out


def report(run: dict[str, Any], hub: Any, gl: Any, bugs: Any, taint: list[str]) -> str:
    start = int(run.get("started") or 0)
    end = int(run.get("finished") or run.get("smokeDone") or start + 3600)
    when = dt.datetime.fromtimestamp(start).strftime("%Y-%m-%d %H:%M") if start else "?"
    addons = as_dict(run.get("addons"))
    lines = [f"# Lab run {run.get('set')}: {clean(run.get('label'), 100)}", "",
             f"- When: {when}; build {clean(run.get('build'), 30)}; hub style {clean(run.get('style'), 20)}; "
             f"gamepad mode {'on' if run.get('gamepad') else 'off'}",
             f"- Verdict: **{run.get('verdict') or 'not closed (no /amazing lab done)'}**"]
    if run.get("bisect"):
        lines.append("- Part of a bisect: only " + ", ".join(clean(x, 40) for x in as_list(run.get("chosen"))))
    if run.get("bisectResult") is not None:
        left = as_list(run.get("bisectResult"))
        lines.append("- Bisect result: " + (" + ".join(clean(x, 40) for x in left) if left else "needs the whole set"))
    lines += ["", f"## Addons on ({len(addons)})", "",
              ", ".join(f"{clean(k, 48)} {clean(v, 24)}" for k, v in sorted(addons.items())), ""]

    lines += ["## Smoke run", "", "| Step | What it left |", "|---|---|"]
    for s in as_list(run.get("steps")):
        if not isinstance(s, dict):
            continue
        recs = [describe(r) for r in as_list(s.get("records")) if isinstance(r, dict)]
        lines.append(f"| {clean(s.get('name'), 60)} | {'<br>'.join(recs) if recs else 'nothing'} |")
    manual = [describe(r) for r in as_list(as_dict(run.get("manual")).get("records")) if isinstance(r, dict)]
    lines += ["", "## Manual steps", ""] + ([f"- {m}" for m in manual] or ["- nothing recorded"])

    hub_recs = records_between(as_dict(as_dict(hub).get("compat")).get("errors"), start, end, "last")
    gl_recs = records_between(as_dict(gl).get("errs"), start, end, "last")
    bug_recs = records_between(as_dict(bugs).get("errors"), start, end, "time")
    lines += ["", "## Error records in this run's time", ""]
    if not (hub_recs or gl_recs or bug_recs):
        lines.append("- none")
    for r in hub_recs:
        lines.append(f"- hub `{clean(r.get('sig'), 8)}` {clean(r.get('feature'), 24)} ×{r.get('n', 1)}: {clean(r.get('msg'))}"
                     + (f" (others in the stack: {clean(r.get('foreign'), 100)})" if r.get("foreign") else ""))
    for r in gl_recs:
        lines.append(f"- GuildLedger `{clean(r.get('sig'), 8)}` {clean(r.get('where'), 24)} ×{r.get('n', 1)}: {clean(r.get('msg'))}")
    for r in bug_recs:
        lines.append(f"- BugSack ×{r.get('counter', 1)}: {clean(r.get('message'))}")
        stack = str(r.get("stack") or "")
        first = next((ln for ln in stack.splitlines() if any(o in ln for o in OURS)), None)
        if first:
            lines.append(f"  - our first stack line: {clean(first, 200)}")
    if taint:
        lines += ["", "## taint.log lines naming our folders (whole log, not only this run)", ""]
        lines += [f"- {t}" for t in taint[:40]]
    return "\n".join(lines) + "\n"


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--sv", help="the SavedVariables folder of the admin's account")
    ap.add_argument("--all", action="store_true", help="write every run again")
    ap.add_argument("--out", default=str(OUT), help="where the reports go")
    a = ap.parse_args()
    sv = find_sv(a.sv)
    out = Path(a.out)
    dev = load(sv / "AmazingHubDev.lua", "AmazingHubDevDB")
    runs = as_dict(as_dict(as_dict(dev).get("lab")).get("runs"))
    if not runs:
        sys.exit("The developer addon's file has no lab runs yet (/amazing lab run <set>, then /reload or logout).")
    hub = load(sv / "AmazingHub.lua", "AmazingHubDB")
    gl = load(sv / "GuildLedger.lua", "GuildLedgerDB")
    bugs = load(sv / "BugGrabber.lua", "BugGrabberDB")
    taint = taint_lines(sv)
    out.mkdir(parents=True, exist_ok=True)
    written = 0
    summary = []
    for rid, run in sorted(runs.items(), key=lambda kv: as_dict(kv[1]).get("started") or 0):
        if not isinstance(run, dict):
            continue
        path = out / (re.sub(r"[^A-Za-z0-9_-]", "", str(rid)) + ".md")   # <yyyymmdd-hhmmss>-<set>.md
        summary.append(f"{run.get('set')}: {run.get('verdict') or 'open'}")
        if path.exists() and not a.all:
            continue
        path.write_text(report(run, hub, gl, bugs, taint), "utf-8", newline="\n")
        written += 1
    print(f"{len(runs)} runs, {written} report(s) written to {out.relative_to(ROOT) if out.is_relative_to(ROOT) else out}")
    for s in summary:
        print("  " + s)


if __name__ == "__main__":
    main()
