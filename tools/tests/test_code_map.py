"""tools/code-map.py and its output docs/dev/CODE_MAP.md (cleanup C4a): up to date, complete, and it never opens
the libraries, translations, generated data or the companion's Inbox.lua."""
import importlib.util
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("code_map", ROOT / "tools" / "code-map.py")
code_map = importlib.util.module_from_spec(spec)
spec.loader.exec_module(code_map)


def test_the_map_is_up_to_date():
    """Fails when a Lua file or a TOC changed after the map was written: run python tools/code-map.py."""
    assert code_map.MAP.read_text("utf-8") == code_map.build(), "docs/dev/CODE_MAP.md is out of date: run python tools/code-map.py"


def test_every_lua_file_of_the_three_tocs_is_listed_once():
    text = code_map.build()
    for addon, _ in code_map.ADDONS:
        section = text.split(f"## {addon}:", 1)[1].split("\n## ", 1)[0]
        for n, rel in enumerate(code_map.toc_files(addon), 1):
            if rel.endswith(".lua"):
                assert len(re.findall(rf"#{n} `", section)) == 1, f"{addon} #{n} {rel}"
                assert f"`{rel.rsplit('/', 1)[-1]}`" in section, rel


def test_libraries_translations_data_and_the_inbox_are_never_opened(monkeypatch):
    opened = []
    real = Path.read_text

    def spy(self, *a, **k):
        opened.append(self.as_posix())
        return real(self, *a, **k)

    monkeypatch.setattr(Path, "read_text", spy)
    code_map.build()
    hub = (ROOT / "addon" / "AmazingHub").as_posix()
    bad = [p for p in opened if p.startswith(hub + "/") and
           p[len(hub) + 1:].split("/")[0] in ("Libs", "Locales", "Data", "Inbox.lua")]
    assert opened and bad == []
