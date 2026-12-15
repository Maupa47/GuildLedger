# UI preview: Amazing Hub without the game

Runs the real GuildLedger and Amazing Hub files outside WoW, opens a tab of the hub's window, and saves what it
shows as a picture. Claude Code uses it to look at a UI change before and after, without starting the game
(skill `.claude/skills/ui-preview`). Decided by the admin on 2026-12-15 (`docs/dev/DECISIONS.md`).

```
python tools/ui-preview/preview.py roster                 the Roster tab, default window (1000 x 620)
python tools/ui-preview/preview.py raids --width 600      a narrow window (the resize ladder)
python tools/ui-preview/preview.py loot --sub accounts    a sub-tab (the ids UI:OpenWindow takes)
python tools/ui-preview/preview.py --all                  every tab an officer sees
python tools/ui-preview/preview.py roster --member        as a plain member (rank 5)
python tools/ui-preview/preview.py roster --after "..."   Lua run after the tab opened: clicks, scrolling, data
```

Output in `build/ui-preview/` (not committed): `<name>.png` the picture, `<name>.html` the same page (open it in a
browser; hovering a part shows its frame path), `<name>.txt` the Lua errors met and the layout problems found
(text cut off, texts on top of each other, parts outside the window or past a scroll area's edge).

Needs: Python 3.11+, `pip install lupa` (the tests use it too), and Chrome or Edge for the picture (found by
itself; else set `UI_PREVIEW_BROWSER` to the browser's full path). Without a browser the HTML and the report are
still written. Nothing else is installed; the tool never touches the person's own browser profile.

## How it works

1. `client.lua`: a fake client that remembers every frame's anchors, size, text, font, colours, backdrop and
   texture, and places them with the game's anchor rules (scroll frames and clipping included). Events, timers and
   `OnShow`/`OnSizeChanged` run as in the game, simplified.
2. `world.lua`: a made-up player (Testa, an officer) and guild (40 members, `Member01` to `Member40`): synthetic,
   CLAUDE.md hard rule 8. `--before` code can change it (`PREVIEW_WORLD`).
3. `hub.py`: loads the addons in TOC order under Lua 5.1, fires the login events, opens the window (on Now first,
   as a player does), then the tab, and lists every visible part with its place on the screen.
4. `ttf.py` measures text with the real IBM Plex font files; `tga.py` turns the hub's `.tga` art into `.png`;
   `page.py` draws the parts as one HTML page in the game's order; `browser.py` screenshots it headless.
5. `checks.py` finds layout problems in the same list.

Tests: `tools/tests/test_ui_preview.py` (part of the normal test run, no browser needed).

## What it cannot show (the in-game check stays the final word)

- **Blizzard art**: atlases, `Interface\...` textures, class and item icons are dashed magenta stand-ins with
  their name. The Forever metal frame (`UI/Style/`) is not drawn. The hub's own art and fonts are exact.
- **The game's own font** (Friz Quadrata, used only with the "game font" setting and Blizzard templates): IBM Plex
  Sans stands in.
- **Text widths** come from the same font files, but the game's renderer can differ by a pixel or two on long lines;
  a problem within 2 px of its edge is worth a look in game.
- **Hover, pushed and animated states** show only when `--after` code sets them; tooltips only when opened.
- **The fake client** is simplified: a method it does not know does nothing (listed at the end of the report). A
  picture that looks wrong where the game is right usually means `client.lua` needs that method.
- It is a test fake: that something works here says nothing about the real API (CLAUDE.md hard rule 1).

## In-game reference screenshots

To compare with the game, the admin puts screenshots in `tools/ui-preview/ingame/` (the game saves them in the
`Screenshots` folder inside the WoW folder, Print Screen key). That folder is **never committed** (`.gitignore`):
real screenshots show real names and chat (hard rule 8). Name them like the preview: `roster.jpg`,
`raids-600.jpg`. Claude compares the two pictures and adjusts `client.lua` where the preview is wrong.
