"""The hub checks' results by name, compared with docs/dev/cleanup-baseline.md (docs/dev/archive/cleanup-instructions.md 4).

    python addon/tests/hub_baseline.py           compares; lists every difference, exit 1 if there is one
    python addon/tests/hub_baseline.py --write   writes today's results into the document

test_upstream_checks only fails on a new failure. This also sees a check that starts to pass, one that is skipped or
gone, and one that now fails for another reason.
"""

from __future__ import annotations

import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from test_hub import CHECKS, DEV_ONLY, EXPECTED_FAIL, HUB, ROOT, _luajit  # noqa: E402

DOC = ROOT / "docs" / "dev" / "cleanup-baseline.md"
BLOCK = re.compile(r"(?<=<!-- hub checks -->\n```text\n).*?(?=```\n<!-- /hub checks -->)", re.S)


def run(check: Path, dev: bool = False) -> str:
    """'pass', or what the check said when it failed. Like test_hub._run_lua, which throws that text away."""
    lua = _luajit().LuaRuntime(unpack_returned_tuples=True)
    lua.execute("AmazingHubDevFeatures = true" if dev else "")
    lua.execute("""said = ""; print = function() end; io.write = function() end
        io.stderr = { write = function(_, ...) for _, s in ipairs({ ... }) do said = said .. tostring(s) end end }
        os.exit = function(code) error("__EXIT__" .. tostring(code), 0) end""")
    lua.globals().ADDON = HUB.as_posix()
    try:
        lua.execute(f"dofile([[{check.as_posix()}]])")
        return "pass"
    except Exception as e:  # lupa.LuaError
        if "__EXIT__0" in str(e) or "__EXIT__true" in str(e):
            return "pass"
        return ((lua.globals().said or str(e)).strip().splitlines() or ["?"])[0][:160]


def results() -> list[str]:
    os.chdir(CHECKS.parent)  # short chunk names (hub-checks/x.lua:12) in what a check says
    out = []
    for check in sorted(Path(CHECKS.name).glob("*.lua")):
        source, name = check.read_bytes().replace(b"hub-checks", b""), check.name  # the folder's name is no sign
        if b"checks" not in source and b"check(" not in source:
            out.append(f"not a check    {name}")
            continue
        got = run(check)
        if name in DEV_ONLY:
            dev = run(check, dev=True)
            out.append(f"dev only       {name}  without: {got} | with: {dev}")
        elif got == "pass":
            out.append(f"pass           {name}{'  (listed in EXPECTED_FAIL)' if name in EXPECTED_FAIL else ''}")
        else:
            out.append(f"{'expected fail ' if name in EXPECTED_FAIL else 'UNEXPECTED FAIL'} {name}  {got}")
    return sorted(out)


def main() -> int:
    doc, now = DOC.read_text("utf-8"), results()
    if not BLOCK.search(doc):
        print(f"no block of hub checks in {DOC.relative_to(ROOT).as_posix()}", file=sys.stderr)
        return 1
    if "--write" in sys.argv:
        new = BLOCK.sub(lambda _: "\n".join(now) + "\n", doc)
        DOC.write_text(new, "utf-8", newline="\n")
        print(f"{len(now)} results written to {DOC.relative_to(ROOT).as_posix()}")
        return 0
    before = {line for line in BLOCK.search(doc).group(0).splitlines() if line.strip()}
    differs = before ^ set(now)
    for line in sorted(differs, key=lambda x: (x[15:], x in now)):  # by the check's name, the old line first
        print("now:   " if line in now else "before:", line)
    print("DIFFERENT from the baseline" if differs else "same as the baseline")
    return 1 if differs else 0


if __name__ == "__main__":
    sys.exit(main())
