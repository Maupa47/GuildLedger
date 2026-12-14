# Bank

The Bank tab: the guild bank seen from anywhere, each tab kept in order, the ledger of who put in and took out what,
what the guild needs, requests, and a cleanup list of what nobody takes.

**Files, in load order**: the original hub's `GuildBankPlan.lua`, `GuildBank.lua`, `GuildBankCleanup.lua`,
`GuildBankPanel.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `guildBank` (tabs, ledger, needs, requests, money, trace).

**Messages**: hub sync domains `gbank`, `gbankreq`, `gbankneed`, `gbankclean`.

**Checks**: Passed: `docs/dev/archive/checks-done-2026.md`: Guild bank in Discord (D5). `SMOKE_TEST.md` step 6. No test
of ours in `addon/tests` yet; the original hub's checks `guild-bank*.lua` run with the developer addon (`DEV_ONLY`).
