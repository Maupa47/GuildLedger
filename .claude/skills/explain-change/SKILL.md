---
name: explain-change
description: Explain a change (a branch, a pull request, a commit or a phase) to the admin, who does not read code: what changed, what to click to see it, what could break. Use at the end of a phase or step, when the admin asks "what did you change", and for pull request descriptions meant for the admin.
---

# Explain a change to the admin

The admin (Maupa) does not read code. Answer first, plainly; details after. Name things as the game, Discord or the
companion shows them (the **Loot** tab, `Settings > Modules`, `/amazing`), not as the code names them.

Gather: `git log --oneline main..HEAD`, `git diff --stat main...HEAD`, the touched features' `README.md`, the round in
`docs/dev/checks/` if one was written, and the DECISIONS rows of the change.

## Shape (short; leave out a part that is empty)

1. **In one or two sentences**: what is different for a player, an officer, or only for the code (then say "nothing
   changes in game").
2. **What changed**, a few bullets in plain words, grouped by what people see; files only in a last line, as
   clickable links.
3. **How to see it**: numbered steps, click by click, with what should appear (the in-game round from skill
   `ingame-checklist` when there is one; first step: `.\tools\install.ps1 -Copy`, restart the game).
4. **What could break**, and how it would show (an error in BugSack, a wrong number, a missing button); what an
   old client in the guild would notice.
5. **Not sure about / not done**: what the tests cannot prove, what waits for the game, choices taken on the admin's
   behalf with the alternative ("I chose X; say if you want Y").
6. **Your next step**: the one thing the admin does now (run checks, merge PR #n, deploy).

Never paste secrets, real chat or player data. Explain a new word (webhook, tag, baseline) in one sentence the first
time it appears.
