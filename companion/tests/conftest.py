import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import companion  # noqa: E402
import pytest  # noqa: E402
from hub_fixture import hub_lua, write_old  # noqa: E402

FIXTURES = Path(__file__).parent / "fixtures"


@pytest.fixture
def fixtures() -> Path:
    return FIXTURES


@pytest.fixture
def basic(fixtures):
    return companion.read_lua((fixtures / "basic.lua").read_bytes())


@pytest.fixture(autouse=True)
def folder(tmp_path, monkeypatch):
    """An officer's companion folder. No test touches the real one, looks for a real WoW or reaches the internet."""
    here = tmp_path / "GuildLedger"
    here.mkdir()
    for name, path in (("HERE", here), ("CONFIG", here / "config.toml"), ("DATA", here / "data"),
                       ("MEMORY", here / "data" / "memory.json"), ("WEBSITE_FILE", here / "website.toml")):
        monkeypatch.setattr(companion, name, path)
    monkeypatch.setattr(companion, "usual_wow_folders", lambda: [])
    monkeypatch.setattr(companion.urllib.request.OpenerDirector, "open", lambda *a, **k: pytest.fail("a test used the internet"))
    return here


class FakeInternet:
    """Stands in for companion.internet: keeps what was sent and gives out prepared answers."""

    def __init__(self):
        self.sent, self.answers = [], {}

    def __call__(self, address, body=None, headers=None, website=""):
        assert companion.is_allowed(address, website)
        self.sent.append((address, body, headers))
        answer = self.answers.get(address.split("?")[0], companion.Answer(200, {}, b"{}"))
        answer = answer.pop(0) if isinstance(answer, list) else answer
        if isinstance(answer, Exception):
            raise answer
        return answer


@pytest.fixture
def web(monkeypatch):
    fake = FakeInternet()
    monkeypatch.setattr(companion, "internet", fake)
    monkeypatch.setattr(companion.time, "sleep", lambda seconds: None)
    return fake


@pytest.fixture
def game(tmp_path, fixtures):
    """A WoW folder with both addons' saved files: (the folder, GuildLedger.lua, Inbox.lua)."""
    wow = tmp_path / "World of Warcraft"
    saved = wow / "_forever_" / "WTF" / "Account" / "ACC1" / "SavedVariables"
    addon = wow / "_forever_" / "Interface" / "AddOns" / "AmazingHub"
    saved.mkdir(parents=True)
    addon.mkdir(parents=True)
    write_old(saved / "GuildLedger.lua", (fixtures / "basic.lua").read_text("utf-8"))
    write_old(saved / "AmazingHub.lua", hub_lua())
    (addon / "AmazingHub.toc").write_text("## Interface: 16001\n")
    (addon / "Inbox.lua").write_text("AmazingHubInbox = {\n}\n")
    return wow, saved / "GuildLedger.lua", addon / "Inbox.lua"
