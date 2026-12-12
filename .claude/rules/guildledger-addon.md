---
paths:
  - "addon/GuildLedger/**"
  - "companion/**"
  - "bot/guildledger_bot/collection/**"
  - "shared/schema.md"
---

# Chat and roster collection

The specification (platform facts on C_Club, chat lockdown, Secret Values, roster, the SavedVariables layout,
relay, companion, bot merge and posting rules) is `docs/dev/SPEC_GUILDLEDGER.md`. Read the section for the file you
change before editing; its section 2 holds measured facts that must not be contradicted. Code comments
"CLAUDE.md 5.4" etc. mean that file's sections.

Row formats, ID rules, the schema number and addon message budgets: `shared/schema.md` (it wins over the spec).
A schema change: bump, migration in Lua, companion and bot, `shared/schema.md` first.

The companion never writes the game's SavedVariables files. The bot opens no listening port.
