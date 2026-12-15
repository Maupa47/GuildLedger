"""Layout problems a person would see in a Scene: text cut off, texts on top of each other, parts outside the window.

Each problem is a dict: kind ("cut", "clipped", "overlap", "outside"), the frame path(s), the text, and a sentence
in plain words. Measured with the real font files; a line within a pixel or two of its box can differ in game.
"""
from __future__ import annotations

from dataclasses import replace

from hub import Scene

METAL = 6            # the Classic look's metal frame and its buttons stand this far out of the window, as in game
SLACK = 1.5          # pixels: rounding, and the small differences between this measure and the game's


def _short(text: str | None, n: int = 40) -> str:
    import ttf
    t = ttf.visible_text(text or "").replace("\n", " ").strip()
    return t if len(t) <= n else t[: n - 1] + "…"


def ink(e: dict) -> tuple[float, float, float, float]:
    """Where a font string's letters are: x, y, w, h (top-left origin)."""
    w = min(e["need"], e["w"]) if e["fixed"] else e["need"]
    lines = e["lines"] or 1
    h = lines * e["lineH"]
    if e["fixed"] and e["h"] > 0:
        h = min(h, e["h"])
    x = {"LEFT": e["x"], "RIGHT": e["x"] + e["w"] - w}.get(e["jh"], e["x"] + (e["w"] - w) / 2)
    y = {"TOP": e["y"], "BOTTOM": e["y"] + e["h"] - h}.get(e["jv"], e["y"] + (e["h"] - h) / 2)
    return x, y, w, h


def _visible(box, clip) -> tuple[float, float, float, float] | None:
    x, y, w, h = box
    cl, ct, cr, cb = clip
    l, t, r, b = max(x, cl), max(y, ct), min(x + w, cr), min(y + h, cb)
    if r - l <= 0.5 or b - t <= 0.5:
        return None
    return l, t, r - l, b - t


def find_problems(scene: Scene) -> list[dict]:
    problems: list[dict] = []
    if scene.window and any((e.get("atlas") or "").startswith("preview:metal") for e in scene.items):
        w = scene.window
        scene = replace(scene, window={"x": w["x"] - METAL, "y": w["y"] - 2 * METAL, "w": w["w"] + 2 * METAL,
                                       "h": w["h"] + 3 * METAL})
    texts = [e for e in scene.items if e["kind"] == "FontString" and e.get("text")]
    shown = []
    for e in texts:
        box = ink(e)
        seen = _visible(box, e["clip"])
        if seen is None:
            continue                         # scrolled out of view: not a problem
        shown.append((e, seen))
        label = _short(e["text"])
        if e["fixed"] and not e["wrap"] and e["need"] > e["w"] + SLACK:
            problems.append({"kind": "cut", "path": e["path"], "text": label,
                             "say": f'"{label}" is cut off: it needs {e["need"]:.0f} px, its box is {e["w"]:.0f} px'})
        elif e["fixed"] and e["wrap"] and e["h"] > 0 and (e["lines"] or 1) * e["lineH"] > e["h"] + 2 * SLACK:
            problems.append({"kind": "cut", "path": e["path"], "text": label,
                             "say": f'"{label}" wraps to {e["lines"]} lines but its box is {e["h"]:.0f} px tall '
                                    f'(needs {e["lines"] * e["lineH"]:.0f})'})
        cl, _, cr, _ = e["clip"]
        if cl > -1e8 and (box[0] < cl - SLACK or box[0] + box[2] > cr + SLACK):
            problems.append({"kind": "clipped", "path": e["path"], "text": label,
                             "say": f'"{label}" runs past the edge of its scroll area and is cut'})
        win = scene.window
        if e["window"] and win:
            cl, _, cr, _ = e["clip"]
            if e.get("bdColor") and cl > -1e8 and (e["x"] < cl - SLACK or e["x"] + e["w"] > cr + SLACK):
                problems.append({"kind": "clipped", "path": e["path"], "text": "",
                                 "say": f"a box ({e['path']}) runs past the edge of its scroll area and is cut"})
            x, y, w, h = seen
            if x < win["x"] - SLACK or y < win["y"] - SLACK or x + w > win["x"] + win["w"] + SLACK \
                    or y + h > win["y"] + win["h"] + SLACK:
                problems.append({"kind": "outside", "path": e["path"], "text": label,
                                 "say": f'"{label}" sticks out of the window'})
    for i, (a, ra) in enumerate(shown):
        for b, rb in shown[i + 1:]:
            if a["window"] != b["window"] or a["strata"] != b["strata"]:
                continue
            ox = min(ra[0] + ra[2], rb[0] + rb[2]) - max(ra[0], rb[0])
            oy = min(ra[1] + ra[3], rb[1] + rb[3]) - max(ra[1], rb[1])
            if ox > 2 and oy > 2:
                problems.append({"kind": "overlap", "path": a["path"], "other": b["path"],
                                 "text": _short(a["text"]),
                                 "say": f'"{_short(a["text"])}" and "{_short(b["text"])}" are drawn on top of each other'})
    win = scene.window
    if win:
        for e in scene.items:
            if e["kind"] == "FontString" or not e["window"] or e["alpha"] <= 0.01:
                continue
            seen = _visible((e["x"], e["y"], e["w"], e["h"]), e["clip"])
            if seen is None:
                continue
            cl, _, cr, _ = e["clip"]
            if e.get("bdColor") and cl > -1e8 and (e["x"] < cl - SLACK or e["x"] + e["w"] > cr + SLACK):
                problems.append({"kind": "clipped", "path": e["path"], "text": "",
                                 "say": f"a box ({e['path']}) runs past the edge of its scroll area and is cut"})
            x, y, w, h = seen
            if x < win["x"] - SLACK or y < win["y"] - SLACK or x + w > win["x"] + win["w"] + SLACK \
                    or y + h > win["y"] + win["h"] + SLACK:
                problems.append({"kind": "outside", "path": e["path"], "text": "",
                                 "say": f"a {e['kind'].lower()} ({e['path']}) sticks out of the window"})
    return problems


def summary(problems: list[dict], limit: int = 40) -> list[str]:
    """One line per problem, the same sentence said once (lists repeat a row's problem on every row)."""
    lines: dict[str, list] = {}           # sentence -> [line, count]; dicts keep their order
    for p in problems:
        key = p["kind"] + ": " + p["say"]
        if key in lines:
            lines[key][1] += 1
        else:
            where = p["path"] + (" / " + p["other"] if p.get("other") else "")
            lines[key] = [f"{key}  [{where}]", 1]
    out = [line + (f"  (x{n})" if n > 1 else "") for line, n in list(lines.values())[:limit]]
    if len(lines) > limit:
        out.append(f"... and {len(lines) - limit} more")
    return out
