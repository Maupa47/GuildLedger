---
name: ui-preview
description: See Amazing Hub's window without the game - render a tab to a picture, look at it, check layout problems, compare before and after a change. Use for any change that touches what the hub shows (UI/, UI/Style/, a feature's panels, texts, sizes, the resize ladder), when the admin asks how something looks, and when the admin hands in in-game screenshots to compare.
---

# Look at the hub's UI without the game

The tool: `tools/ui-preview/` (its `README.md` says how it works and what it cannot show). It runs the real hub
code against a fake client and a made-up guild and writes `build/ui-preview/<name>.png`, `.html` and `.txt`.

## For a UI change

1. **Before you edit**, render what the change touches, at the default size and narrow:
   `python tools/ui-preview/preview.py <tab> [--sub <sub>]` and the same with `--width 600` (and `--member` when
   members see it differently). **Both looks**: Classic is the default, add `--style modern` for the other one. Use `--name before-<tab>` so the after picture does not overwrite it.
2. **Look**: open the `.png` with the Read tool, and read the `.txt` (Lua errors, layout problems).
3. Make the change. Render again with `--name after-<tab>`, look again, fix what looks wrong, repeat.
4. **Done when**: no new Lua error, no new layout problem in the `.txt` against the before report, and the picture
   shows what was asked. Run `python -m pytest tools/tests/test_ui_preview.py -q` too.
5. **Show the admin** the before and after pictures (attach or name the files) and say in plain words what changed.
   The game stays the final word: still write the in-game round (skill `ingame-checklist`), but shorter, since the
   layout was already looked at.

To get to a state: `--after` runs Lua after the tab opened, for example a click
(`--after "AmazingHub.RosterFrame.tabPanels.loot.SelectSub('history')"`), a scroll, or made-up data set before the
window opens with `--before`. Find frame paths by hovering in the `.html` page or in the `.txt` problem lines.

## Reading the picture

- It was compared with the game on 2026-12-15 (README, "Calibrated against the game": what is exact, what is a
  look-alike). Layout, overlaps and cut texts can be trusted in both looks; a problem within 3 px of an edge may not
  show in game, one well past it will.
- Dashed magenta boxes are Blizzard art the repository does not have; grey boxes are icons, the spade is the guild's
  emblem: not bugs. In Classic the letters are a look-alike at the real widths.
- A text squeezed in the Modern look only: the addon probably measured it in the frame it set the font
  (README, the `GetStringWidth` rule). A real bug, but in game it may show only the first time a font is used.
- Dragging the window while a tab is open is not the same as opening at that size: try it with `--after`.
- If the picture looks wrong where the game is surely right (a part missing, at 0,0, or all overlapping), the fake
  client lacks something: the `.txt` lists methods it ignored. Add the method to `tools/ui-preview/client.lua`
  (test fake only, never a claim about the real API: CLAUDE.md hard rule 1) and say so.

## In-game screenshots from the admin

They go in `tools/ui-preview/ingame/` (never committed: real names and chat, hard rule 8). A screenshot pasted into
the chat cannot be saved to a file by Claude: ask the admin to copy the file from the WoW folder's `Screenshots`
folder into `tools/ui-preview/ingame/` instead. Render the same tab, look and window size (README: how to work it out), compare
the two pictures, and fix `client.lua`, `ttf.py` or `page.py` where the preview differs from the game. Never copy a real name from a screenshot
into code, tests or docs.
