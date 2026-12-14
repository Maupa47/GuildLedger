# Ledger

The Ledger tab: GuildLedger's status (the same lines as `/gl status`), and the Discord link box. Works without
GuildLedger: it reads `GuildLedgerAPI` only when it is there.

**Files, in load order**: ours `LedgerPanel.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): none of its own.

**Messages**: none.

**Checks**: `docs/dev/archive/checks-done-2026.md`: Bridge test round (v0.5.4; no result recorded). `SMOKE_TEST.md`
steps 4 and 6. Tests: `addon/tests/test_hub_ledger.py`.
