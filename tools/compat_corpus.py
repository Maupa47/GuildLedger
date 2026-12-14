"""K2 of docs/dev/archive/compat-instructions.md: scan the other addons' code (vendor-ref/addons/<date>) and cross it with ours.

Run through `python tools/compat-scan.py --corpus vendor-ref/addons/<date>`. Standard library only. Whole-file regular
expressions over comment-stripped Lua (fast enough for hundreds of addons); data files over DATA_LIMIT are skipped and
counted. Writes the raw facts as JSON under vendor-ref/ (never committed) and docs/dev/compat/COMPAT_REPORT.md part 2.
"""

from __future__ import annotations

import bisect
import json
import re
import time
from collections import defaultdict
from pathlib import Path

DATA_LIMIT = 768 * 1024   # a Lua file bigger than this is data (quest or item databases, locales of a big suite)

TOKEN = re.compile(r"--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[.*?\]\2\]|\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*'", re.S)


def strip_fast(src: str) -> tuple[str, str]:
    """(code, blank) as compat-scan.strip: comments to spaces; `blank` also blanks string contents. Newlines kept."""
    code, blank, last = [], [], 0
    for m in TOKEN.finditer(src):
        code.append(src[last:m.start()])
        blank.append(src[last:m.start()])
        t = m.group(0)
        if t.startswith("--"):
            gap = re.sub(r"[^\n]", " ", t)
            code.append(gap)
            blank.append(gap)
        else:
            code.append(t)
            blank.append(t[0] + re.sub(r"[^\n]", " ", t[1:-1]) + t[-1] if len(t) > 1 else t)
        last = m.end()
    code.append(src[last:])
    blank.append(src[last:])
    return "".join(code), "".join(blank)


# Blizzard functions we hook (COMPAT_SURFACE 6) and a few we call that an addon could replace.
OUR_HOOKS = ["ToggleGuildFrame", "HandleModifiedItemClick", "SetItemRef", "ChatEdit_InsertLink", "ChatEdit_ParseText",
             "FCF_OpenTemporaryWindow", "ContainerFrameItemButton_OnModifiedClick", "SendMail", "SendChatMessage",
             "ToggleWorldMap", "ShowUIPanel", "HideUIPanel", "ChatFrame_OpenChat", "ChatFrame_AddMessageEventFilter",
             "ToggleCommunitiesFrame", "ToggleGuildFrame", "GuildFrame_Toggle", "OpenWorldMap"]
# Frames we attach to (guide 3 D) and what an addon can do to them.
OUR_FRAMES = ["WorldMapFrame", "Minimap", "GuildFrame", "CommunitiesFrame", "GuildBankFrame", "DEFAULT_CHAT_FRAME",
              "ChatFrame1", "GameTooltip", "ItemRefTooltip", "MinimapCluster", "GuildMicroButton"]
RESHAPE = r"Hide|SetParent|SetScale|SetSize|SetWidth|SetHeight|ClearAllPoints|UnregisterAllEvents|SetScript|SetAlpha|SetFrameStrata"
OUR_EVENTS = ["CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_WHISPER", "CHAT_MSG_CHANNEL", "CHAT_MSG_SYSTEM"]
GUILD_WORDS = re.compile(r"guild|roster|gms|recruit", re.I)

RX = {
    "replace": re.compile(r"(?m)^[ \t]*(?:_G\.)?(" + "|".join(OUR_HOOKS) + r")\s*=[^=]|^[ \t]*function\s+(" + "|".join(OUR_HOOKS) + r")\s*\("),
    "replace_g": re.compile(r"_G\[\s*\"(" + "|".join(OUR_HOOKS) + r")\"\s*\]\s*=[^=]"),
    "hook": re.compile(r"hooksecurefunc\(\s*\"(" + "|".join(OUR_HOOKS) + r")\""),
    "reshape": re.compile(r"(?<![\w.])(" + "|".join(OUR_FRAMES) + r")\s*:\s*(" + RESHAPE + r")\("),
    "reshape_show": re.compile(r"(?<![\w.])(" + "|".join(OUR_FRAMES) + r")\.(Show|SetPoint)\s*=[^=]"),
    "filter": re.compile(r"AddMessageEventFilter\(\s*\"(" + "|".join(OUR_EVENTS) + r")\""),
    "binding": re.compile(r"\b(SetOverrideBinding\w*|SetBinding\w*)\s*\(([^)\n]{0,120})"),
    "guildkey": re.compile(r"TOGGLEGUILDTAB|TOGGLESOCIAL|\"J\""),
    "font": re.compile(r"\b(GameFont\w+|SystemFont\w+|STANDARD_TEXT_FONT)\s*(?::\s*SetFont\(|=[^=])"),
    "ldb": re.compile(r"NewDataObject\(|LibStub\(\s*\"LibDataBroker-1\.1\""),
    "dbicon": re.compile(r"LibStub\(\s*\"LibDBIcon-1\.0\""),
    "mappins": re.compile(r"HereBeDragons-Pins|AddWorldMapIconMap|WorldMapFrame:AddDataProvider|:AddDataProvider\("),
    "newlib": re.compile(r"NewLibrary\(\s*(\"[^\"]+\"|[A-Za-z_]\w*)\s*,\s*(\d+|[A-Za-z_]\w*)"),
    "const": re.compile(r"local\s+([A-Za-z_][\w,\s]*?)\s*=\s*([^\n]+)"),
    "slash": re.compile(r"(?<![.\w])SLASH_\w+\s*=\s*\"([^\"]+)\""),
    "prefix": re.compile(r"RegisterAddonMessagePrefix\(\s*\"([^\"]+)\""),
    "frame": re.compile(r"CreateFrame\(\s*\"\w+\"\s*,\s*\"(\w+)\""),
    "gsetfn": re.compile(r"(?m)^function\s+([A-Za-z_]\w*)\s*\("),
    "gset": re.compile(r"(?m)^([A-Za-z_]\w*)\s*=[^=]"),
    "gamepad": re.compile(r"UIDropDownMenu_Initialize|MenuUtil\.Create|ShowUIPanel\(|HideUIPanel\(|UISpecialFrames"),
    "roster": re.compile(r"C_GuildInfo\.GuildRoster\(|\bGuildRoster\(\)"),
}


def line_of(starts: list[int], pos: int) -> int:
    return bisect.bisect_right(starts, pos)


def forever_toc(folder: Path):
    tocs = sorted(folder.glob("*.toc"))
    for t in tocs:
        if re.search(r"[-_](Camelot|Forever)$", t.stem, re.I):
            return t
    for t in tocs:
        if re.search(r"^##\s*Interface:.*\b16001\b", t.read_text("utf-8", errors="replace"), re.M):
            return t
    return next((t for t in tocs if t.stem.lower() == folder.name.lower()), tocs[0] if tocs else None)


def toc_info(folder: Path):
    toc = forever_toc(folder)
    fields, files = {}, []
    if not toc:
        return fields, files

    def add(path: Path, depth=0):
        if depth > 8 or not path.is_file() or path in files:
            return
        files.append(path)
        if path.suffix.lower() == ".xml":
            xml = re.sub(r"<!--.*?-->", "", path.read_text("utf-8", errors="replace"), flags=re.S)
            for m in re.finditer(r"<(?:Include|Script)\s+file\s*=\s*\"([^\"]+)\"", xml):
                add(path.parent / m.group(1).replace("\\", "/"), depth + 1)

    for line in toc.read_text("utf-8", errors="replace").splitlines():
        line = line.strip()
        m = re.match(r"##\s*([^:]+):\s*(.*)", line)
        if m:
            fields.setdefault(m.group(1).strip(), m.group(2).strip())
        elif line and not line.startswith("#"):
            line = re.sub(r"\[[^\]]*\]", "", line)   # [Family] style variables in file names
            add(folder / line.replace("\\", "/"))
    return fields, files


def scan_addon(folder: Path) -> dict:
    fields, files = toc_info(folder)
    out = defaultdict(list)
    out["title"] = re.sub(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t", "", fields.get("Title", folder.name)).strip()
    out["version"] = fields.get("Version", "")
    out["deps"] = [d.strip() for d in re.split(r"[,\s]+", fields.get("RequiredDeps", "") + "," + fields.get("Dependencies", "")) if d.strip()]
    out["savedvars"] = [v.strip() for k in ("SavedVariables", "SavedVariablesPerCharacter") for v in fields.get(k, "").split(",") if v.strip()]
    out["skipped"] = 0
    for f in files:
        rel = f"{folder.name}/{f.relative_to(folder).as_posix()}"
        if f.suffix.lower() == ".xml":
            xml = f.read_text("utf-8", errors="replace")
            for m in re.finditer(r"<(?!Binding\b)\w+\s[^>]*\bname\s*=\s*\"([A-Za-z]\w+)\"", xml):
                out["frames"].append(m.group(1))
            continue
        try:
            if f.stat().st_size > DATA_LIMIT:
                out["skipped"] += 1
                continue
            src = f.read_text("utf-8", errors="replace")
        except OSError:
            continue
        code, blank = strip_fast(src)
        starts = [m.end() for m in re.finditer(r"\n", code)]
        lib = "/libs/" in rel.lower() or "/lib/" in rel.lower() or "/libraries/" in rel.lower()

        def at(m):
            return f"{rel}:{line_of(starts, m.start()) + 1}"

        consts = {}
        for m in RX["const"].finditer(code):
            names = [x.strip() for x in m.group(1).split(",")]
            vals = re.findall(r"\"([^\"]*)\"|(\d+)", m.group(2))
            for name, (sv, nv) in zip(names, vals):
                consts.setdefault(name, sv or nv)
        # A real replacement is a statement: not a library putting back the original while it upgrades itself
        # (ChatThrottleLib does that with SendChatMessage), and not a field in a table (a sandbox's list of blocked
        # functions writes `SendMail = true,`).
        if not lib and "chatthrottlelib" not in rel.lower():
            for key in ("replace", "replace_g"):
                for m in RX[key].finditer(blank if key == "replace" else code):
                    head = blank[:m.start()]
                    if head.count("{") - head.count("}") > 0:
                        continue
                    out["replaces"].append((next(g for g in m.groups() if g), at(m)))
        for m in RX["hook"].finditer(code):
            out["hooks"].append((m.group(1), at(m)))
        for m in RX["reshape"].finditer(blank):
            out["reshapes"].append((f"{m.group(1)}:{m.group(2)}", at(m)))
        for m in RX["reshape_show"].finditer(blank):
            out["reshapes"].append((f"{m.group(1)}.{m.group(2)} replaced", at(m)))
        for m in RX["filter"].finditer(code):
            out["filters"].append((m.group(1), at(m)))
        for m in RX["binding"].finditer(code):
            if RX["guildkey"].search(m.group(2)):
                out["guildkey"].append((m.group(1), at(m)))
        for m in RX["font"].finditer(blank):
            out["fonts"].append((m.group(1), at(m)))
        if RX["ldb"].search(code):
            out["api"].append("LibDataBroker")
        if RX["dbicon"].search(code):
            out["api"].append("LibDBIcon")
        for m in RX["mappins"].finditer(code):
            out["mappins"].append((m.group(0), at(m)))
        for m in RX["newlib"].finditer(code):
            major = m.group(1).strip("\"") if m.group(1).startswith("\"") else consts.get(m.group(1), "")
            minor = m.group(2) if m.group(2).isdigit() else consts.get(m.group(2), "?")
            if major and major not in ("major",):
                out["libs"].append((major, minor))
        for m in RX["slash"].finditer(code):
            out["slash"].append(m.group(1).lower())
        for m in RX["prefix"].finditer(code):
            out["prefixes"].append(m.group(1))
        for m in RX["frame"].finditer(code):
            out["frames"].append(m.group(1))
        if not lib:
            local = set(re.findall(r"\blocal\s+(?:function\s+)?([A-Za-z_]\w*)", blank))
            for key in ("gsetfn", "gset"):
                for m in RX[key].finditer(blank):
                    if m.group(1) not in local:
                        out["globals"].append(m.group(1))
            out["gamepad"] += [at(m) for m in RX["gamepad"].finditer(blank)][:3]
            out["roster"] += [at(m) for m in RX["roster"].finditer(blank)][:3]
    for k in ("api", "slash", "prefixes", "frames", "globals", "savedvars"):
        out[k] = sorted(set(out[k]))
    out["libs"] = sorted(set(map(tuple, out["libs"])))
    return dict(out)


def project_of(name: str, facts: dict, folders: set[str]) -> str:
    for d in facts.get("deps", []):
        if d in folders and not d.startswith("Blizzard_") and d.lower() not in ("!bugGrabber".lower(), "libstub", "ace3"):
            return d
    m = re.match(r"([A-Za-z!]+?)[_-]", name)
    if m and m.group(1) in folders:
        return m.group(1)
    return name


def ours(surface: Path) -> dict:
    """Our names, from docs/dev/compat/COMPAT_SURFACE.md (the committed surface)."""
    text = surface.read_text("utf-8")
    pick = lambda rx: set(re.findall(rx, text))
    return {
        "globals": pick(r"- `([A-Za-z_]\w*)` \((?!slash|binding)") | {"AmazingHub", "AmazingHubDB", "GuildLedgerDB", "GuildLedgerAPI"},
        "slash": pick(r"slash (/\w+)"),
        "prefixes": pick(r"- prefix `([^`]+)`"),
        "frames": pick(r"- `((?:AmazingHub|AmzHub)\w*)`"),
        "libs": {m[0]: int(m[1]) for m in re.findall(r"- `([^`]+)` minor (\d+)", text)},
    }


SEVERITY = {"hard": 0, "likely": 1, "watch": 2, "clean": 3}


def judge(name: str, f: dict, me: dict) -> tuple[str, list[str]]:
    why, sev = [], "clean"

    def raise_to(level, text):
        nonlocal sev
        why.append(f"{level}: {text}")
        if SEVERITY[level] < SEVERITY[sev]:
            sev = level

    for g in set(f.get("globals", [])) & me["globals"]:
        raise_to("hard", f"same global `{g}`")
    for sv in set(f.get("savedvars", [])) & me["globals"]:
        raise_to("hard", f"same saved data `{sv}`")
    for s in set(f.get("slash", [])) & me["slash"]:
        raise_to("hard", f"same slash command `{s}`")
    for p in set(f.get("prefixes", [])) & me["prefixes"]:
        raise_to("hard", f"same message prefix `{p}`")
    for fr in set(f.get("frames", [])) & me["frames"]:
        raise_to("hard", f"same frame name `{fr}`")
    for fn, where in f.get("replaces", [])[:4]:
        raise_to("likely", f"replaces `{fn}` (we hook or call it) at {where}")
    seen = set()
    for what, where in f.get("reshapes", []):
        frame = what.split(":")[0].split(".")[0]
        if frame in seen:
            continue
        seen.add(frame)
        level = "likely" if re.search(r":(Hide|SetParent|UnregisterAllEvents|SetScript)|replaced", what) and frame in (
            "WorldMapFrame", "Minimap", "GuildFrame", "CommunitiesFrame", "GuildBankFrame") else "watch"
        raise_to(level, f"`{what}` at {where}")
    for key, value in f.get("guildkey", [])[:2]:
        raise_to("likely", f"binds the guild key ({key}) at {value}")
    for lib, minor in f.get("libs", []):
        mine = me["libs"].get(lib)
        if mine is not None and str(minor).isdigit() and int(minor) > mine:
            raise_to("watch", f"newer `{lib}` (minor {minor} over our {mine}): theirs is used")
    for fn, where in f.get("hooks", [])[:3]:
        raise_to("watch", f"also hooks `{fn}` at {where}")
    for ev, where in f.get("filters", [])[:3]:
        raise_to("watch", f"chat filter on `{ev}` at {where}")
    if GUILD_WORDS.search(name + " " + f.get("title", "")) and f.get("roster"):
        raise_to("watch", f"another guild addon that asks for the roster ({f['roster'][0]})")
    for where in f.get("mappins", [])[:1]:
        raise_to("watch", f"has a map pin API or provider ({where[0]} at {where[1]}): adapter candidate for our dots")
    return sev, why


def run(snapshot: Path, root: Path) -> int:
    t0 = time.time()
    folders = sorted(p for p in snapshot.iterdir() if p.is_dir())
    names = {p.name for p in folders}
    facts = {}
    for i, p in enumerate(folders, 1):
        try:
            facts[p.name] = scan_addon(p)
        except Exception as e:   # one broken addon must not stop the scan
            facts[p.name] = {"error": repr(e)[:200]}
        if i % 100 == 0:
            print(f"  {i}/{len(folders)} folders, {time.time() - t0:.0f} s", flush=True)
    raw = root / "vendor-ref" / f"compat-scan-{snapshot.name}.json"
    raw.write_text(json.dumps(facts, indent=1, default=list), "utf-8")

    me = ours(root / "docs" / "dev" / "compat" / "COMPAT_SURFACE.md")
    projects = defaultdict(list)
    for n, f in facts.items():
        projects[project_of(n, f, names)].append(n)
    rows = []
    for proj, members in projects.items():
        sev, why = "clean", []
        for n in sorted(members):
            s, w = judge(n, facts[n], me) if "error" not in facts[n] else ("watch", [f"watch: could not scan: {facts[n]['error']}"])
            why += [f"{n}: {x}" for x in w]
            if SEVERITY[s] < SEVERITY[sev]:
                sev = s
        title = facts.get(proj, {}).get("title", proj)
        rows.append((SEVERITY[sev], proj, title, sev, sorted(members), why))
    rows.sort(key=lambda r: (r[0], r[1].lower()))

    counts = defaultdict(int)
    for r in rows:
        counts[r[3]] += 1
    skipped = sum(f.get("skipped", 0) for f in facts.values() if isinstance(f, dict))
    lines = [f"\n## Part 2: the corpus crossed with our surface (K2, snapshot `{snapshot.name}`)\n",
             f"GENERATED by `python tools/compat-scan.py --corpus vendor-ref/addons/{snapshot.name}` in "
             f"{time.time() - t0:.0f} s: {len(folders)} folders in {len(rows)} projects; {skipped} data files over "
             f"{DATA_LIMIT // 1024} KB skipped. Raw facts: `vendor-ref/compat-scan-{snapshot.name}.json` (not committed).\n",
             f"Machine verdicts before reading: hard {counts['hard']}, likely {counts['likely']}, watch {counts['watch']}, "
             f"clean {counts['clean']}. A \"likely\" is read by hand before it becomes a finding (part 3).\n"]
    for sev in ("hard", "likely", "watch"):
        group = [r for r in rows if r[3] == sev]
        if not group:
            continue
        lines.append(f"\n### {sev} ({len(group)})\n")
        for _, proj, title, _, members, why in group:
            more = f" (+{len(members) - 1} folders)" if len(members) > 1 else ""
            lines.append(f"- **{title}** `{proj}`{more}")
            for w in why[:8]:
                lines.append(f"  - {w}")
            if len(why) > 8:
                lines.append(f"  - … {len(why) - 8} more in the raw facts")
    clean = [r for r in rows if r[3] == "clean"]
    lines.append(f"\n### clean ({len(clean)})\n")
    lines.append(", ".join(f"`{r[1]}`" for r in clean) + "\n")

    report = root / "docs" / "dev" / "compat" / "COMPAT_REPORT.md"
    text = report.read_text("utf-8")
    part3 = text[text.index("\n## Part 3:"):] if "\n## Part 3:" in text else ""   # read by hand: kept
    text = text.split("\n## Part 2:")[0].rstrip("\n") + "\n"
    report.write_text(text + "\n".join(lines).rstrip("\n") + "\n" + part3, "utf-8", newline="\n")
    print(f"scanned {len(folders)} folders in {time.time() - t0:.0f} s: hard {counts['hard']}, likely "
          f"{counts['likely']}, watch {counts['watch']}, clean {counts['clean']}; report: docs/dev/compat/COMPAT_REPORT.md")
    return 0
