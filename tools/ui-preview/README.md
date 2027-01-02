# UI preview: Amazing Hub without the game

Runs the real GuildLedger and Amazing Hub files outside WoW, opens a tab of the hub's window, and saves what it
shows as a picture. Claude Code uses it to look at a UI change before and after, without starting the game
(skill `.claude/skills/ui-preview`). Decided by the admin on 2026-12-15 (`docs/dev/DECISIONS.md`).

```
python tools/ui-preview/preview.py roster                 the Roster tab, Classic look, default window (1000 x 620)
python tools/ui-preview/preview.py roster --style book    a look on trial: bronze, wartable, book (--art DIR: a folder with the game's art as .png)
python tools/ui-preview/preview.py roster --style modern  the Modern look: look at both for every UI change
python tools/ui-preview/preview.py raids --width 600      a narrow window (the resize ladder)
python tools/ui-preview/preview.py loot --sub accounts    a sub-tab (the ids UI:OpenWindow takes)
python tools/ui-preview/preview.py --all                  every tab an officer sees
python tools/ui-preview/preview.py roster --member        as a plain member (rank 5)
python tools/ui-preview/preview.py raids --scale 1        as on a small screen (1 pixel per unit; text runs wider)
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
4. `ttf.py` measures text as the game does: from the IBM Plex font files, or from the game font's measured widths; `tga.py` turns the hub's `.tga` art into `.png`;
   `page.py` draws the parts as one HTML page in the game's order; `browser.py` screenshots it headless.
5. `checks.py` finds layout problems in the same list.

Tests: `tools/tests/test_ui_preview.py` (part of the normal test run, no browser needed).

## Calibrated against the game (2026-12-15)

Compared with twelve screenshots from one PC (the reference PC): Now, Roster, Raids, Loot > Rules, Settings > Interface
and a narrow Raids window, each in both looks. Client 1.60.1, pack 0.11.0, the hub's UI scale 110 %, the game's Gamma
1.2. Window sizes in units: Classic 1168 x 839 and 632 x 812, Modern 1135 x 895 and 658 x 849.

**How close it is.** Every text was searched for in the matching screenshot, and each picture's own cutting offset taken
out. What was found (2026-12-15, 1.98 pixels per unit):

| | Texts compared | Half of them within | 9 of 10 within | Worst |
|---|---|---|---|---|
| Modern | 360 | 1 px | 2 px | "Server time" in the footer: 5 px |
| Classic | 210 | 1 px | 2 px | 5 px |

Not in the table: the main tabs (below), labels that showed another choice in the screenshot, and texts not found
(other names and numbers; in Classic also because the letters are a look-alike: half to three quarters of the texts of
Settings, Raids and Loot were found, a quarter to a third of Now and Roster).

**Open gap: the row of main tabs.** The game sets it slightly wider, and it adds up to the right: 4 to 5 px at the last tab
in Modern, 9 px (4.5 units) in Classic. Cause not found (a fraction of a unit in the width of each label). So whether the
last tab still fits or folds into "»1" can be wrong by about 5 units of window width.

**What was measured, and is built in:**

| Rule | Where |
|---|---|
| 1.98 screen pixels per unit in the hub's window on the reference PC (`--scale`; every hairline is 2 px there) | `ttf.SCALE` |
| A font size becomes a whole number of pixels; each letter takes its width rounded down, plus 1 px. So text is 2 to 10 % wider than the font file says, most at small sizes and on small screens | `ttf.py` |
| A line of text is as high as its font size, nothing added | `ttf.line_height` |
| **A text that just got an addon's font may be measured with the game font's width** (`GetStringWidth`). Code that sizes a button once, right after setting the font, can make it too narrow (Modern only: Classic uses the game's font). Seen on the footer links and the Settings sub-tabs right after switching to Modern; later the same day they were right by themselves, so it is probably only the first use of a font after the game or the interface starts (not proven). The preview always draws the bad case | `client.lua` |
| Two anchors that ask for two different middles (LEFT on a title, RIGHT on the page): the first one counts. Seen on one part only (the Classic section bars) | `client.lua`, `rect` |
| Sliced art (`SetTextureSliceMargins`) in a box smaller than its picture is drawn smaller as a whole: factor box / picture, the smaller side, at most 1. A 1 px line can vanish that way. Fits the four heights measured (a widget, a stat box, two buttons) | `page.py`, `_texture` |
| Screenshot colours = the written colours to the power of 1/Gamma (`--gamma`) | `page.py`, `build` |
| Sizes of Blizzard's atlases, from `/amazing style probe` (build 1.60.1.71346); the few it lacks are guesses, marked there | `world.lua`, `ATLAS` |

**How far to trust it:**

| | Trust |
|---|---|
| Positions, sizes, what overlaps, what is cut, wrapping, scroll bars | **high**, in both looks; within 3 px of an edge, look in the game |
| Modern: fonts, colours, lines | **high**: the hub's own files |
| Classic: page, cards, buttons, section bars, footer | **high**: the hub's own art, drawn with the measured rules |
| Classic: letter *shapes* | a look-alike (Candara or IBM Plex Sans): Blizzard's font is not in the repository. The *widths* are measured; J K Q V X Z q and signs not in the screenshots are estimates |
| Classic: metal frame, medallion, tabs, tick boxes, search field, scroll bars, red buttons | look-alikes in measured colours and sizes: right place and size, not the real art |
| Class, item and spell icons, guild emblem | a plain box; a spade for the emblem |
| Any other Blizzard art | a dashed magenta box with its name |
| Letters look a little bolder than in game | the browser's smoothing, not the addon |
| `--scale 1` (a small screen at 100 %) | the same rules, **not compared with a screenshot** |
| Tabs, sub-tabs and popups not listed above | drawn with the same rules, not compared one by one |
| Arial Narrow and other game fonts | drawn and measured as the main game font |
| Hover, pushed and animated states, tooltips | only when `--after` code sets them |

The fake client is a test fake: a method it does not know does nothing (listed at the end of the report), and that
something works here says nothing about the real API (CLAUDE.md hard rule 1). The in-game check stays the final word.

**The window opens at the size asked for**, as at a player's saved size. Dragging it while a tab is open is another
path and has its own faults: `--after "AmazingHub.RosterFrame:SetSize(1168, 839)"`.

## In-game reference screenshots

To compare with the game, the admin puts screenshots in `tools/ui-preview/ingame/` (the game saves them in the
`Screenshots` folder inside the WoW folder, Print Screen key). That folder is **never committed** (`.gitignore`):
real screenshots show real names and chat (hard rule 8). Name them by look and tab: `classic-roster.png`,
`modern-raids-narrow.png`. Cut to the hub's window is best, at full size (PNG: the game's own JPG blurs thin lines).
To compare: work out the window's size in units (pixels / 1.98 on the reference PC), render with that `--width`
and `--height`, put the two side by side, and fix `client.lua`, `ttf.py` or `page.py` where the preview is wrong.
Worth doing again after a client patch that changes fonts or art.
