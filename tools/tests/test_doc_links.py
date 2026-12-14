"""Every link between the repository's documents resolves (cleanup C5).

Two checks, both against the files git knows (so a file that exists only on one PC does not count):

1. Markdown links `[text](path)` in every tracked `.md` file. Web links and `#anchors` are not checked; text in code
   (fenced blocks and `inline code`) is not a link.
2. File names written as code (`docs/dev/OPEN.md`, `addon/AmazingHub/Core/Compat.lua:12`) in the documents that
   describe today: CLAUDE.md, README.md, STATUS.md, the rules for Claude Code, the hub's feature READMEs and the
   in-game check lists. History (docs/dev/archive/, DECISIONS.md's log, OPEN.md's notes, the cleanup plan) names
   files that are gone on purpose and is not checked.
"""

import re
import subprocess
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[2]


def tracked():
    out = subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, capture_output=True, check=True).stdout
    files = {f for f in out.decode("utf-8").split("\0") if f}
    folders = {str(PurePosixPath(f).parents[i]) for f in files for i in range(len(PurePosixPath(f).parents) - 1)}
    return files, folders


FILES, FOLDERS = tracked()


def exists(path):
    path = path.rstrip("/")
    return path in FILES or path in FOLDERS


def ignored(path):
    """A path git ignores on purpose (secrets, the build folder): named in docs, never committed."""
    return subprocess.run(["git", "check-ignore", "-q", "--no-index", path], cwd=ROOT).returncode == 0


def norm(path):
    parts = []
    for p in PurePosixPath(path).parts:
        if p == "..":
            if not parts:
                return None
            parts.pop()
        elif p != ".":
            parts.append(p)
    return "/".join(parts)


FENCE = re.compile(r"^(```|~~~).*?^\1", re.S | re.M)
INLINE = re.compile(r"`[^`\n]*`")
LINK = re.compile(r"(?<!!)\[[^\]\n]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")


def test_markdown_links_resolve():
    broken = []
    for md in sorted(f for f in FILES if f.endswith(".md")):
        text = (ROOT / md).read_text(encoding="utf-8", errors="replace")
        text = INLINE.sub("", FENCE.sub("", text))
        for m in LINK.finditer(text):
            target = m.group(1)
            if re.match(r"^[a-zA-Z][a-zA-Z+.-]*:", target) or target.startswith("#"):
                continue
            path = target.split("#")[0]
            full = norm(str(PurePosixPath(md).parent / path))
            if full is None or not (exists(full) or ignored(full)):
                broken.append(f"{md}: ({target})")
    assert not broken, "links to missing files:\n" + "\n".join(broken)


CURRENT = ("CLAUDE.md", "README.md", "STATUS.md")
CURRENT_GLOBS = (".claude/rules/*.md", "addon/AmazingHub/Features/*/README.md", "docs/dev/checks/*.md",
                 "docs/dev/compat/README.md")
ROOTS = ("addon", "docs", "tools", "bot", "companion", "shared", ".claude", ".github")
CODE_PATH = re.compile(r"`((?:%s)/[^`\s]+)`" % "|".join(re.escape(r) for r in ROOTS))


def current_docs():
    docs = [f for f in CURRENT if f in FILES]
    for pattern in CURRENT_GLOBS:
        docs += sorted(str(p.relative_to(ROOT)).replace("\\", "/") for p in ROOT.glob(pattern))
    return [d for d in docs if d in FILES]


def test_current_docs_name_existing_files():
    docs = current_docs()
    assert "CLAUDE.md" in docs and any(d.startswith("addon/AmazingHub/Features/") for d in docs)
    missing = []
    for md in docs:
        for n, line in enumerate((ROOT / md).read_text(encoding="utf-8").split("\n"), 1):
            for m in CODE_PATH.finditer(line):
                path = m.group(1).rstrip(".,;:)")
                if any(c in path for c in "<>*…{}$"):          # a pattern, not a file: Features/<Name>/, *.lua
                    continue
                path = re.sub(r":\d+(-\d+)?$", "", path)        # file:line
                if not (exists(path) or ignored(path)):
                    missing.append(f"{md}:{n}: {path}")
    assert not missing, "named files that do not exist:\n" + "\n".join(missing)
