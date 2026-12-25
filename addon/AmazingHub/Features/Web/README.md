# Web

The link to the guild website through the companion: export for the site, the roster and raids the site sends back
(written into `Inbox.lua` by the companion), the site's loot lists. The Web tab is hidden in the pack (`PackTweaks`).

**Files, in load order**: the original hub's `CompanionExport.lua`, `CompanionImport.lua`, `SiteLoot.lua`,
`WebPanel.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `siteLoot`, `companionRaids`, `raidPrompted`; account-wide
`AmazingHubDB.__companion`, `__companionAt`, `__companionSelf`. It exports `readyMinIlvlAt` (Raids owns it).

**Messages**: none of its own on the wire.

**Checks**: Passed: `docs/dev/archive/checks-done-2026.md`: Cleanup C3 step 3b (CW1 to CW11).

Kept in C3 because the raid night's Invite button uses it (DECISIONS.md 2026-12-12); cleanup C4b (Raids) decides.
`Inbox.lua` stays at the hub's root: our companion writes it there since 0.14.0, in our own format (`shared/schema.md` 10), and
`Features/Raids/OrgInbox.lua` reads it. The files here read only the old format, so they find nothing in it.
