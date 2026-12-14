"""Where the pack touches what other addons also touch (docs/dev/archive/compat-instructions.md, phases K0 to K2).

    python tools/compat-scan.py --self              writes docs/dev/compat/COMPAT_SURFACE.md (our own surface, K1)
    python tools/compat-scan.py --self --check      exit 1 when sections 2 to 6 of that file are out of date
    python tools/compat-scan.py --manifest DIR      writes docs/dev/compat/COMPAT_CORPUS.md for a snapshot (K0)
    python tools/compat-scan.py --corpus DIR        scans a snapshot and crosses it with our surface (K2,
                                                    tools/compat_corpus.py; part 2 of docs/dev/compat/COMPAT_REPORT.md)

Regular expressions over comment-stripped Lua, standard library only. Where a pattern is ambiguous the line goes
under "unsure" instead of being guessed. The precise list of globals (every read and write, inside functions too)
comes from the compiled code: addon/tests/test_compat.py.
"""

from __future__ import annotations

import argparse
import re
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ADDONS = {"GuildLedger": ROOT / "addon" / "GuildLedger", "AmazingHub": ROOT / "addon" / "AmazingHub"}
SURFACE = ROOT / "docs" / "dev" / "compat" / "COMPAT_SURFACE.md"
CORPUS = ROOT / "docs" / "dev" / "compat" / "COMPAT_CORPUS.md"
OWN_PREFIXES = ("AmazingHub", "AmzHub", "GuildLedger", "AMAZINGHUB", "GUILDLEDGER", "BINDING_HEADER_AMAZINGHUB",
                "BINDING_NAME_AMAZINGHUB")
# Blizzard frames another addon may also script: a SetScript or HookScript on one of these is listed as a hook.
HOOKABLE = ("GameTooltip", "ItemRefTooltip", "WorldMapFrame", "Minimap", "GuildFrame", "CommunitiesFrame",
            "GuildBankFrame", "DEFAULT_CHAT_FRAME", "ChatFrame1", "ChatFrame1EditBox", "UIParent", "TradeFrame",
            "MailFrame", "SendMailFrame", "MerchantFrame", "BankFrame", "CharacterFrame", "FriendsFrame")
BLIZZARD_FRAMES = ["UISpecialFrames", "UIDropDownMenuTemplate", "UIDropDownMenu_", "ShowUIPanel", "HideUIPanel",
                   "WorldMapFrame", "Minimap", "GuildFrame", "CommunitiesFrame", "GuildBankFrame", "ChatFrame",
                   "DEFAULT_CHAT_FRAME", "GameTooltip", "ItemRefTooltip", "MenuUtil", "ToggleWorldMap"]


# ---------------------------------------------------------------- reading Lua
def strip(src: str) -> tuple[str, str]:
    """(code, blank): `code` is the source with comments replaced by spaces; `blank` also has the contents of every
    string blanked. Both keep every newline, so line numbers stay."""
    code, blank = [], []
    i, n = 0, len(src)

    def long_level(at: int) -> int:
        m = re.match(r"\[(=*)\[", src[at:at + 64])
        return len(m.group(1)) if m else -1

    while i < n:
        c = src[i]
        if src.startswith("--", i):
            lvl = long_level(i + 2)
            if lvl >= 0:
                end = src.find("]" + "=" * lvl + "]", i)
                end = n if end < 0 else end + lvl + 2
            else:
                end = src.find("\n", i)
                end = n if end < 0 else end
            gap = re.sub(r"[^\n]", " ", src[i:end])
            code.append(gap)
            blank.append(gap)
            i = end
        elif c in "\"'":
            j = i + 1
            while j < n and src[j] != c and src[j] != "\n":
                j += 2 if src[j] == "\\" else 1
            j = min(j + 1, n)
            code.append(src[i:j])
            blank.append(c + " " * max(0, j - i - 2) + c)
            i = j
        elif c == "[" and long_level(i) >= 0:
            lvl = long_level(i)
            end = src.find("]" + "=" * lvl + "]", i)
            end = n if end < 0 else end + lvl + 2
            code.append(src[i:end])
            blank.append(re.sub(r"[^\n]", " ", src[i:end]))
            i = end
        else:
            code.append(c)
            blank.append(c)
            i += 1
    return "".join(code), "".join(blank)


def forever_toc(folder: Path) -> Path | None:
    """The TOC WoW: Forever loads: a game-specific one first (`_Camelot`, `_Forever`; Camelot is Blizzard's
    name for Forever), then one that lists Interface 16001, then the plain one."""
    tocs = sorted(folder.glob("*.toc"))
    for t in tocs:
        if re.search(r"[-_](Camelot|Forever)$", t.stem, re.I):
            return t
    for t in tocs:
        if re.search(r"^##\s*Interface:.*\b16001\b", t.read_text("utf-8", errors="replace"), re.M):
            return t
    return next((t for t in tocs if t.stem.lower() == folder.name.lower()), tocs[0] if tocs else None)


def toc_files(folder: Path) -> tuple[dict, list[Path]]:
    """The TOC's ## fields and its files in load order, XML includes followed."""
    toc = forever_toc(folder)
    fields, files = {}, []
    if not toc:
        return fields, files

    def add(path: Path):
        if not path.is_file() or path in files:
            return
        if path.suffix.lower() == ".xml":
            xml = path.read_text("utf-8", errors="replace")
            xml = re.sub(r"<!--.*?-->", "", xml, flags=re.S)
            files.append(path)
            for m in re.finditer(r"<(?:Include|Script)\s+file\s*=\s*\"([^\"]+)\"", xml):
                add((path.parent / m.group(1).replace("\\", "/")).resolve())
        else:
            files.append(path)

    for line in toc.read_text("utf-8", errors="replace").splitlines():
        line = line.strip()
        m = re.match(r"##\s*([^:]+):\s*(.*)", line)
        if m:
            fields[m.group(1).strip()] = m.group(2).strip()
        elif line and not line.startswith("#"):
            add((folder / line.replace("\\", "/")).resolve())
    return fields, files


class Facts:
    def __init__(self):
        self.globals = set()          # (name, how)
        self.frames = set()           # name (a literal prefix ends in "…")
        self.templates = set()
        self.libs = set()             # (name, minor, scope)
        self.prefixes = set()
        self.channels = set()
        self.hooks = set()            # (kind, target)
        self.blizzard = defaultdict(list)   # frame/table -> [file:line]
        self.entries = []             # (file:line, kind, guarded)
        self.unsure = []


GUARD_RX = re.compile(r"SafeCall|xpcall|pcall|Guard\(|ns\.Safe|ns\.On\b|Coalesce")
ENTRY_RX = [
    ("event script", re.compile(r":SetScript\(\s*\"OnEvent\"")),
    ("frame script", re.compile(r":(?:SetScript|HookScript)\(\s*\"On(?!Event)\w+\"")),
    ("timer", re.compile(r"C_Timer\.(?:After|NewTicker|NewTimer)\(|Compat\.(?:After|NewTicker)\(")),
    ("hook body", re.compile(r"hooksecurefunc\(")),
    ("slash", re.compile(r"SlashCmdList\[[^\]]+\]\s*=")),
    ("chat filter", re.compile(r"AddMessageEventFilter\(")),
]


def scan_file(path: Path, rel: str, facts: Facts, lib: bool):
    src = path.read_text("utf-8", errors="replace")
    if path.suffix.lower() == ".xml":
        for m in re.finditer(r"<(?!Binding\b)\w+\s[^>]*\bname\s*=\s*\"([^\"]+)\"", src):
            facts.frames.add(m.group(1).replace("$parent", "…"))
        for m in re.finditer(r"\binherits\s*=\s*\"([^\"]+)\"", src):
            for t in m.group(1).split(","):
                facts.templates.add(t.strip())
        for m in re.finditer(r"<Binding\s+name\s*=\s*\"([^\"]+)\"", src):
            facts.globals.add((m.group(1), "binding (Bindings.xml)"))
        return
    code, blank = strip(src)
    lines, blines = code.split("\n"), blank.split("\n")
    locals_seen = set()
    consts = {}   # local NAME = "literal" (also `local A, B = "x", 2`), to resolve names given by a constant
    for m in re.finditer(r"local\s+([A-Za-z_][\w,\s]*?)\s*=\s*([^\n]+)", code):
        names = [x.strip() for x in m.group(1).split(",")]
        vals = re.findall(r"\"([^\"]*)\"|(\d+)", m.group(2))
        for name, (sv, nv) in zip(names, vals):
            consts.setdefault(name, sv or nv)
    depth = 0
    for no, (line, bl) in enumerate(zip(lines, blines), 1):
        where = f"{rel}:{no}"
        for m in re.finditer(r"\blocal\s+function\s+([A-Za-z_]\w*)|\blocal\s+([A-Za-z_][\w,\s]*?)(?:=|$)", bl):
            names = m.group(1) or m.group(2)
            for name in re.split(r"[,\s]+", names.strip()):
                if name:
                    locals_seen.add(name)
        at_top = depth == 0
        depth += bl.count("{") - bl.count("}")
        if lib:
            pass
        else:
            m = re.match(r"function\s+([A-Za-z_]\w*)\s*\(", bl)
            if m and m.group(1) not in locals_seen:
                facts.globals.add((m.group(1), "function"))
            m = re.match(r"([A-Za-z_]\w*)\s*=[^=]", bl)
            if m and at_top and m.group(1) not in locals_seen:
                facts.globals.add((m.group(1), "assignment"))
            for m in re.finditer(r"_G\.([A-Za-z_]\w*)\s*=[^=]|_G\[\s*\"(\w+)\"\s*\]\s*=[^=]|setglobal\(\s*\"(\w+)\"", line):
                facts.globals.add((m.group(1) or m.group(2) or m.group(3), "_G"))
            for m in re.finditer(r"_G\[[^\"\]]+\]\s*=[^=]", bl):
                facts.unsure.append(f"{where}: a global written under a computed name")
        for m in re.finditer(r"(?<![.\w])(SLASH_\w+)\s*=\s*\"([^\"]+)\"", line):
            facts.globals.add((m.group(1), f"slash {m.group(2)}"))
        for m in re.finditer(r"SlashCmdList\[\s*\"(\w+)\"\s*\]\s*=", line):
            facts.globals.add((f"SlashCmdList.{m.group(1)}", "slash handler"))
        for m in re.finditer(r"(?<![.\w])(BINDING_\w+)\s*=", line):
            facts.globals.add((m.group(1), "binding text"))
        for m in re.finditer(r":Create(?:Panel|DarkPanel|ScrollFrame)\(\s*[^,()]+,\s*(\"\w+\"|[A-Z_]{2,}\b)", line):
            name = m.group(1).strip("\"")
            name = consts.get(name, name) if not m.group(1).startswith("\"") else name
            if re.match(r"[A-Za-z]\w*$", name):
                facts.frames.add(name)
        for m in re.finditer(r"CreateFrame\(\s*\"(\w+)\"\s*,\s*(\"[^\"]*\"(?:\s*\.\.)?|nil|[A-Za-z_][\w.]*)?"
                             r"(?:\s*[^,()]*)?(?:,\s*[^,()]+(?:\([^()]*\))?)?(?:,\s*\"([^\"]+)\")?", line):
            name, template = m.group(2), m.group(3)
            if name and name.startswith("\""):
                facts.frames.add(name.strip("\" .") + ("…" if name.endswith("..") else ""))
            elif name and name in consts and consts[name]:
                facts.frames.add(consts[name])
            elif name and name != "nil":
                facts.unsure.append(f"{where}: a frame named by `{name}`")
            if template:
                for t in template.split(","):
                    facts.templates.add(t.strip())
        for m in re.finditer(r"NewLibrary\(\s*(\"[^\"]+\"|[A-Za-z_]\w*)\s*,\s*(\d+|[A-Za-z_]\w*)", line):
            major = m.group(1).strip("\"") if m.group(1).startswith("\"") else consts.get(m.group(1), "")
            minor = m.group(2) if m.group(2).isdigit() else consts.get(m.group(2), "?")
            if major and not (major == "major" or "LibStub.lua" in rel and major != "LibStub"):
                facts.libs.add((major, minor, "private" if major.startswith(("AmazingHub", "AmzHub")) else "shared"))
        m = re.search(r"LIBSTUB_MAJOR,\s*LIBSTUB_MINOR\s*=\s*\"(\w+)\",\s*(\d+)", line)
        if m:
            facts.libs.add((m.group(1), m.group(2), "shared (global)"))
        m = re.search(r"local\s+CTL_VERSION\s*=\s*(\d+)", line)
        if m:
            facts.libs.add(("ChatThrottleLib", m.group(1), "shared (global)"))
        for m in re.finditer(r"RegisterAddonMessagePrefix\(\s*\"([^\"]+)\"", line):
            facts.prefixes.add(m.group(1))
        for m in re.finditer(r"\b\w*PREFIX\w*\s*=\s*\"([A-Za-z0-9_-]{1,16})\"", line):
            facts.prefixes.add(m.group(1))
        for m in re.finditer(r"SendAddonMessage(?:Logged)?\([^)]*?\"(GUILD|RAID|PARTY|WHISPER|CHANNEL|OFFICER|INSTANCE_CHAT)\"", line):
            facts.channels.add(m.group(1))
        for m in re.finditer(r"hooksecurefunc\(\s*\"(\w+)\"", line):
            facts.hooks.add(("hooksecurefunc", m.group(1)))
        for m in re.finditer(r"hooksecurefunc\(\s*([A-Za-z_][\w.]*)\s*,\s*\"(\w+)\"", line):
            facts.hooks.add(("hooksecurefunc", f"{m.group(1).removeprefix('_G.')}.{m.group(2)}"))
        for m in re.finditer(r"AddMessageEventFilter\(\s*\"(\w+)\"", line):
            facts.hooks.add(("chat filter", m.group(1)))
        for m in re.finditer(r"AddMessageEventFilter\(\s*([a-z]\w*)", line):
            facts.hooks.add(("chat filter", f"events in a variable ({m.group(1)})"))
        for m in re.finditer(r"(?<![\w.])(" + "|".join(HOOKABLE) + r")\s*:\s*(HookScript|SetScript)\(\s*\"(\w+)\"", line):
            facts.hooks.add((m.group(2), f"{m.group(1)}.{m.group(3)}"))
        for key in BLIZZARD_FRAMES:
            if re.search(r"(?<![\w.])" + re.escape(key) + (r"\w*" if key.endswith("_") else r"\b"), bl if key[0].isupper() else line):
                facts.blizzard[key].append(where)
        if not lib:
            for kind, rx in ENTRY_RX:
                if rx.search(line):
                    window = " ".join(lines[no - 1:no + 2])
                    facts.entries.append((where, kind, bool(GUARD_RX.search(window))))


def scan(name: str, folder: Path) -> tuple[dict, list[Path], Facts]:
    fields, files = toc_files(folder)
    facts = Facts()
    for f in files:
        rel = f"{name}/{f.relative_to(folder).as_posix()}"
        scan_file(f, rel, facts, lib="/Libs/" in rel)
    bindings = folder / "Bindings.xml"   # the client reads it by name, not through the TOC
    if bindings.is_file():
        scan_file(bindings, f"{name}/Bindings.xml", facts, lib=False)
    for key in ("SavedVariables", "SavedVariablesPerCharacter"):
        for sv in filter(None, (x.strip() for x in fields.get(key, "").split(","))):
            facts.globals.add((sv, key))
    # one line per global: a slash or binding text says more than "assignment"
    named = {g for g, how in facts.globals if how != "assignment"}
    facts.globals = {(g, how) for g, how in facts.globals if how != "assignment" or g not in named}
    return fields, files, facts


# ---------------------------------------------------------------- our surface
def surface_sections(results) -> dict[int, list[str]]:
    out = defaultdict(list)
    for name, (fields, files, f) in results.items():
        out[1].append(f"### {name}\n")
        for key in ("Interface", "Version", "SavedVariables", "SavedVariablesPerCharacter", "Dependencies",
                    "RequiredDeps", "OptionalDeps", "LoadOnDemand"):
            if key in fields:
                out[1].append(f"- {key}: `{fields[key]}`")
        out[1].append(f"- files loaded: {len(files)} ({sum(1 for x in files if x.suffix == '.xml')} XML)\n")
        own = sorted({g for g in f.globals if not g[0].startswith("SlashCmdList")})
        out[2].append(f"### {name}\n")
        out[2] += [f"- `{g}` ({how})" for g, how in own] + [""]
        out[3].append(f"### {name}\n")
        out[3].append("Named frames (`…` = a name built at run time from this start):\n")
        out[3] += [f"- `{x}`" for x in sorted(f.frames)]
        out[3].append("\nTemplates inherited:\n")
        out[3] += [f"- `{x}`" for x in sorted(f.templates)] + [""]
        out[4].append(f"### {name}\n")
        out[4] += [f"- `{lib}` minor {minor}, {scope}" for lib, minor, scope in sorted(f.libs)] or ["- none"]
        out[4].append("")
        out[5].append(f"### {name}\n")
        out[5] += [f"- prefix `{p}`" for p in sorted(f.prefixes)]
        out[5] += [f"- sends on `{c}`" for c in sorted(f.channels)] + [""]
        out[6].append(f"### {name}\n")
        out[6] += [f"- {kind}: `{target}`" for kind, target in sorted(f.hooks)] or ["- none"]
        out[6].append("")
        out[7].append(f"### {name}\n")
        for key in sorted(f.blizzard):
            places = f.blizzard[key]
            out[7].append(f"- `{key}`: {len(places)} place(s): " + ", ".join(places[:8]) + (" …" if len(places) > 8 else ""))
        out[7].append("")
        out[8].append(f"### {name}\n")
        by = defaultdict(lambda: [0, 0])
        for where, kind, guarded in f.entries:
            by[kind][0 if guarded else 1] += 1
        out[8].append("| kind | guarded on the line | not visibly guarded |\n|---|---|---|")
        out[8] += [f"| {k} | {g} | {u} |" for k, (g, u) in sorted(by.items())]
        out[8].append("\nNot visibly guarded (a central dispatcher may still guard them; K3 decides):\n")
        out[8] += [f"- {where} ({kind})" for where, kind, guarded in f.entries if not guarded]
        if f.unsure:
            out[8].append("\nUnsure:\n")
            out[8] += [f"- {u}" for u in f.unsure]
        out[8].append("")
    return out


TITLES = {1: "TOC facts", 2: "Globals written", 3: "Frames and templates", 4: "Libraries",
          5: "Addon-message prefixes and channels", 6: "Hooks and chat filters",
          7: "Blizzard frames and tables we touch", 8: "Entry points (the K3 work list)"}
SNAPSHOT = (2, 3, 4, 5, 6)


def render(sections) -> str:
    head = ("# Our compatibility surface\n\nGENERATED by `python tools/compat-scan.py --self` from `addon/GuildLedger` and\n"
            "`addon/AmazingHub`. Sections 2 to 6 are checked by `addon/tests/test_compat.py`:\n"
            "regenerate this file when they change on purpose. Sections 7 and 8 carry line numbers and are not checked.\n"
            "The exact global reads and writes come from the compiled code (`test_compat.py`).\n")
    body = []
    for k in sorted(TITLES):
        body.append(f"\n## {k}. {TITLES[k]}\n\n" + "\n".join(sections.get(k, [])).rstrip() + "\n")
    return head + "".join(body)


def checked_part(text: str) -> str:
    parts = re.split(r"\n## (\d)\. ", text)
    keep = []
    for i in range(1, len(parts) - 1, 2):
        if int(parts[i]) in SNAPSHOT:
            keep.append(parts[i] + parts[i + 1])
    return "\n".join(keep)


def run_self(check: bool) -> int:
    results = {name: scan(name, folder) for name, folder in ADDONS.items()}
    text = render(surface_sections(results))
    if check:
        old = SURFACE.read_text("utf-8") if SURFACE.is_file() else ""
        if checked_part(old) != checked_part(text):
            print("docs/dev/compat/COMPAT_SURFACE.md is out of date: run python tools/compat-scan.py --self", file=sys.stderr)
            return 1
        return 0
    SURFACE.write_text(text, "utf-8", newline="\n")
    print(f"wrote {SURFACE.relative_to(ROOT)}")
    return 0


# ---------------------------------------------------------------- the corpus manifest (K0)
def run_manifest(snapshot: Path) -> int:
    rows = []
    for folder in sorted(p for p in snapshot.iterdir() if p.is_dir()):
        toc = forever_toc(folder)
        if not toc:
            rows.append((folder.name, "", "", "", "", "no TOC"))
            continue
        fields = {}
        for line in toc.read_text("utf-8", errors="replace").splitlines():
            m = re.match(r"##\s*([^:]+):\s*(.*)", line.strip())
            if m:
                fields.setdefault(m.group(1).strip(), m.group(2).strip())
        title = re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", fields.get("Title", ""))
        interface = fields.get("Interface", "")
        built = "yes" if "16001" in interface else "**no**"
        built += "" if toc.stem == folder.name else f" (`{toc.name}`)"
        project = fields.get("X-Curse-Project-ID") or fields.get("X-Wago-ID") or fields.get("Group") or \
            fields.get("RequiredDeps") or fields.get("Dependencies") or ""
        rows.append((folder.name, title, fields.get("Version", ""), interface, fields.get("Author", ""),
                     f"16001: {built}; licence: {fields.get('X-License', '?')}; project/deps: {project}"))
    try:
        shown = snapshot.resolve().relative_to(ROOT).as_posix()   # never a local path in the public repo
    except ValueError:
        shown = f"<snapshot>/{snapshot.name}"
    lines = [f"# Corpus of other addons\n\nGENERATED by `python tools/compat-scan.py --manifest {shown}`."
             f" Snapshot `{snapshot.name}`, {len(rows)} folders. The code itself stays in `vendor-ref/` (git-ignored).\n",
             "| Folder | Title | Version | Interface | Author | Notes |", "|---|---|---|---|---|---|"]
    lines += ["| " + " | ".join(c.replace("|", "/") for c in r) + " |" for r in rows]
    CORPUS.write_text("\n".join(lines) + "\n", "utf-8", newline="\n")
    print(f"wrote {CORPUS.relative_to(ROOT)}: {len(rows)} folders")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--self", action="store_true", dest="own")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--manifest", type=Path)
    ap.add_argument("--corpus", type=Path)
    a = ap.parse_args()
    if a.corpus:
        sys.path.insert(0, str(Path(__file__).parent))
        import compat_corpus
        return compat_corpus.run(a.corpus.resolve(), ROOT)
    if a.manifest:
        return run_manifest(a.manifest)
    if a.own:
        return run_self(a.check)
    ap.print_help()
    return 2


if __name__ == "__main__":
    sys.exit(main())
