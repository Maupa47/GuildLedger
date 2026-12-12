---
paths:
  - "bot/**/*.py"
  - "companion/**/*.py"
  - "tools/**/*.py"
---

# Python

- Python 3.11+. The companion uses the standard library only (it ships to officers' PCs without installs) and must
  run on Windows and Linux.
- `bot/guildledger_bot/collection/` never imports from `community/` (`bot/tests/test_structure.py`).
- Discord output: `allowed_mentions = none`, escape markdown, neutralise `@everyone` / `@here`.
- Never log or store a webhook URL or token. Never read `bot/config.toml` or `companion/config.toml`.
- Each change comes with a pytest test on synthetic data (`bot/tests`, `companion/tests`, `tools/tests`).
- Generated outputs (`shared/catalog/*.json`, the hub's `Data/*.lua`) are rebuilt by `tools/build-catalog.py`,
  never edited by hand (`docs/dev/DATABASE.md`).
