"""The way back into the game (drop.py): the key file, what is asked, and the Lua file the game executes. Synthetic."""

import json
import logging
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer

import pytest

from guildledger import drop
from guildledger.svparse import parse

KEY = "k" * 43
ANSWER = {"v": 1, "at": 1796900000, "guild": "Amazing", "answers": [],
          "signups": [{"k": "Ann Brook-Realm", "r": {"v": 1, "at": 1796899999, "r": "HD", "l": True, "d": {"20261224": "N"}}}],
          "plans": [{"rev": 2, "at": 1796899000, "by": "Cora", "v": {"week": 1095, "raids": []}}]}


@pytest.fixture
def game(tmp_path):
    root = tmp_path / "World of Warcraft" / "_forever_"
    sv = root / "WTF" / "Account" / "ACC" / "SavedVariables" / "GuildLedger.lua"
    hub = root / "Interface" / "AddOns" / "AmazingHub"
    sv.parent.mkdir(parents=True)
    hub.mkdir(parents=True)
    sv.write_text("GuildLedgerDB = {}\n")
    (hub / "AmazingHub.toc").write_text("## Interface: 16001\n")
    (hub / "Inbox.lua").write_text("AmazingHubInbox = {\n}\n")
    return sv, hub / "Inbox.lua"


def key_file(folder, url="https://guild.example", key=KEY):
    (folder / "website.toml").write_text(f'url = "{url}"\nkey = "{key}"\n', encoding="utf-8")


def make(folder, answer, clock=lambda: 0.0):
    def fetcher(site):
        if isinstance(answer, Exception):
            raise answer
        return answer if isinstance(answer, bytes) else json.dumps(answer).encode()
    return drop.Drop(folder, fetcher, clock)


def test_the_answer_becomes_the_hubs_file(tmp_path, game, caplog):
    caplog.set_level("INFO")
    sv, box = game
    key_file(tmp_path)
    assert make(tmp_path, ANSWER).tick([sv, sv]) == 1
    got = parse(box.read_text())["AmazingHubInbox"]
    assert got["guild"] == "Amazing" and got["v"] == 1
    assert "1 sign-up(s), 1 raid week(s), 0 answer(s)" in caplog.text and KEY not in caplog.text
    assert make(tmp_path, {**ANSWER, "at": 1796900300}).tick([sv]) == 0, "a new time alone writes nothing"
    assert make(tmp_path, {**ANSWER, "signups": []}).tick([sv]) == 1
    assert not list(box.parent.glob("*.new"))


def test_nothing_in_a_string_can_run_in_the_game(game):
    lupa = pytest.importorskip("lupa.lua51")
    nasty = '"}; os.exit() --[[ ]] \\ \n\r\0 |cffff0000 Ünï — ]==] $'
    text = drop.render({"v": 1, "guild": nasty, "signups": [{nasty: nasty}], "plans": [], "answers": [True, 1.5, -3]})
    assert text.isascii() and "os.exit()" in text.replace("\\", "\\") and '"}' not in text.split("signups")[0]
    lua = lupa.LuaRuntime(encoding="utf-8")
    lua.execute(text)
    box = lua.globals().AmazingHubInbox
    assert box.guild == nasty and box.signups[1][nasty] == nasty
    assert (box.answers[1], box.answers[2], box.answers[3]) == (True, 1.5, -3)


def test_odd_answers_leave_the_file_alone(tmp_path, game, caplog):
    sv, box = game
    key_file(tmp_path)
    before = box.read_text()
    deep = 1
    for _ in range(20):
        deep = [deep]
    for bad in (b"<html>", b"[]", {**ANSWER, "v": 2}, {"v": 1, "guild": "Amazing"}, {**ANSWER, "signups": deep},
                {**ANSWER, "answers": [1e300]}, b" " * (drop.MAX_BYTES + 1), drop.DropError("the website is not reachable")):
        assert make(tmp_path, bad).tick([sv]) == 0
        assert box.read_text() == before


def test_a_key_that_was_taken_back_empties_the_file(tmp_path, game, caplog):
    sv, box = game
    key_file(tmp_path)
    make(tmp_path, ANSWER).tick([sv])
    assert make(tmp_path, drop.Refused("no")).tick([sv]) == 0
    got = parse(box.read_text())["AmazingHubInbox"]
    assert not got["signups"] and not got["plans"] and "website: no" in caplog.text


def test_it_asks_every_five_minutes_and_tells_a_trouble_once(tmp_path, game, caplog):
    sv, _ = game
    key_file(tmp_path)
    now, asked = [0.0], []

    def fetcher(site):
        asked.append(now[0])
        raise drop.DropError("the website is not reachable")
    d = drop.Drop(tmp_path, fetcher, lambda: now[0])
    for _ in range(100):
        d.tick([sv])
        now[0] += 10
    assert asked == [0, 300, 600, 900] and caplog.text.count("not reachable") == 1


def test_without_a_key_file_nothing_is_asked(tmp_path, game):
    d = make(tmp_path, AssertionError("asked"))
    assert d.tick([game[0]]) == 0


@pytest.mark.parametrize("url,key", [("http://guild.example", KEY), ("ftp://x", KEY), ("", KEY), ("https://guild.example", "short"),
                                     ("https://guild.example", "with space and\\nline" + "x" * 20)])
def test_a_damaged_key_file_is_refused(tmp_path, url, key, caplog):
    key_file(tmp_path, url, key)
    with pytest.raises(drop.DropError) as e:
        drop.load_site(tmp_path)
    assert key not in str(e.value)


def test_no_hub_beside_the_data_writes_nothing(tmp_path, game, caplog):
    sv, box = game
    (box.parent / "AmazingHub.toc").unlink()
    key_file(tmp_path)
    assert make(tmp_path, ANSWER).tick([sv]) == 0
    assert "addon was not found" in caplog.text


def test_in_a_repository_git_never_sees_the_names(tmp_path, game):
    """The admin's AddOns folder is a link into the repository."""
    sv, box = game
    repo = tmp_path / "repo"
    hub = repo / "addon" / "AmazingHub"
    hub.mkdir(parents=True)
    for f in box.parent.iterdir():
        f.rename(hub / f.name)
    box.parent.rmdir()
    box.parent.symlink_to(hub, target_is_directory=True)

    def git(*a):
        return subprocess.run(["git", "-C", str(repo), "-c", "user.name=T", "-c", "user.email=t@example.com", *a],
                              capture_output=True, text=True, check=True).stdout
    git("init", "-q")
    key_file(tmp_path)
    before = (hub / "Inbox.lua").read_text()
    assert make(tmp_path, ANSWER).tick([sv]) == 0 and (hub / "Inbox.lua").read_text() == before, "git does not know the file: hands off"
    git("add", "-A")
    git("commit", "-qm", "x")
    assert make(tmp_path, ANSWER).tick([sv]) == 1
    assert "Ann Brook" in (hub / "Inbox.lua").read_text() and git("status", "--porcelain") == ""
    git("commit", "-qam", "y", "--allow-empty")
    assert "Ann Brook" not in git("show", "HEAD:addon/AmazingHub/Inbox.lua")


def test_the_key_goes_to_the_website_only():
    seen = []

    class H(BaseHTTPRequestHandler):
        def do_GET(self):  # noqa: N802
            seen.append((self.path, self.headers.get("Authorization")))
            code = {"/a/api/drop": 200, "/b/api/drop": 401, "/c/api/drop": 302}.get(self.path, 200)
            self.send_response(code)
            if code == 302:
                self.send_header("Location", "/elsewhere")
            self.end_headers()
            self.wfile.write(b"{}")

        def log_message(self, *a):
            pass
    srv = HTTPServer(("127.0.0.1", 0), H)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    try:
        base = f"http://127.0.0.1:{srv.server_port}"
        assert drop.fetch(drop.Site(base + "/a", KEY)) == b"{}"
        with pytest.raises(drop.Refused):
            drop.fetch(drop.Site(base + "/b", KEY))
        with pytest.raises(drop.DropError):
            drop.fetch(drop.Site(base + "/c", KEY))
    finally:
        srv.shutdown()
    assert [p for p, _ in seen] == ["/a/api/drop", "/b/api/drop", "/c/api/drop"]
    assert seen[0][1] == f"Bearer {KEY}"
    assert KEY not in repr(drop.Site(base, KEY))


def test_wishlists_reach_the_hubs_file(tmp_path, game):
    sv, box = game
    key_file(tmp_path)
    make(tmp_path, {**ANSWER, "wishes": [{"k": "Ann Brook-Realm", "at": 1796900000, "w": [19019, -18832]}]}).tick([sv])
    assert parse(box.read_text())["AmazingHubInbox"]["wishes"] == [{"k": "Ann Brook-Realm", "at": 1796900000, "w": [19019, -18832]}]
    with pytest.raises(drop.DropError):
        drop.read(json.dumps({**ANSWER, "wishes": 5}).encode())
