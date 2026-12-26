# Website, addon round: instructions

For Claude Code, after the bot round's upload door (phase B6 of `WEB_ROUND_BOT.md`) works: the way from the website
into the game needs a companion that can fetch. The admin's decisions of 2026-12-24 (`DECISIONS.md`, concept decisions
1, 3, 19) are taken. Plan first, show the plan, wait for the go. This round changes saved data and what clients tell
each other: every hard rule applies, rule 6 above all (`shared/schema.md` first, a schema bump with a migration in
Lua, companion and bot, old and new clients in one guild).

**State (2026-12-25):** the admin's go is given ("Go, as recommended"). Step 1 = A1 and A2 is built, with the download half
of phase B6 (`GET /api/drop`, the keys); round W5 passed. Step 2 = A3 is built (`shared/schema.md` 8 "Guild lists"); round
W6 passed. Step 3 = A4 is built and waits for round W7 of `checks/web.md`. The format that holds is
`shared/schema.md` 10, not the sketch in A1. Decided: only up for calendar, orders, polls (A3); wishes did not go into the
game until 2026-12-26 (`checks/wishes.md`).

## What exists

- The hub loads `Inbox.lua` (file 5 of the TOC, "the companion's drop box"), written by nobody today.
  `Features/Web/` reads it in the format of the addon the hub was based on (`CompanionImport.lua`); its tab is hidden.
  Decision 19: keep the drop box, replace the format with our own.
- The website stores sign-ups and plans in the hub's formats (`signups.rec`, `plans.plan`) and puts each change into
  `web.db` `outbox` (`kind` `signup` with `key` = member and `payload` = the record; `kind` `plan` with `key` = week
  and `payload` = the plan) once the admin switches `signup_to_game` and `plan_to_game` on. Until then nothing queues.
- A sign-up an officer entered on the website carries `x` (the officer's name), as in the hub since 0.13.0.
- Website wishes (`web.db` `wishes`: `member, item_id, offspec, at, removed`) and answers (`answers`: `week, raid,
  member, a, at`) are not in the outbox yet: add them in this round with their own kinds.

## What to build

**A1. The drop box in our own format**
- Write the format into `shared/schema.md` first (a new section): one Lua table `AmazingHubInbox = { v = 1, at = …,
  signups = { [member] = { at, off, rec } }, plans = { [week] = { rev, at, by, plan } }, wishes = { … },
  answers = { … } }`, plain data only. The companion writes the whole file from what `GET /api/drop` returns.
- Rule 7 holds: the hub does no file access; the game loads the file because the TOC names it. Rule 3: the file sets
  one global of ours and nothing else.

**A2. What the hub takes from it**
- At load, after `Org` is ready: each entry goes through the same merge as a message from another client. A sign-up
  with a newer `at` replaces; a plan with a higher `(rev, at)` replaces; an older one is ignored. No second merge
  logic. Then it travels on to the guild as any change does, within the budgets of `shared/schema.md` 5b (a full
  drop box after a week away must not flood the channel: queue it like a late joiner's catch-up).
- Only a client that may write the data passes it on: a member's own sign-up from the member's own companion, or any
  of them from an officer's. A plan only from an officer's or raid lead's client.
- Nothing shows in chat (rule 5). The sign-up page says "changed on the website" where `at` came from the drop box.

**A3. More rows on the way up**
- New upload kinds (hub to companion to bot to archive; `shared/schema.md` 8 gets a row each): calendar events,
  craft orders, bank requests and needs, polls, the bulletin. The website then shows the in-game ones beside its own
  (`web/amazing_web/archive.py` reads them; the website's own tables keep the website's rows).
- **Ask** before building: whether the website's craft orders, polls and events should also travel down into the
  hub's own lists in this round, or only up (recommended: only up now; down after the route has run for some weeks).

**A4. The planner**
- The website's builder uses `tools/roster-sim/solver.py`. The hub's Propose also weighs raid hours (`h`) and
  competitive or relaxed (`m`, `w_style`). Bring the Python planner level (in `tools/roster-sim`, then copy it to
  `web/amazing_web/solver.py`; `web/tests/test_raids.py` holds the two equal) and compare both planners on the same
  synthetic sign-ups.

## In-game checks (write them into `docs/dev/checks/web.md` as a numbered round)

At least: a sign-up saved on the website shows in the member's hub after their next login with the companion, and
in an officer's hub; a newer in-game sign-up is not replaced by an older website one; a plan published on the
website appears as published in the hub with the same revision; a client on the old version neither breaks nor
drops the new fields (two-client round, as RX); the drop box of a long absence does not flood the guild channel.

## After it works

The admin switches on `signup_to_game` and `plan_to_game` (website `/admin`), and the notes on the website's sign-up,
wishlist and builder pages that say "the game learns it with the addon round" are removed (`templates/signup.html`,
`wishlist.html`, `builder.html`).
