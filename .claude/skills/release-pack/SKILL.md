---
name: release-pack
description: Prepare a release of the Amazing Forever Guild Pack (and the companion/bot version that goes with it): version number in every place, tests, the package, the CurseForge changelog, STATUS.md, and the admin's steps in the right order (two-client test, bot deploy, tag, CurseForge). Use when the admin asks for a new version, a release, "0.x.y", or the CurseForge upload.
---

# Release the pack

Sources (they win over this file): `docs/addon/CURSEFORGE.md` "Publish a new version", `docs/collection/ADMIN.md`
section 4 "Releases", `CLAUDE.md` "Testing and releasing". Claude prepares; the admin deploys, tags and uploads.

## What Claude does (on a branch, as a pull request)

1. **Version**: one number everywhere (`test_one_version_for_the_whole_pack` checks the first four):
   `addon/GuildLedger/GuildLedger.toc` `## Version:`, `addon/GuildLedger/Store.lua` `S.VERSION`,
   `addon/AmazingHub/AmazingHub.toc` `## Version:`, `addon/AmazingHub/Core/Config.lua` `AmazingHub.VERSION`;
   and `companion/guildledger/__init__.py` `__version__`, `companion/pyproject.toml`, `bot/pyproject.toml`
   (the release workflow refuses a tag that differs from the companion's version).
2. **Changelog**: a new `## Changelog for <version>` block in `docs/addon/CURSEFORGE.md` above the last one, in a
   fenced block, player's words, one line per change (what they see, not how it is built). Sources: `STATUS.md`,
   `docs/dev/archive/DONE-2026.md`, the merged pull requests since the last tag (`git log <last-tag>..main`).
3. **Tests**: `python -m pytest addon/tests companion/tests bot/tests tools/tests -q`, all pass
   (pytest may need `--basetemp` in the scratchpad on the admin's PC). Luacheck gate: `LUACHECK=<path>` if not on PATH.
4. **Package**: `powershell -ExecutionPolicy Bypass -File .\tools\package-collector.ps1` makes
   `dist\Amazing-Forever-Guild-Pack-<version>.zip` (Claude may not read `dist/`; the admin checks the file is there).
   The collector zip is never uploaded.
5. **STATUS.md**: the versions table and "Next steps" say what is released where once the admin confirms.
6. Open in-game checks for the release: list them from `docs/dev/OPEN.md` and `docs/dev/checks/`.

## What the admin does, in this order (write it click by click, with the expected result)

1. **Two-client test** first (`docs/dev/OPEN.md` section 4 names what is still open): one character on the current
   CurseForge version and one on the new build (`.\tools\install.ps1 -Copy`, restart the game), online together in
   the guild; roster, raid sign-up and loot points must still sync both ways; BugSack shows no new error. Stop here
   if anything differs.
2. **Merge** the release pull request, `git pull` on `main`.
3. **Bot**: `.\tools\deploy.ps1` (before the tag, so the bot understands the new companion).
4. **Tag**: `git tag v<version>` and `git push origin v<version>`; GitHub's release workflow tests, builds and
   publishes the companion package (watch it under Actions; red = stop).
5. **CurseForge**: project > Files > Upload File > the Pack zip; game version WoW: Forever 1.60.1 (16001); type
   Release (Beta for a test round); changelog = the new block.

Never: upload the collector zip, tag before the bot is deployed, or put secrets (tokens, webhook URLs) in chat.
