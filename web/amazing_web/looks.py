"""The two looks and Modern's own colours, worked out as the hub does
(addon/AmazingHub/UI/Style/ModernColours.lua, Tint.Tokens): web/tests/test_looks.py runs the hub's cases."""

from __future__ import annotations

import colorsys
import re

DARK, LIGHT, SAT, CONTRAST = 0.05, 0.16, 0.65, 4.5
STEPS = {"bg": (0, 1), "panel": (0.036, 0.95), "popup": (0.063, 0.93), "well": (-0.023, 1),
         "line": (0.114, 0.75), "lineHi": (0.385, 0.43)}
MODERN = {"bg": "#100f16", "panel": "#17161f", "popup": "#1d1b26", "well": "#0c0b10", "line": "#2a2733",
          "lineHi": "#6f6878", "text": "#ece7e0", "textSoft": "#a9a2b0", "label": "#97909f", "labelDim": "#6f6878",
          "disabled": "#4b4553", "gold": "#d9a94f", "goldHover": "#e3b968", "goldActive": "#c4943f",
          "onGold": "#17130a"}
GREYS = ("textSoft", "label", "labelDim", "disabled")
CSS_NAME = {"bg": "--bg", "panel": "--panel", "popup": "--popup", "well": "--well", "line": "--line",
            "lineHi": "--line-hi", "textSoft": "--text-soft", "label": "--label", "labelDim": "--label-dim",
            "disabled": "--disabled", "gold": "--gold", "goldHover": "--gold-hover", "goldActive": "--gold-active",
            "onGold": "--on-gold"}
_HEX = re.compile(r"^#[0-9a-fA-F]{6}$")


def valid(hex_colour: str | None) -> str | None:
    return hex_colour.lower() if isinstance(hex_colour, str) and _HEX.match(hex_colour) else None


def rgb(h: str) -> tuple[float, float, float]:
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))  # type: ignore[return-value]


def to_hex(c: tuple[float, float, float]) -> str:
    return "#" + "".join(f"{round(max(0.0, min(1.0, v)) * 255):02x}" for v in c)


def _lum(c):
    def lin(x):
        return x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4
    return 0.2126 * lin(c[0]) + 0.7152 * lin(c[1]) + 0.0722 * lin(c[2])


def contrast(a, b) -> float:
    x, y = _lum(a), _lum(b)
    if x < y:
        x, y = y, x
    return (x + 0.05) / (y + 0.05)


def _mix(c, to, share):
    return tuple(v + (to - v) * share for v in c)


def tokens(base: str | None, accent: str | None) -> dict[str, str]:
    """The Modern tokens a base and an accent colour change (either may be None)."""
    out: dict[str, tuple] = {}
    base, accent = valid(base), valid(accent)
    if base:
        h, s, v = colorsys.rgb_to_hsv(*rgb(base))
        s, v = min(s, SAT), max(DARK, min(LIGHT, v))
        for key, (up, share) in STEPS.items():
            out[key] = colorsys.hsv_to_rgb(h, s * share, max(0.0, min(1.0, v + up)))
        for key in GREYS:
            _, gs, gv = colorsys.rgb_to_hsv(*rgb(MODERN[key]))
            out[key] = colorsys.hsv_to_rgb(h, gs if s > 0.02 else 0, gv)
    if accent:
        popup, gold = out.get("popup") or rgb(MODERN["popup"]), rgb(accent)
        for _ in range(40):
            if contrast(gold, popup) >= CONTRAST:
                break
            gold = _mix(gold, 1, 0.08)
        out.update(gold=gold, goldHover=_mix(gold, 1, 0.2), goldActive=_mix(gold, 0, 0.12), onGold=_mix(gold, 0, 0.9))
    return {k: to_hex(c) for k, c in out.items()}


def style(look: str, base: str | None, accent: str | None) -> str:
    """The inline style for <html>: only Modern takes own colours."""
    if look != "modern":
        return ""
    return ";".join(f"{CSS_NAME[k]}:{v}" for k, v in sorted(tokens(base, accent).items()))
