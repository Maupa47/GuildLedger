# Cleanup baseline (phase C0)

The state before the cleanup, to compare every later commit with (docs/dev/cleanup-instructions.md section 4).
Measured on 2026-12-10 at the tag `pre-cleanup` = commit `7cfb7f8` (pack 0.9.6, which is 0.9.5 plus "officers are guild ranks
0 to 3"); Windows 11, Python 3.12.10, pytest 9.0.3, lupa 2.8.

## The whole suite

`python -m pytest addon/tests companion/tests bot/tests tools/tests -q`

- At `pre-cleanup`: **451 passed, 1 warning**, none skipped.
- With this phase's load test (`addon/tests/test_toc_load.py`, 7 tests): **458 passed, 1 warning**.
- `test_hub_matches_the_script`: **PASSED** (not skipped; `vendor-ref/GuildOS` is checked out at `1f9fa9d`). CI skips it.
- CI (GitHub, Linux, Python 3.12) with this phase: **457 passed, 1 skipped, 1 warning** (the skip is that check).

Noise on this PC that is not a failure: "Windows fatal exception: code 0xe24c4a02" (LuaJIT's own way to raise an error,
printed by pytest's fault handler; gone with `-p no:faulthandler`), and a `PermissionError` for `pytest-current` after the
summary line.

## The hub checks, by name

Compare with `python addon/tests/hub_baseline.py`: about 30 seconds, must say "same as the baseline". A check deleted
together with its module shows as "before:" and is named in the commit message; then `--write` stores the new state.
Nothing else may differ. (C3 step 2 moves the scripts: `results()` in that file needs the new folder then.)

145 pass, 34 fail as expected, 10 belong to the developer addon, 3 are not checks: 192 scripts.

What the numbers hide:

- A check stops at its **first** failure; what stands after it is not tested. So the 34 expected failures (two of them
  large: `window-shell.lua`, `settings-panel.lua`) say little about what comes after that line.
- `no-brutus.lua` passes although EXPECTED_FAIL lists it. `groups-panel.lua` is in both lists and fails both ways.
- `settings-panel-forever.lua` and `window-shell-forever.lua` are never run: `test_upstream_checks` skips a file without
  the word "checks", and these two only call the check of the same name in the other style. `roster-import.lua` is a tool.

<!-- hub checks -->
```text
dev only       discipline.lua  without: FAIL: the whisper leaves on the click | with: pass
dev only       groups-panel.lua  without: FAIL: Whisper opens a whisper to the leader | with: FAIL: Whisper opens a whisper to the leader
dev only       groups.lua  without: FAIL: and one line in guild chat: nil | with: pass
dev only       guild-bank-panel.lua  without: FAIL: cleanup opens | with: pass
dev only       guild-bank.lua  without: hub-checks/guild-bank.lua:811: attempt to index upvalue 'CLr' (a nil value) | with: pass
dev only       mod-alerts-ui.lua  without: hub-checks/mod-alerts-ui.lua:97: attempt to index local 'M' (a nil value) | with: pass
dev only       mod-alerts.lua  without: hub-checks/mod-alerts.lua:74: attempt to index local 'M' (a nil value) | with: pass
dev only       mod-away.lua  without: hub-checks/mod-away.lua:77: attempt to index local 'M' (a nil value) | with: pass
dev only       mod-flood.lua  without: hub-checks/mod-flood.lua:71: attempt to index local 'M' (a nil value) | with: pass
dev only       newcomer.lua  without: hub-checks/newcomer.lua:72: attempt to index local 'M' (a nil value) | with: pass
expected fail  addon-reminder.lua  FAIL: an offline member is not whispered
expected fail  alliance-link.lua  FAIL: the channel's lines get a filter
expected fail  alt-sync.lua  FAIL: a broadcast from 1.38.0 or before is a client before #424
expected fail  chat-click.lua  FAIL: Forever: the first whisper goes out in the click
expected fail  client-detection.lua  FAIL: web is listed and allowed on TBC Anniversary
expected fail  command-settings.lua  FAIL: and says who has them
expected fail  compat-core.lua  FAIL: a whisper to one officer keeps its target
expected fail  crafts-tab.lua  FAIL: taken, while Bob brings the materials: Whisper, or Give back
expected fail  dashboard-countdown.lua  FAIL: and the rest of the cards
expected fail  dashboard-layout.lua  FAIL: amazinghub: the guild's ad, its colour codes taken out (member text)
expected fail  dashboard-recruit.lua  FAIL: module on: a member who never chose sees the ad and is offered to help; helping is opt-in (#150)
expected fail  engagement-panel.lua  FAIL: the Engagement tab registers its repaint
expected fail  gossip.lua  FAIL: a whisper that came back is a yes
expected fail  guild-chat.lua  FAIL: a line of /g is kept: who said it, their class, what and when
expected fail  guild-finder.lua  FAIL: and the whisper opens addressed to them
expected fail  launch-flags.lua  FAIL: and so is the founding
expected fail  lfg-board.lua  FAIL: the box starts ticked
expected fail  probe-channel.lua  FAIL: the first message goes through the channel inside the command, with the key press behind it
expected fail  recruit-channels.lua  FAIL: the English names saved before post to the French channels of that kind
expected fail  recruit-module-off.lua  FAIL: the stub is a member with the module on
expected fail  recruit-network.lua  FAIL: somebody outside the guild still gets it
expected fail  recruiting-layout.lua  FAIL: Enable switches recruiting on (db.recruitment.enabled)
expected fail  retail-namesakes.lua  FAIL: the whisper goes to Zed-Gallywix, never to this realm's banned Zed, and greets him by name
expected fail  retail-stats.lua  FAIL: retail's sheet: HP, the primary stat, stamina and the four ratings in percent (HP=500000 AGI=9000 STA=40000 Crit=30.0% Haste=15.5% Mastery=30.2% Vers=6.0%
expected fail  roster-columns.lua  FAIL: nothing stored reads as the old eight, Member aside
expected fail  roster-table.lua  FAIL: the default header is the old eight: name,level,class,rank,avgIlvl,lastSeen,professions,zone,race
expected fail  secret-values.lua  hub-checks/secret-values.lua:179: no handler registered
expected fail  settings-panel.lua  FAIL: Settings still has the "Show welcome again" button
expected fail  site-night.lua  FAIL: hidden: Cy is told it, alone, and once
expected fail  startup-isolation.lua  FAIL: the member stage and the officer stage each keep their own record
expected fail  trade-icons.lua  FAIL: both channels get the post
expected fail  whisper-not-found.lua  FAIL: CommSystem whispers a guildmate, chunk by chunk
expected fail  whisper-queue.lua  FAIL: a chat line too
expected fail  window-shell.lua  FAIL: /amazing and /amazing open the window, and no other command does (#120)
not a check    roster-import.lua
not a check    settings-panel-forever.lua
not a check    window-shell-forever.lua
pass           achievements-layout.lua
pass           alliance-bans.lua
pass           alt-autodetect.lua
pass           alt-departure.lua
pass           analytics-filter.lua
pass           analytics-tabs.lua
pass           attendance-parity.lua
pass           birthdays.lua
pass           bulk-actions.lua
pass           bulletin-expiry.lua
pass           call-to-arms.lua
pass           chat-probe.lua
pass           cjk-font.lua
pass           coalesce.lua
pass           comm-trust.lua
pass           commands-in-ui.lua
pass           commands-ui-click.lua
pass           companion-payload.lua
pass           companion-talents.lua
pass           compat-guard.lua
pass           core-detect.lua
pass           core-guests.lua
pass           core-import.lua
pass           core-owner.lua
pass           core-paste.lua
pass           core-receipt.lua
pass           core-sizes.lua
pass           core-tree.lua
pass           craft-orders.lua
pass           craft-tooltip.lua
pass           dashboard-chat.lua
pass           date-names.lua
pass           dialog.lua
pass           dungeon-log.lua
pass           event-kinds.lua
pass           event-ranks.lua
pass           fit-to-plan.lua
pass           font-glyphs.lua
pass           forever-components.lua
pass           forever-keys.lua
pass           forever-payload-keys.lua
pass           forever-progression.lua
pass           forever-raid-data.lua
pass           forever-raid-keys.lua
pass           forever-skin.lua
pass           forever-spec.lua
pass           founding.lua
pass           game-calendar-compat.lua
pass           game-calendar.lua
pass           game-font.lua
pass           guild-achievements.lua
pass           guild-block.lua
pass           guild-rules.lua
pass           item-tooltip.lua
pass           join-requests-ui.lua
pass           join-requests.lua
pass           journal-delivery.lua
pass           journal-layout.lua
pass           journal.lua
pass           json-decode.lua
pass           label-column.lua
pass           layout-ladder.lua
pass           layout-tabs.lua
pass           level-cap.lua
pass           libserialize-private.lua
pass           locales.lua
pass           localized-messages.lua
pass           look.lua
pass           loot-attendance.lua
pass           loot-click.lua
pass           loot-contract.lua
pass           loot-cores.lua
pass           loot-council.lua
pass           loot-exceptions.lua
pass           loot-points.lua
pass           loot-rare.lua
pass           loot-responses.lua
pass           loot-rule.lua
pass           loot-undo.lua
pass           loot-window.lua
pass           member-history.lua
pass           member-keys.lua
pass           minimap-dots.lua
pass           no-brutus.lua  (listed in EXPECTED_FAIL)
pass           note-dates.lua
pass           officer-call-alt-tag.lua
pass           officer-notes.lua
pass           officer-ranks-ui.lua
pass           officer-ranks.lua
pass           officer-sheet.lua
pass           penalties.lua
pass           probe.lua
pass           professions-panel.lua
pass           professions.lua
pass           public-note.lua
pass           raid-merge-loop.lua
pass           raid-owner.lua
pass           raid-plan.lua
pass           raid-prompt.lua
pass           raid-start-ui.lua
pass           raid-start.lua
pass           readiness-forever.lua
pass           recruit-beacon.lua
pass           recruit-engagement.lua
pass           recruit-inbox.lua
pass           repeating-events.lua
pass           reset-week.lua
pass           retail-absent.lua
pass           retail-alliance-spec.lua
pass           retail-attendance.lua
pass           retail-classes.lua
pass           retail-consumables.lua
pass           retail-core.lua
pass           retail-gear.lua
pass           retail-keys.lua
pass           retail-leftovers.lua
pass           retail-loot-council.lua
pass           retail-loot.lua
pass           retail-mplus.lua
pass           retail-points.lua
pass           retail-professions.lua
pass           retail-raids.lua
pass           retail-rail.lua
pass           retail-site.lua
pass           retail-spec.lua
pass           retail-wishlist-panel.lua
pass           retail-wishlist.lua
pass           signup-role.lua
pass           site-events.lua
pass           site-loot.lua
pass           site-source.lua
pass           stored-names.lua
pass           style.lua
pass           tabard.lua
pass           trade-council-ui.lua
pass           trial-guild.lua
pass           trial-panel.lua
pass           utf8-cut.lua
pass           version-notice.lua
pass           visual-fundamentals.lua
pass           web-raid-calendar.lua
pass           welcome-claim.lua
pass           welcome-many.lua
pass           welcome-text.lua
pass           who-name.lua
```
<!-- /hub checks -->

## Section 3 of the instructions, recounted

Holds: 192 check scripts, 61,068 lines; 36 EXPECTED_FAIL, 10 DEV_ONLY; 51 EXTRAS; 48 Lua files, 3 data files and 11 `.tga` in
`addon/hub-extra`, all 62 identical to their copies (item 2); 6 PATCHES_ALL, 54 files patched; 10 translation files; 25
checks load `CompanionImport`; the four large files of question C; `CLAUDE.md` 45 KB.

Differs:

| Item | Instructions | Now |
|---|---|---|
| 1 | 193 patches | 194 (0.9.6 added one) |
| 1 | most patched: PointsPanel 12, LootWindow 11, Core 10 | PointsPanel 14, LootWindow 12, Core 11, and `tools/style.lua` 11 |
| 10 | `docs/dev` 640 KB | 667 KB without `archive/` and `compat-runs/`, 758 KB with them |
| 5 | about 35 unused GuildOS files | 35 named in HUB_AUDIT (with `AllianceLink`), plus the recruiting group's screens |
| C4a 3 | `test_hub.py` 70 KB | 78 KB |
| C4b 1 | about 20 places where our files wrap a hub function | **about 90**: 65 by a plain search (a few wrap our own functions), and some 28 through `wrap()` in `LootPack.lua`. C4b is larger than planned |

## For later phases (found by the review of C0)

- C1: the lint hook's draft (appendix A.4) runs `luacheck` by name; on Windows an installation as `.bat` is not found that
  way. Run the path `shutil.which` returned.
- C2: if a raid fix reaches `main` while C2 is open, "`git diff pre-cleanup` shows comment lines only" cannot hold. Compare
  with `git diff main...HEAD -- addon/AmazingHub` then.

## The load test and its limit

`addon/tests/test_toc_load.py` loads every file of every `.toc` in order: each addon alone, the pack as a member, the pack
with AmazingHubDev. The stub carries all files; nothing is skipped.

It sees a missing file and a file that fails without another one. It does **not** see a file that skips itself when
something is not there yet: of 11 hub files moved to the end of the order for a trial it noticed 5 (`Compat`, `Data`,
`Helpers`, `FeatureRegistry`, `Org`) and not `LootPack`, `PackTweaks`, `ItemDB`, `StyleKit`, `Points`, `LootMaster`. So C4a's
test that the order of file names stays the same is needed as well.
