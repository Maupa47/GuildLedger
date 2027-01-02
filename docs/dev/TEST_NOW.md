# Tests before the first raid (Friday 2026-12-11): raid roster and loot

**Done:** every row ok (admin, 2026-12-24: "tested the addon over the last few days and everything worked"; not
reported row by row; the rounds they point to are in `archive/checks-done-2026.md`).

Write after "Result:" `ok`, or what you saw instead. The codes in brackets are the rows in the check lists
(`docs/dev/checks/`; until cleanup C5 one file, INGAME_TESTS.md).

## 0. Install (5 minutes)

1. Close WoW completely.
2. PowerShell, in the GuildLedger folder: `powershell -ExecutionPolicy Bypass -File tools\install.ps1 -Copy`
3. Start WoW, log in on your officer character. Keep BugSack on: after each part, note any Lua error.

Your helper needs the same version: send them `dist\Amazing-Forever-Guild-Pack-0.9.4.zip`. They close WoW, unpack it
into `World of Warcraft\<Forever folder>\Interface\AddOns`, replace everything, and start WoW.

## A. Alone (20 minutes)

### Raid roster

**A1. Sign-up (O2).** Raids > Organisation > My sign-up: change one day, **Save**. Type `/reload`, open it again.
Expect: "Saved. You are an officer: your sign-up is in your own list."; after the reload your choices are still there.
- Result: ok (admin, 2026-12-24)

**A2. Planning (RE-4, RE-8e).** Raids > Organisation > Planning, click **This week, from Wed 09.12** (it opens on next
week). Expect: the sign-ups in numbers; each row of the list says "signed up" and a date; the list is readable, nothing
cut off. If somebody offers to lead: **Approve lead**.
- Result: ok (admin, 2026-12-24)

**A3. Propose (RE-5, O4-2).** Draft, **This week**, **Fresh**, **Propose**. Only you see a draft. Expect: "Solving ...",
then one card per raid with a lead, tanks and healers. No raid can form without a tank, a healer and
9 of 10 people on one night: if there is none, write that down.
- Result: ok (admin, 2026-12-24)

**A4. Change the draft (O4-3 to O4-5).** Click a seat > **Take out**. **Add ...** > pick somebody. Click them > **Pin
here**. **Propose again (pins kept)**. Expect: the pinned one is still in that raid.
- Result: ok (admin, 2026-12-24)

**A5. Publish (O4-6). The whole guild sees this: only when you like the draft.** Press **Publish**, confirm. Expect:
"Published ..."; the raid is in This week and in Guild > Calendar on its night.
- Result: ok (admin, 2026-12-24)

### Loot

**A6. The windows (RE-1).** Settings > Diagnostics > Test functions: the loot popup, the loot table, the roll window.
Expect: each opens; the popup's buttons say "MS · 30" and "OS · 20".
- Result: ok (admin, 2026-12-24)

**A7. Rules and settings (RE-2, RE-3).** Loot > Rules: your points and the rules in plain words. Loot > Points > Account
settings: per boss 10, per raid 20, start 30, cap 90, per item 30, and both switches at the bottom ticked.
- Result: ok (admin, 2026-12-24)

**A8. Points by hand (part of L5-4).** Loot > Points: Who = yourself, reason Other, 5 points, **Award**; then **Charge** 5.
Expect: +5, then -5, both in the history; you end where you started.
- Result: ok (admin, 2026-12-24)

**A9. Only if you have an alt in the guild (L5-1 to L5-5).** Log in once on the alt, then on the main. On the main:
`/amazing myalts`, **Link**. Loot > Points > **Alts**, **Confirm** beside the alt. Award the alt 5 points, then charge 5.
Expect: the main's points move; the alt has no row of its own.
- Result: ok (admin, 2026-12-24)

## B. With one helper (20 minutes)

The helper: a guild member, best a level 60 who is not an officer and has a **surname**.

### Raid roster

**B1. Their sign-up reaches you (O2-5).** Helper: My sign-up, change a day, **Save**. Wait up to five minutes.
Expect: they see "Saved. Received by <your name> ..."; you see them in Planning. Helper has no Planning, Draft or Raid
night button.
- Result: ok (admin, 2026-12-24)

**B2. Answers (O4-7 to O4-10). Needs A5, and the helper seated.** Helper: This week > **Can't make it**. Expect: you see
under This week that the seat is open, with **Put in ...**. Then helper: **I'll be there**.
- Result: ok (admin, 2026-12-24)

### Loot

Form a party, you as leader and **Master Looter**. Take two cheap **tradeable** green items (bind on equip).

**B3. A roll (RE-6, RE-7).** Alt + click an item in your bag, or loot one. **Open Roll**. Helper presses **MS**. You:
**End now**, **Award**. Expect: the helper got the popup without setting anything; the line above Award names the price;
they lose 30 points. Write down: did the item go over by itself, or by trade?
- Result: ok (admin, 2026-12-24)

**B4. The trade (RE-8a).** If it goes by trade: open a trade with the helper. Expect: the item is already on your side.
If not, put it in by hand and write it down.
- Result: ok (admin, 2026-12-24)

**B5. Undo (RE-8).** **Undo last award.** Expect: the helper's 30 points are back. Trade the item back.
- Result: ok (admin, 2026-12-24)

**B6. The -30 limit (RE-8c).** Loot > Points: **Charge** the helper until they have -1 (write down how much: ___).
**Open Roll**; helper answers MS, then OS. Expect: MS is refused ("not in this roll (-1 points; needs 0)"); OS is in the
table. **Cancel** the roll, then **Award** the same number of points back.
- Result: ok (admin, 2026-12-24)

**B7. Nobody wants it (L3-7).** Open a roll, helper does not answer, **End now**. Expect: "Nobody asked ..." and a button
**To the guild bank** instead of Award. Do not click it; close the table.
- Result: ok (admin, 2026-12-24)

## C. In a dungeon (any time before Friday)

**C1. Fight errors (RE-8b).** In a fight, point at your buffs, your spells and the enemy. Expect: no Lua error.
- Result: ok (admin, 2026-12-24)

**C2. Drops (RE-8d).** Kill a boss, loot something green or better. Expect: after a minute it is in Loot > Items (since 2026-12-31: Loot > Wishlists, raid items only) under
that boss, for you and for the helper.
- Result: ok (admin, 2026-12-24)

## D. Friday, in the raid

RE-9 to RE-19 (now in [archive/checks-done-2026.md](archive/checks-done-2026.md), "Raid evening"): they need a real raid.

## C. The list of 2026-12-09

You and your helper both need the new zip. "guest" = helper outside the guild, in a raid with you (you lead).

**C1. Double entries.** Loot > Points. Expect: every player once.
- Result: ok (admin, 2026-12-24)

**C2. Points move.** In the raid: Award raid 5. Expect: your own number and the helper's go up by 5, still one row each.
- Result: ok (admin, 2026-12-24)

**C3. Guest sees it.** Helper: Loot > Rules within 20 seconds. Expect: the new number. Roll an item: the helper's window
says "Points: N."; your loot table says "You have N points" at the top.
- Result: ok (admin, 2026-12-24)

**C4. Names.** Loot > Points, click Who: the raid is listed; type three letters of a guild member: listed. The same in
Loot > Rules for Disenchanter and Bank character. A made-up name is refused.
- Result: ok (admin, 2026-12-24)

**C5. Resize.** Drag the window's corner until it folds to the bar, let go. Expect: it stays where it is.
- Result: ok (admin, 2026-12-24)

**C6. Raid card.** Put the helper into a published raid. Expect on their screen within about 30 seconds: "You have a
seat"; OK closes it and it does not come back. They press Can't make it: you get a card.
- Result: ok (admin, 2026-12-24)

**C7. Discord.** Bottom bar > Discord. Expect: the link, already marked; Ctrl+C copies it.
- Result: ok (admin, 2026-12-24)

**C8. Map.** Expect: no dot of your own on the world map. Guild chat: alt tags as [Name].
- Result: ok (admin, 2026-12-24)

**C9. Raids without a lead.** My sign-up: the box "Reserve raid lead" saves and survives `/reload`. With no approved lead
(Planning > Remove lead): Draft > **Propose** still makes a raid; its card says "Lead: name (reserve)", or "none yet".
Raids has no Sessions page, Loot > History no Equity button.
- Result: ok (admin, 2026-12-24)

**C10. Closed night.** Draft, **This week**, click today's date next to "No raids on" (it turns gold), **Propose**.
Expect: no raid today; a raid moved to today by hand is marked "the night is closed".
- Result: ok (admin, 2026-12-24)

**C11. Who is left out.** Draft, a week with a draft, scroll below the raid cards.
Expect: a red "No raid at all this week: N" with one name and reason per line (or a green line if everyone has a raid), then "No 10-man (Barrow Deeps) for N" and "No 20-man (Hyjal Summit) for N" with names; accepted guests appear marked [guest]. Take someone out of their only raid: they appear in the red list.
- Result: ok (admin, 2026-12-24)

**C12. Data editor (you only).** Type `/amzfix`. A window "Fix data (developer only)" opens with buttons Craft orders, Points, Loot history, Drops seen, Raid sessions, Raid stats, Guild bank, Everything (fields).
1. Craft orders: an open order has **Cancel**; press it. Expect "Cancelled for everyone."; a second officer sees it cancelled.
2. Points: Name `<a test character>`, Points `1`, **Add/take**. Expect "Booked." and the standing one higher on a second officer's PC. Then press **Reverse** on that log line: back to the old value.
3. Loot history: **Fields** on a row, change `itemName`, press **Set**: the hub's loot history shows the new name.
4. Everything (fields): **Open** a table, **Up** goes back.
Expect no Lua errors.
- Result: ok (admin, 2026-12-24)

**C13. Raids only for those seated.** With a published plan in which you have no seat: open the hub's calendar (Guild > Calendar).
Expect: the planned raids are not in the month view, not as "next raid" on the dashboard; Raids > Organisation > This week still shows "The whole plan" (you are an officer). A member without a seat sees no raid events and no other rosters; a seated member sees their raid and can answer.
- Result: ok (admin, 2026-12-24)

**C14. Date order and the short alt tag.** Draft and This week: raids run from the earliest night to the latest (left to right, top to bottom). Settings > Chat: "Short tag" is ticked. In guild chat a main shows [M], an alt the main's name in brackets (also for alts only on the Loot > Points > Alts list).
- Result: ok (admin, 2026-12-24)

**C15. Officers are ranks 0 to 3.** Log in on the guild master, wait 20 seconds. A rank 2 or 3 player (with 0.9.5) opens the hub: they see Raids > Organisation > Draft and Planning, Loot officer settings. Settings (officer page): the officer ranks show 0 to 3.
- Result: ok (admin, 2026-12-24)
