"""A Scene drawn as one HTML page: every item an absolutely placed box, in the game's drawing order.

Drawn as the game would: colours, the hub's own .tga art (converted to .png beside the page; sliced, tiled and tinted),
its IBM Plex fonts, every text as wide as it is in game (ttf.py), backdrops, clipping by scroll frames.
Drawn as look-alikes in the colours and sizes measured in game (STAND_INS, _metal): the Classic look's metal frame, tabs,
tick boxes, scroll bars, search field, red buttons. Other Blizzard art (atlases, `Interface\\...` textures): a dashed
magenta box with its name; icons: a plain box. Hovering a box in a browser shows its frame path.
"""
from __future__ import annotations

import html
import re
import struct
from pathlib import Path

import tga
import ttf
from hub import ADDONS, FONT_DIR, Scene

WHITE_TEXTURE = re.compile(r"^Interface[\\/]+Buttons[\\/]+WHITE8X8$|^Interface[\\/]+Buttons[\\/]+WHITE$", re.I)
TOKENS = re.compile(r"(\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t|\|H[^|]*\|h|\|h|\|n|\n)")


def _rgba(c, alpha: float = 1.0) -> str:
    c = list(c) + [1] * (4 - len(c))
    return f"rgba({c[0] * 255:.0f},{c[1] * 255:.0f},{c[2] * 255:.0f},{c[3] * alpha:.3f})"


# Inline textures (|T...|t) with a look of their own; any other is a grey box.
INLINE = {"Arrow-Down": "background:#ffd100;clip-path:polygon(15% 35%,85% 35%,50% 65%)",
          "Arrow-Up": "background:#ffd100;clip-path:polygon(15% 65%,85% 65%,50% 35%)"}


def text_html(s: str, size: float = 12) -> str:
    """The game's text escapes as HTML: |cAARRGGBB colours, |r, line breaks; links show their text."""
    out, open_spans = [], 0
    for tok in TOKENS.split(s):
        if not tok:
            continue
        if tok.startswith("|c"):
            out.append(f'<span style="color:#{tok[4:10]}">')
            open_spans += 1
        elif tok == "|r":
            if open_spans:
                out.append("</span>")
                open_spans -= 1
        elif tok.startswith("|T"):
            wide, high = ttf.icon_size(tok, size)
            look = next((css for name, css in INLINE.items() if name in tok), "background:#888")
            out.append(f'<i class="icon" style="width:{wide:g}px;height:{high:g}px;{look}"></i>')
        elif tok in ("\n", "|n"):
            out.append("<br>")
        elif tok.startswith("|H") or tok == "|h":
            continue
        else:
            out.append(html.escape(tok.replace("||", "|")))
    return "".join(out) + "</span>" * open_spans


class Art:
    """The addon's own textures as .png files in `folder`, made once each."""

    def __init__(self, folder: Path, real: Path | None = None):
        self.folder = folder
        self.real = real      # the game's own art as .png (--art): <atlas name>[-c60][-2x].png, <file id>.png; never in the repo
        self.done: dict[str, str | None] = {}
        self.scales: dict[str, float] = {}
        self.sizes: dict[str, tuple[int, int]] = {}      # each picture's width and height, by its url

    def url(self, game_path: str) -> str | None:
        if game_path in self.done:
            return self.done[game_path]
        url = None
        p = game_path.replace("\\", "/")
        if "AddOns/" in p:
            rel = p.split("AddOns/", 1)[1]
            for cand in (ADDONS / rel, ADDONS / (rel + ".tga")):
                if cand.is_file() and cand.suffix.lower() == ".tga":
                    self.folder.mkdir(parents=True, exist_ok=True)
                    dst = self.folder / (rel.replace("/", "_").rsplit(".", 1)[0] + ".png")
                    if not dst.exists():
                        tga.to_png(cand, dst)
                    url = f"{self.folder.name}/{dst.name}"
                    self.sizes[url] = struct.unpack("<HH", cand.read_bytes()[12:16])
                    break
        self.done[game_path] = url
        return url


    def game(self, name: str) -> tuple[str, float] | None:
        """The game's own picture of an atlas (or file id) from --art: its url and how much larger than 1 : 1 it is."""
        if not self.real:
            return None
        key = "game:" + name
        if key not in self.done:
            self.done[key] = None
            stem = name.lower().replace("!", "v_").removesuffix("-c60")
            for end, k in (("-c60-2x", 2), ("-c60", 1), ("-2x", 2), ("", 1)):
                src = self.real / f"{stem}{end}.png"
                if src.is_file():
                    self.folder.mkdir(parents=True, exist_ok=True)
                    dst = self.folder / f"game_{src.name}"
                    dst.write_bytes(src.read_bytes())
                    w, h = struct.unpack(">II", src.read_bytes()[16:24])
                    self.done[key] = f"{self.folder.name}/{dst.name}"
                    self.sizes[self.done[key]] = (w / k, h / k)
                    self.scales[self.done[key]] = k
                    break
        url = self.done[key]
        return (url, self.scales[url]) if url else None


READ_AT = 1.2            # the game's Gamma when the colours below were read off its screenshots


def _as_written(css: str) -> str:
    """Colours read off a screenshot, turned back to what they are before the game's gamma."""
    def back(m):
        return "#" + "".join(f"{round(255 * (int(m[1][i:i + 2], 16) / 255) ** READ_AT):02x}" for i in (0, 2, 4))
    return re.sub(r"#([0-9a-fA-F]{6})\b", back, css)


# Blizzard's art the Classic look uses, as CSS in colours read off the game (2026-12-15). Not the art itself.
_TAB = "background:linear-gradient(rgba(58,46,36,.55),rgba(50,41,32,.15));border:0 solid {c};"
# The search field's frame: 2 units thick, its corners cut; the addon's own black field shows behind the cuts
_FIELD = "border:0 solid;border-color:#7a6353 #7a6353 #a08d82;background:#0b0908;"
_CUT = "clip-path:polygon({});"
_RED = "background:linear-gradient(#8e1111,#5c0505);border:0 solid #8a6d45;"
STAND_INS = {
    "Options_Tab_Left": _TAB.format(c="#63503d") + "border-width:1.5px 0 0 1.5px;border-top-left-radius:6px",
    "Options_Tab_Middle": _TAB.format(c="#63503d") + "border-top-width:1.5px",
    "Options_Tab_Right": _TAB.format(c="#63503d") + "border-width:1.5px 1.5px 0 0;border-top-right-radius:6px",
    "Options_Tab_Active_Left": _TAB.format(c="#8d7052") + "border-width:1.5px 0 0 1.5px;border-top-left-radius:6px",
    "Options_Tab_Active_Middle": _TAB.format(c="#8d7052") + "border-top-width:1.5px",
    "Options_Tab_Active_Right": _TAB.format(c="#8d7052") + "border-width:1.5px 1.5px 0 0;border-top-right-radius:6px",
    "checkbox-minimal": "background:#1a120d;border:1px solid #4c3c2c;border-radius:3px",
    "!minimal-scrollbar-track-middle": "background:#0f0c0a",
    "minimal-scrollbar-thumb-middle": "background:linear-gradient(90deg,#4f3018,#7a4e28,#4f3018)",
    "minimal-scrollbar-arrow-top": "background:#a5805f;clip-path:polygon(50% 0,100% 60%,100% 100%,50% 55%,0 100%,0 60%)",
    "minimal-scrollbar-arrow-bottom":
        "background:#a5805f;clip-path:polygon(50% 100%,100% 40%,100% 0,50% 45%,0 0,0 40%)",
    "common-search-border-left": _FIELD + "border-width:2px 0 2px 2px;"
                                 + _CUT.format("4px 0,100% 0,100% 100%,4px 100%,0 calc(100% - 4px),0 4px"),
    "common-search-border-middle": _FIELD + "border-width:2px 0",
    "common-search-border-right": _FIELD + "border-width:2px 2px 2px 0;"
                                  + _CUT.format("0 0,calc(100% - 4px) 0,100% 4px,100% calc(100% - 4px),"
                                                "calc(100% - 4px) 100%,0 100%"),
    "Indicator-Green": "background:radial-gradient(circle,#07b307 35%,#0c2a0c 50%,transparent 55%)",
    "Indicator-Gray": "background:radial-gradient(circle,#33312b 35%,#14130f 50%,transparent 55%)",
    "Arrow-Down-Up": "background:#ffd100;clip-path:polygon(15% 35%,85% 35%,50% 65%)",
    "Arrow-Up-Up": "background:#ffd100;clip-path:polygon(15% 65%,85% 65%,50% 35%)",
    "128-RedButton-Left": _RED + "border-width:1.5px 0 1.5px 1.5px;border-radius:4px 0 0 4px",
    "_128-RedButton-Center": _RED + "border-width:1.5px 0",
    "128-RedButton-Right": _RED + "border-width:1.5px 1.5px 1.5px 0;border-radius:0 4px 4px 0",
    "UI-Character-Info-Line-Bounce": "background:linear-gradient(90deg,transparent,rgba(141,111,77,.27) 15%,rgba(141,111,77,.27) 85%,"
                                     "transparent)",
    "Options_List_Hover": "background:linear-gradient(90deg,transparent,rgba(160,120,70,.5),transparent)",
    "Options_List_Active": "background:linear-gradient(90deg,transparent,rgba(220,170,60,.6),transparent)",
    "UI-Character-Info-ScrollLine-Long": "background:linear-gradient(90deg,transparent,#8d7048,transparent) 0 50%/100% 1px "
                                         "no-repeat",
    "common-stat-bar-white": "background:#ddd",
    "common-stat-bar-BG": "background:#14100c;border:1px solid #5a4a38",
    "bank-frame-item-slotframe": "border:2px solid #5a4733;border-radius:3px;background:#15110d",
    "UI-ChatIM-SizeGrabber-Up": "background:repeating-linear-gradient(135deg,transparent 0 2px,{v} 2px 3.5px);"
                                "clip-path:polygon(100% 0,100% 100%,0 100%)",
    "UI-StatusBar": "background:{v}",
    "Tooltip-NineSlice-CornerTopLeft": "border:0 solid #6b5c4c;border-width:1.5px 0 0 1.5px;border-radius:4px 0 0 0",
    "Tooltip-NineSlice-CornerTopRight": "border:0 solid #6b5c4c;border-width:1.5px 1.5px 0 0;border-radius:0 4px 0 0",
    "Tooltip-NineSlice-CornerBottomLeft": "border:0 solid #6b5c4c;border-width:0 0 1.5px 1.5px;border-radius:0 0 0 4px",
    "Tooltip-NineSlice-CornerBottomRight": "border:0 solid #6b5c4c;border-width:0 1.5px 1.5px 0;border-radius:0 0 4px 0",
    "_Tooltip-NineSlice-EdgeTop": "border:0 solid #6b5c4c;border-top-width:1.5px",
    "_Tooltip-NineSlice-EdgeBottom": "border:0 solid #6b5c4c;border-bottom-width:1.5px",
    "!Tooltip-NineSlice-EdgeLeft": "border:0 solid #6b5c4c;border-left-width:1.5px",
    "!Tooltip-NineSlice-EdgeRight": "border:0 solid #6b5c4c;border-right-width:1.5px",
}
STAND_INS = {name: _as_written(css) for name, css in STAND_INS.items()}
# Art that is a sign more than a surface: the letter, its colour, its size as a share of the part, the box behind it.
SIGNS = {
    "Talents-Checkmark-c60": ("\u2713", "#ffd100", 1.0, ""),
    "128-RedButton-Exit": ("\u00d7", "#ffd21a", .95, "inset:8%;" + _RED + "border-width:2px;border-radius:4px"),
    "128-RedButton-Minus": ("\u2013", "#ffd21a", .8, "inset:8%;" + _RED + "border-width:2px;border-radius:4px"),
    "common-search-magnifyingglass": ("\u26b2", "#b9b1a4", 1.1, "rotate:-45deg"),
    "preview:emblem": ("\u2660", "#c9cdc8", .62, "inset:0;margin:auto;width:88%;aspect-ratio:1;border-radius:50%;"
                                                   "background:#1d1d1c"),
}
SIGNS = {name: (sign, _as_written(colour), size, _as_written(css)) for name, (sign, colour, size, css) in SIGNS.items()}


def _metal(e: dict, title: str, ring: bool) -> str:
    """The Classic window's frame: thickness and colours off the game's screenshots, in the window's units."""
    x, y, w, h = e["x"], e["y"], e["w"], e["h"]
    line = _as_written("#5a3c1c,#94704a 30%,#9d8158 60%,#4a3012")

    def box(left, top, wide, high, css):
        return (f'<div title="{title}" style="left:{left:.1f}px;top:{top:.1f}px;width:{wide:.1f}px;height:{high:.1f}px;'
                f'{_as_written(css) if "gradient" not in css else css}"></div>')
    left = 54 if ring else 5       # the title band and its lower edge start at the ring
    shade = "box-shadow:0 0 0 1px rgba(18,11,6,.8)"
    parts = [box(x + left, y, w - left - 5, 20, "background:#2d1d11"),
             box(x + left, y + 20, w - left - 5, 3, f"background:linear-gradient({line});{shade}"),
             box(x - 1, y - 3, w + 1.5, 3.5, f"background:linear-gradient({line});{shade}"),
             box(x - 1, y - 3, 5.5, h + 3.5, f"background:linear-gradient(90deg,{line});{shade}"),
             box(x + w - 5, y - 3, 5.5, h + 3.5, f"background:linear-gradient(90deg,{line});{shade}"),
             box(x - 1, y + h - 4.5, w + 1.5, 5, f"background:linear-gradient({line});{shade}")]
    if ring:
        parts.append(box(x - 5, y - 8, 59, 59, "border:5px solid #8a5f36;border-radius:50%;"
                                               "box-shadow:inset 0 0 0 1px #2a1a0c,0 0 0 1px #3a2612"))
    return "".join(parts)


def _stand_in(label: str, base: str, title: str, vertex=(1, 1, 1, 1)) -> str:
    if label in STAND_INS:
        look = STAND_INS[label].replace("{v}", _rgba(vertex))     # inside: a cut corner must not undo the scroll clip
        return f'<div title="{title} ({html.escape(label)})" style="{base}"><div style="inset:0;{look}"></div></div>'
    if label in SIGNS:
        sign, colour, size, box = SIGNS[label]
        back = f'<div style="{box}"></div>' if "inset" in box else ""
        turn = "" if "inset" in box else box
        return (f'<div class="sign" title="{title} ({html.escape(label)})" style="{base}color:{colour};--s:{size}">{back}'
                f'<b style="{turn}">{sign}</b></div>')
    if label == "preview:none":
        return ""
    if label.isdigit() or label.startswith(("INV_", "Trade_", "Spell_", "Ability_", "ClassIcon_",
                                                "UI-CharacterCreate-Classes")):
        return f'<div class="ico" title="{title} ({html.escape(label)})" style="{base}"></div>'
    return f'<div class="ph" title="{title}" style="{base}"><span>{html.escape(label)}</span></div>'


def _texture(e: dict, base: str, title: str, art: Art) -> str:
    v = e.get("vertex") or [1, 1, 1, 1]
    if e.get("gradient"):
        g = e["gradient"]
        way = "90deg" if g[0] == "HORIZONTAL" else "0deg"
        return (f'<div title="{title}" style="{base}background:linear-gradient({way},{_rgba(g[1:5])},{_rgba(g[5:9])})">'
                f"</div>")
    if e.get("color"):
        c = [e["color"][i] * v[i] for i in range(4)]
        return f'<div title="{title}" style="{base}background:{_rgba(c)}"></div>'
    tex = e.get("tex") or ""
    if WHITE_TEXTURE.match(tex):
        return f'<div title="{title}" style="{base}background:{_rgba(v)}"></div>'
    if (e.get("atlas") or "").startswith("preview:metal"):
        return _metal(e, title, e["atlas"].endswith("ring"))
    if e.get("atlas") and e.get("blend") == "ADD":
        base += "mix-blend-mode:plus-lighter;"
    if tex.startswith("atlas:") and not e.get("atlas") and not art.game(tex[6:]):
        return _stand_in(tex[6:], base, title)
    if tex.startswith("atlas:"):
        tex = tex[6:]
    real = art.game(e["atlas"]) if e.get("atlas") else art.game(tex) if tex and "\\" not in tex else None
    if e.get("atlas") and not real:
        return _stand_in(e["atlas"].replace("blizzard:", ""), base, title)
    url, big = real if real else (art.url(tex) if tex else None, 1)
    if not url:
        return _stand_in(re.split(r"[\\/]", tex)[-1] or tex, base, title, v)
    if e.get("slice"):       # corners kept, edges and middle repeated (SetTextureSliceMargins)
        m = e["slice"]
        wide = " ".join(f"{q * big:g}" for q in (m[1], m[2], m[3], m[0]))
        # a box smaller than the picture gets all of it smaller, corners and lines too (measured 2026-12-15)
        tw, th = art.sizes.get(url, (1, 1))
        k = min(1.0, e["w"] / tw, e["h"] / th)
        drawn = " ".join(f"{q * k:.3f}px" for q in (m[1], m[2], m[3], m[0]))
        return (f'<div title="{title}" style="{base}border-style:solid;border-width:{drawn};'
                f"border-image:url('{url}') {wide} fill {'stretch' if real else 'repeat'}\"></div>")
    size, pos = "100% 100%", "0 0"
    rep = "repeat" if e.get("tiled") else "no-repeat"
    coord = e.get("coord") or []
    if len(coord) >= 4:
        if len(coord) == 8:   # ULx, ULy, LLx, LLy, URx, URy, LRx, LRy
            coord = [coord[0], coord[4], coord[1], coord[3]]
        u0, u1, v0, v1 = coord[:4]
        if u1 != u0 and v1 != v0:
            bw, bh = e["w"] / (u1 - u0), e["h"] / (v1 - v0)
            size, pos = f"{bw:.2f}px {bh:.2f}px", f"{-u0 * bw:.2f}px {-v0 * bh:.2f}px"
    filt = "filter:grayscale(1);" if e.get("desat") else ""
    if v[:3] == [1, 1, 1]:
        return (f'<div title="{title}" style="{base}{filt}opacity:{e["alpha"] * v[3]:.3f};'
                f"background:url('{url}') {pos}/{size} {rep}\"></div>")
    # tinted: the art multiplied by the colour, its own alpha kept as a mask
    return (f'<div title="{title}" style="{base}{filt}opacity:{e["alpha"] * v[3]:.3f};'
            f"background:url('{url}') {pos}/{size} {rep},{_rgba(v[:3] + [1])};background-blend-mode:multiply;"
            f"-webkit-mask:url('{url}') {pos}/{size} {rep};mask:url('{url}') {pos}/{size} {rep}\"></div>")


def _font_family(game_path: str | None) -> str:
    """The hub's own font by its file name; for the game's own, the closest one a PC may have (the width is right
    either way: the page's script spaces every text to its measured width)."""
    stem = re.split(r"[\\/]", game_path or "")[-1].rsplit(".", 1)[0]
    if (FONT_DIR / f"{stem}.ttf").is_file():
        return f"'{stem}'"
    return "'Friz Quadrata TT',Candara,'IBMPlexSans-Regular'"


def _text(e: dict, base: str, title: str, scale: float) -> str:
    jh = {"LEFT": "flex-start", "RIGHT": "flex-end"}.get(e["jh"], "center")
    jv = {"TOP": "flex-start", "BOTTOM": "flex-end"}.get(e["jv"], "center")
    align = {"LEFT": "left", "RIGHT": "right"}.get(e["jh"], "center")
    broken = e.get("broken")       # the lines the game breaks it into, worked out in hub.py
    clamp = ""
    if broken is None and e["fixed"]:   # one line that does not fit ends in "..." in the game
        clamp = "overflow-x:clip;text-overflow:ellipsis;max-width:100%;"   # the tails of g and y stay whole
    size = ttf.line_height(e["size"], scale)
    return (f'<div class="fs" title="{title}" style="{base}font-family:{_font_family(e.get("font"))};'
            f'font-size:{size:.3f}px;line-height:{e["lineH"]:.2f}px;color:{_rgba(e["color"])};'
            f'justify-content:{jh};align-items:{jv};text-align:{align}">'
            f'<span data-w="{e.get("drawn", 0):.2f}" style="{clamp}">{text_html(broken or e["text"], e["size"])}</span></div>')


def _backdrop(e: dict, base: str, title: str, scale: float) -> str:
    style = base
    if e.get("bg"):
        ins = e.get("insets") or {}
        inset = max(0, min(float(ins.get("left", 0) or 0), 8)) if isinstance(ins, dict) else 0
        style += f"background:{_rgba(e['bdColor'])};background-clip:padding-box;"
        if inset and not e.get("edge"):
            style += f"padding:{inset}px;"
    if e.get("edge"):
        size = max(1, min(float(e.get("edgeSize") or 1), 4))
        size = (max(1, round(size * scale)) + 0.01) / scale      # whole pixels, as the game; a browser rounds down
        style += f"border:{size:.4f}px solid {_rgba(e['bdBorder'])};"
    return f'<div title="{title}" style="{style}"></div>'


def order(items: list[dict]) -> list[dict]:
    """The game's drawing order: strata, then frame level; a frame's backdrop under its own textures and texts."""
    return sorted(items, key=lambda e: (e["strata"], e["level"], 0 if e.get("bdColor") else 1,
                                        e["layer"], e["sub"], e["id"]))


MARGIN = 14


def view(scene: Scene) -> tuple[int, int, int, int]:
    """The part of the screen the picture shows: the hub's window and whatever stands outside it, with a margin."""
    W, H = scene.screen
    if not scene.window:
        return 0, 0, W, H
    boxes = [scene.window] + [e for e in scene.items if not e["window"] and e["alpha"] > 0.01]
    left = max(0, int(min(b["x"] for b in boxes)) - MARGIN)
    top = max(0, int(min(b["y"] for b in boxes)) - MARGIN)
    return (left, top, min(W, int(max(b["x"] + b["w"] for b in boxes)) + MARGIN + 1) - left,
            min(H, int(max(b["y"] + b["h"] for b in boxes)) + MARGIN + 1) - top)


# Every text gets the width the game gives it (data-w): its letters are spaced until it has.
FIT = """document.fonts.ready.then(()=>{for(const s of document.querySelectorAll('.fs>span')){
const want=+s.dataset.w,max=s.style.maxWidth;if(!want)continue;s.style.maxWidth='none';
const w0=s.getBoundingClientRect().width;s.style.letterSpacing='1px';const w1=s.getBoundingClientRect().width;
s.style.letterSpacing=w1>w0?((want-w0)/(w1-w0)).toFixed(4)+'px':'';s.style.maxWidth=max}})"""


def build(scene: Scene, art: Art) -> str:
    left, top, W, H = view(scene)
    parts = []
    for e in order(scene.items):
        cl, ct, cr, cb = e["clip"]
        x, y, w, h = e["x"], e["y"], e["w"], e["h"]
        clip = ""
        if cl > -1e8:
            if x >= cr or x + w <= cl or y >= cb or y + h <= ct:
                continue
            # the scroll area's own edges, so a letter's tail may hang below its line
            clip = f"clip-path:inset({ct - y:.1f}px {x + w - cr:.1f}px {y + h - cb:.1f}px {cl - x:.1f}px);"
        base = (f"left:{x:.2f}px;top:{y:.2f}px;width:{max(w, 0):.2f}px;height:{max(h, 0):.2f}px;"
                f"opacity:{e['alpha']:.3f};{clip}")
        title = html.escape(e["path"], quote=True)
        if e["kind"] == "FontString":
            parts.append(_text(e, base, title, scene.scale))
        elif e["kind"] in ("Texture", "Line"):
            parts.append(_texture(e, base, title, art))
        else:
            parts.append(_backdrop(e, base, title, scene.scale))
    fonts = "".join(f"@font-face{{font-family:'{p.stem}';src:url('{p.resolve().as_uri()}')}}"
                    for p in sorted(FONT_DIR.glob("*.ttf")))
    curve = "".join(f'<feFunc{c} type="gamma" exponent="{1 / scene.gamma:.4f}"/>' for c in "RGB")
    return f"""<!doctype html>
<html><head><meta charset="utf-8"><title>Amazing Hub preview</title><style>
{fonts}
html,body{{margin:0;background:#1b1f24}}
body{{position:relative;width:{W}px;height:{H}px}}
#view{{left:0;top:0;width:{W}px;height:{H}px;overflow:hidden;background:linear-gradient(135deg,#3a434d,#1b1f24);
    filter:url(#gamma)}}
#screen{{left:{-left}px;top:{-top}px}}
div{{position:absolute;box-sizing:border-box}}
.fs{{display:flex;overflow:visible;white-space:pre;font-variant-numeric:lining-nums}}
.fs>span{{display:block}}
.ico{{background:#4b4438;border:1px solid #241f19}}
.sign{{container-type:size;display:flex;align-items:center;justify-content:center}}
.sign>b{{position:relative;font:700 calc(100cqh*var(--s))/1 sans-serif}}
.ph{{outline:1px dashed rgba(255,0,255,.75);outline-offset:-1px;background:rgba(255,0,255,.10);overflow:hidden;
    font:8px/9px monospace;color:#f7f;word-break:break-all}}
.icon{{display:inline-block;vertical-align:middle}}
</style></head><body>
<svg width="0" height="0" style="position:absolute"><filter id="gamma" color-interpolation-filters="sRGB" x="0" y="0"
width="1" height="1"><feComponentTransfer>{curve}</feComponentTransfer></filter></svg>
<div id="view"><div id="screen">
{chr(10).join(parts)}
</div></div><script>{FIT}</script></body></html>
"""
