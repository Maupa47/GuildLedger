"""A Scene drawn as one HTML page: every item an absolutely placed box, in the game's drawing order.

Drawn as the game would: colours, the hub's own .tga art (converted to .png beside the page), its IBM Plex fonts,
backdrops, clipping by scroll frames. Drawn as labelled stand-ins: Blizzard art the repository does not have (atlases,
`Interface\\...` textures, icons), dashed magenta. Hovering a box in a browser shows its frame path.
"""
from __future__ import annotations

import html
import re
from pathlib import Path

import tga
from hub import ADDONS, FONT_DIR, Scene

WHITE_TEXTURE = re.compile(r"^Interface[\\/]+Buttons[\\/]+WHITE8X8$|^Interface[\\/]+Buttons[\\/]+WHITE$", re.I)
TOKENS = re.compile(r"(\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t|\|H[^|]*\|h|\|h|\|n|\n)")


def _rgba(c, alpha: float = 1.0) -> str:
    c = list(c) + [1] * (4 - len(c))
    return f"rgba({c[0] * 255:.0f},{c[1] * 255:.0f},{c[2] * 255:.0f},{c[3] * alpha:.3f})"


def text_html(s: str) -> str:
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
            out.append('<i class="icon"></i>')
        elif tok in ("\n", "|n"):
            out.append("<br>")
        elif tok.startswith("|H") or tok == "|h":
            continue
        else:
            out.append(html.escape(tok.replace("||", "|")))
    return "".join(out) + "</span>" * open_spans


class Art:
    """The addon's own textures as .png files in `folder`, made once each."""

    def __init__(self, folder: Path):
        self.folder = folder
        self.done: dict[str, str | None] = {}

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
                    break
        self.done[game_path] = url
        return url


def _stand_in(label: str, base: str, title: str) -> str:
    return f'<div class="ph" title="{title}" style="{base}"><span>{html.escape(label)}</span></div>'


def _texture(e: dict, base: str, title: str, art: Art) -> str:
    v = e.get("vertex") or [1, 1, 1, 1]
    if e.get("color"):
        c = [e["color"][i] * v[i] for i in range(4)]
        return f'<div title="{title}" style="{base}background:{_rgba(c)}"></div>'
    tex = e.get("tex") or ""
    if WHITE_TEXTURE.match(tex):
        return f'<div title="{title}" style="{base}background:{_rgba(v)}"></div>'
    if e.get("atlas"):
        return _stand_in(e["atlas"].replace("blizzard:", ""), base, title)
    url = art.url(tex) if tex else None
    if not url:
        return _stand_in(re.split(r"[\\/]", tex)[-1] or tex, base, title)
    size, pos = "100% 100%", "0 0"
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
                f"background:url('{url}') {pos}/{size} no-repeat\"></div>")
    # tinted: the art multiplied by the colour, its own alpha kept as a mask
    return (f'<div title="{title}" style="{base}{filt}opacity:{e["alpha"] * v[3]:.3f};'
            f"background:url('{url}') {pos}/{size} no-repeat,{_rgba(v[:3] + [1])};background-blend-mode:multiply;"
            f"-webkit-mask:url('{url}') {pos}/{size} no-repeat;mask:url('{url}') {pos}/{size} no-repeat\"></div>")


def _font_family(game_path: str | None) -> str:
    stem = re.split(r"[\\/]", game_path or "")[-1].rsplit(".", 1)[0]
    return stem if (FONT_DIR / f"{stem}.ttf").is_file() else "IBMPlexSans-Regular"


def _text(e: dict, base: str, title: str) -> str:
    jh = {"LEFT": "flex-start", "RIGHT": "flex-end"}.get(e["jh"], "center")
    jv = {"TOP": "flex-start", "BOTTOM": "flex-end"}.get(e["jv"], "center")
    align = {"LEFT": "left", "RIGHT": "right"}.get(e["jh"], "center")
    wrap = e["wrap"] and e["fixed"]
    clamp = ""
    if not wrap and e["fixed"]:   # one line that does not fit ends in "..." in the game
        clamp = "overflow:hidden;text-overflow:ellipsis;max-width:100%;"
    return (f'<div class="fs" title="{title}" style="{base}font-family:\'{_font_family(e.get("font"))}\';'
            f'font-size:{e["size"]}px;line-height:{e["lineH"]:.2f}px;color:{_rgba(e["color"])};'
            f'justify-content:{jh};align-items:{jv};text-align:{align};white-space:{"normal" if wrap else "nowrap"}">'
            f'<span style="{clamp}">{text_html(e["text"])}</span></div>')


def _backdrop(e: dict, base: str, title: str) -> str:
    style = base
    if e.get("bg"):
        ins = e.get("insets") or {}
        inset = max(0, min(float(ins.get("left", 0) or 0), 8)) if isinstance(ins, dict) else 0
        style += f"background:{_rgba(e['bdColor'])};background-clip:padding-box;"
        if inset and not e.get("edge"):
            style += f"padding:{inset}px;"
    if e.get("edge"):
        size = max(1, min(float(e.get("edgeSize") or 1), 4))
        style += f"border:{size:g}px solid {_rgba(e['bdBorder'])};"
    return f'<div title="{title}" style="{style}"></div>'


def order(items: list[dict]) -> list[dict]:
    """The game's drawing order: strata, then frame level; a frame's backdrop under its own textures and texts."""
    return sorted(items, key=lambda e: (e["strata"], e["level"], 0 if e.get("bdColor") else 1,
                                        e["layer"], e["sub"], e["id"]))


def build(scene: Scene, art: Art) -> str:
    W, H = scene.screen
    parts = []
    for e in order(scene.items):
        cl, ct, cr, cb = e["clip"]
        x, y, w, h = e["x"], e["y"], e["w"], e["h"]
        clip = ""
        if cl > -1e8:
            if x >= cr or x + w <= cl or y >= cb or y + h <= ct:
                continue
            clip = (f"clip-path:inset({max(0.0, ct - y):.1f}px {max(0.0, x + w - cr):.1f}px "
                    f"{max(0.0, y + h - cb):.1f}px {max(0.0, cl - x):.1f}px);")
        base = (f"left:{x:.2f}px;top:{y:.2f}px;width:{max(w, 0):.2f}px;height:{max(h, 0):.2f}px;"
                f"opacity:{e['alpha']:.3f};{clip}")
        title = html.escape(e["path"], quote=True)
        if e["kind"] == "FontString":
            parts.append(_text(e, base, title))
        elif e["kind"] in ("Texture", "Line"):
            parts.append(_texture(e, base, title, art))
        else:
            parts.append(_backdrop(e, base, title))
    fonts = "".join(f"@font-face{{font-family:'{p.stem}';src:url('{p.resolve().as_uri()}')}}"
                    for p in sorted(FONT_DIR.glob("*.ttf")))
    return f"""<!doctype html>
<html><head><meta charset="utf-8"><title>Amazing Hub preview</title><style>
{fonts}
html,body{{margin:0}}
body{{width:{W}px;height:{H}px;position:relative;overflow:hidden;background:linear-gradient(135deg,#3a434d,#1b1f24)}}
div{{position:absolute;box-sizing:border-box}}
.fs{{display:flex;overflow:visible}}
.fs>span{{display:block}}
.ph{{outline:1px dashed rgba(255,0,255,.75);outline-offset:-1px;background:rgba(255,0,255,.10);overflow:hidden;
    font:8px/9px monospace;color:#f7f;word-break:break-all}}
.icon{{display:inline-block;width:1em;height:1em;background:#888;vertical-align:middle}}
</style></head><body>
{chr(10).join(parts)}
</body></html>
"""
