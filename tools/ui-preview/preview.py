"""Amazing Hub without the game: open a tab of the real hub code and save what it shows as a picture.

    python tools/ui-preview/preview.py roster                    the Roster tab, default window (1000 x 620)
    python tools/ui-preview/preview.py raids --width 600         narrow window (the resize ladder)
    python tools/ui-preview/preview.py loot --sub accounts       a sub-tab
    python tools/ui-preview/preview.py --all                     every tab an officer sees
    python tools/ui-preview/preview.py roster --style modern     the Modern look (default: Classic, as in the game)
    python tools/ui-preview/preview.py roster --style wartable   a trial look: bronze, wartable, book
    python tools/ui-preview/preview.py roster --scale 1          a small screen: one pixel per unit
    python tools/ui-preview/preview.py roster --member           as a plain member
    python tools/ui-preview/preview.py roster --after "AmazingHub.RosterFrame.tabs[3]:Click()"

Writes into build/ui-preview/ (or --out): <name>.png (needs Chrome or Edge), <name>.html (open in any browser;
hover a part to see its frame), <name>.txt (Lua errors and layout problems). Exit code 1 when the hub raised an
error. Needs `pip install lupa` (as the tests). How it works and its limits: tools/ui-preview/README.md.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import browser  # noqa: E402
import checks  # noqa: E402
import hub  # noqa: E402
import page  # noqa: E402

DEFAULT_OUT = hub.ROOT / "build" / "ui-preview"
ALL_TABS = ["home", "roster", "raids", "loot", "recipes", "bank", "guild", "groups", "management", "ledger", "settings"]


def report(name: str, opt: hub.Options, scene: hub.Scene, problems: list[dict]) -> str:
    lines = [f"Amazing Hub preview: {name}",
             f"tab {opt.tab}" + (f" > {opt.sub}" if opt.sub else "") +
             f", window {opt.width or 'default'} x {opt.height or 'default'}, "
             f"{'member' if opt.member else 'officer'}{', with AmazingHubDev' if opt.dev else ''}, "
             f"{opt.style} look, {opt.scale:g} px per unit",
             f"{len(scene.items)} parts drawn",
             "", f"LUA ERRORS ({len(scene.errors)})"]
    lines += scene.errors or ["none"]
    lines += ["", f"LAYOUT PROBLEMS ({len(problems)})"]
    lines += checks.summary(problems) or ["none found"]
    lines += ["", "CHAT"] + (scene.chat or ["nothing"])
    if scene.missing:
        lines += ["", "Methods the preview client does nothing for (add them to client.lua if a picture is wrong):",
                  ", ".join(f"{k} {v}" for k, v in sorted(scene.missing.items(), key=lambda kv: -kv[1]))]
    return "\n".join(lines) + "\n"


def run(opt: hub.Options, name: str, out: Path, shot: bool = True, art: Path | None = None) -> tuple[hub.Scene, list[dict], Path | None]:
    out.mkdir(parents=True, exist_ok=True)
    scene = hub.render_scene(opt)
    problems = checks.find_problems(scene)
    html_path = out / f"{name}.html"
    html_path.write_text(page.build(scene, page.Art(out / "art", art)), "utf-8")
    (out / f"{name}.txt").write_text(report(name, opt, scene, problems), "utf-8")
    png = None
    if shot:
        try:
            png = out / f"{name}.png"
            browser.screenshot(html_path, png, page.view(scene)[2:], scale=opt.scale)
        except (FileNotFoundError, RuntimeError) as e:
            print(f"no picture: {e}", file=sys.stderr)
            png = None
    return scene, problems, png


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("tab", nargs="?", default="home", help="feature id: home, roster, raids, loot, recipes, guild, ...")
    ap.add_argument("--sub", help="sub-tab id, as UI:OpenWindow(tab, sub) takes it")
    ap.add_argument("--width", type=int)
    ap.add_argument("--height", type=int)
    ap.add_argument("--screen", default="1600x900", help="screen size, WIDTHxHEIGHT")
    ap.add_argument("--style", choices=sorted(hub.STYLES), default="classic", help="the hub's look (default classic)")
    ap.add_argument("--scale", type=float, default=hub.ttf.SCALE,
                    help="screen pixels per unit (default: the admin's PC; 1 for a small screen)")
    ap.add_argument("--gamma", type=float, default=1.2, help="the game's Gamma setting (default: the admin's PC, 1.2)")
    ap.add_argument("--member", action="store_true", help="a plain member instead of an officer")
    ap.add_argument("--dev", action="store_true", help="also load the admin's AmazingHubDev addon")
    ap.add_argument("--before", action="append", default=[], help="Lua to run before the window opens")
    ap.add_argument("--after", action="append", default=[], help="Lua to run after it opened (clicks, scrolling)")
    ap.add_argument("--all", action="store_true", help="every tab, one picture each")
    ap.add_argument("--name", help="file name without extension (default: tab, sub, size, member)")
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT)
    ap.add_argument("--art", type=Path, help="a folder with the game's own art as .png (not in the repo), drawn in place of "
                                             "the stand-ins")
    ap.add_argument("--no-picture", action="store_true", help="HTML and report only, no browser")
    a = ap.parse_args(argv)
    sw, sh = (int(v) for v in a.screen.lower().split("x"))
    failed = False
    for tab in (ALL_TABS if a.all else [a.tab]):
        opt = hub.Options(tab=tab, sub=a.sub, width=a.width, height=a.height, screen=(sw, sh), member=a.member,
                          style=a.style, scale=a.scale, gamma=a.gamma, dev=a.dev, before=a.before, after=a.after)
        name = a.name if (a.name and not a.all) else "-".join(
            p for p in [tab, a.sub, f"{a.width}x{a.height or 620}" if a.width or a.height else None,
                        "member" if a.member else None, a.style if a.style != "classic" else None,
                        f"scale{a.scale:g}" if a.scale != hub.ttf.SCALE else None] if p)
        scene, problems, png = run(opt, name, a.out, shot=not a.no_picture, art=a.art)
        failed = failed or bool(scene.errors)
        target = png or a.out / f"{name}.html"
        shown = target.relative_to(hub.ROOT) if target.is_relative_to(hub.ROOT) else target
        print(f"{name}: {len(scene.items)} parts, {len(scene.errors)} Lua errors, "
              f"{len(problems)} layout problems -> {shown}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
