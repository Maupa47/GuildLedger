---
name: ingame-checklist
description: Write the in-game checks for a change in the admin's wording (numbered, click by click, with the expected result) and put them in docs/dev/checks/<feature>.md. Use after any change the game, Discord or an officer's PC must confirm, and when the admin pastes check results back.
---

# In-game checks for a change

Sources: `docs/dev/checks/README.md` (where rounds live), `docs/dev/SMOKE_TEST.md` (the 15-minute round),
`CLAUDE.md` "Testing and releasing". The admin does not read code: every step says where to click and what to see.

## Writing a round

1. **Which file**: the feature's `docs/dev/checks/<feature>.md` (`Features/<Name>` → its file; new feature → new
   file plus a row in `docs/dev/checks/README.md`). Check ids repeat across files: pick a prefix not used in that
   file (search `docs/dev/checks/` and `docs/dev/archive/checks-done-2026.md` for it first).
2. **Heading**: `## <Feature> <ID>: <what changed in plain words> (<date>)`.
3. **Before the table**, the set-up: `.\tools\install.ps1 -Copy` and restart the game (the AddOns folder holds
   copies, not the repository), `/console scriptErrors 1` or BugSack. A first check that proves the new build is
   loaded when one exists (for example `/amazing probe` event count, or a visible change).
4. **Table** `| # | Do | Expect |`: one action per row, the exact menu path (`Settings > Modules`), command or
   button text as the game shows it; the expected result says what is on screen, not what the code does. Include a
   row "the same as before" for what must NOT change, a row with an old client in the guild when messages or saved
   data are touched, and a last row "BugSack: no new Lua error".
5. **After the table**: `Result: (pending)`.
6. In the answer to the admin: the numbered checks again, short, and what Claude was unsure about.

## When results come back

- All passed: "Result: all passed (admin, <date>, on the <step> build installed with install.ps1 -Copy)" plus anything
  seen beside it (as the rounds in `docs/dev/archive/checks-done-2026.md` do); then move the whole round there and
  drop its row from `docs/dev/checks/README.md` if the file has no open round left.
- One failed: keep the round, write what was seen under it, fix, and add the re-check as new rows.
- An error message pasted: search `docs/dev/OPEN.md` section 2 for it before treating it as new.
