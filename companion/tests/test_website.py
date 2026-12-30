"""Part 8 of companion.py: what the website has for the game, and the Lua file that the game runs. Synthetic data only."""

import json
import subprocess

import companion
import pytest

KEY, OTHER = "k" * 43, "n" * 43
SITE = "https://guild.example"
DROP = SITE + "/api/drop"
WAITING = {"v": 1, "at": 1796900000, "guild": "Amazing", "answers": [],
           "signups": [{"k": "Ann Brook-Realm", "r": {"v": 1, "at": 1796899999, "r": "HD", "l": True, "d": {"20261224": "N"}}}],
           "plans": [{"rev": 2, "at": 1796899000, "by": "Cora", "v": {"week": 1095, "raids": []}}]}
SETTINGS = companion.Settings(website_address=SITE, website_key=KEY)


def says(web, content, status=200):
    web.answers[DROP] = companion.Answer(status, {}, content if isinstance(content, bytes) else json.dumps(content).encode())


def inbox(file):
    return companion.read_lua(file.read_bytes())["AmazingHubInbox"]


def test_the_answer_becomes_the_hubs_file(web, game):
    _, saved, box = game
    says(web, WAITING)
    told = companion.bring_website_into_game(SETTINGS, [saved, saved])
    assert "1 sign-up(s), 1 raid week(s), 0 answer(s)" in told
    assert inbox(box)["guild"] == "Amazing" and inbox(box)["signups"][0]["r"]["l"] is True
    assert web.sent[0][2] == {"Authorization": f"Bearer {KEY}"} and web.sent[0][1] is None
    says(web, {**WAITING, "at": 1796900300})
    assert "nothing new" in companion.bring_website_into_game(SETTINGS, [saved]), "a new time alone writes nothing"
    says(web, {**WAITING, "wishes": [{"k": "Ann Brook-Realm", "at": 5, "w": [19019, -18832]}]})
    companion.bring_website_into_game(SETTINGS, [saved])
    assert inbox(box)["wishes"] == [{"k": "Ann Brook-Realm", "at": 5, "w": [19019, -18832]}]
    assert [p.name for p in box.parent.glob("*.new")] == []


def test_nothing_in_a_text_can_run_in_the_game():
    lupa = pytest.importorskip("lupa.lua51")
    nasty = '"}; os.exit() --[[ ]] \\ \n\r\0 |cffff0000 Ünï — ]==] $'
    lua_text = companion.inbox_text({"v": 1, "guild": nasty, "signups": [{nasty: nasty}], "plans": [], "answers": [True, 1.5, -3]})
    assert lua_text.isascii() and '"}' not in lua_text.split("signups")[0]
    lua = lupa.LuaRuntime(encoding="utf-8")
    lua.execute(lua_text)
    box = lua.globals().AmazingHubInbox
    assert box.guild == nasty and box.signups[1][nasty] == nasty
    assert (box.answers[1], box.answers[2], box.answers[3]) == (True, 1.5, -3)


def nested(depth):
    value = 1
    for _ in range(depth):
        value = [value]
    return value


@pytest.mark.parametrize("answer,status", [
    (b"<html>", 200), (b"[]", 200), ({**WAITING, "v": 2}, 200), ({"v": 1, "guild": "Amazing"}, 200), (WAITING, 500),
    ({**WAITING, "signups": nested(20)}, 200), ({**WAITING, "answers": [1e300]}, 200), ({**WAITING, "wishes": 5}, 200),
    (b"[" * 100000, 200), (b" " * (2 * 1024 * 1024 + 1), 200),
])
def test_odd_answers_leave_the_file_alone(web, game, answer, status):
    _, saved, box = game
    before = box.read_text()
    says(web, answer, status)
    with pytest.raises(companion.Problem, match="website"):
        companion.bring_website_into_game(SETTINGS, [saved])
    assert box.read_text() == before


@pytest.mark.parametrize("status", [401, 403])
def test_a_key_that_was_taken_back_empties_the_file(web, game, status):
    _, saved, box = game
    says(web, WAITING)
    companion.bring_website_into_game(SETTINGS, [saved])
    says(web, b"", status)
    with pytest.raises(companion.KeyRefused):
        companion.bring_website_into_game(SETTINGS, [saved])
    assert not inbox(box)["signups"] and not inbox(box)["plans"]


@pytest.mark.parametrize("address,key", [("http://guild.example", KEY), ("ftp://x", KEY), ("", KEY), (SITE, "short"),
                                         (SITE, "with space and\nline" + "x" * 20)])
def test_a_damaged_key_is_refused_and_not_shown(web, address, key):
    with pytest.raises(companion.Problem) as problem:
        companion.ask_website(address, key)
    assert key not in str(problem.value) and web.sent == []


def test_without_the_hub_nothing_is_asked(web, game):
    _, saved, box = game
    (box.parent / "AmazingHub.toc").unlink()
    with pytest.raises(companion.Problem, match="not found"):
        companion.bring_website_into_game(SETTINGS, [saved])
    assert web.sent == []


def test_it_asks_every_five_minutes_and_tells_a_trouble_once(web, game, capsys, monkeypatch):
    now, wow = [1000.0], game[0]
    monkeypatch.setattr(companion.time, "monotonic", lambda: now[0])
    web.answers[DROP] = companion.Problem("no connection (URLError)")
    link = "https://discord.com/api/webhooks/1/tok"
    program = companion.Companion(companion.Settings(upload_link=link, wow_folder=str(wow), website_address=SITE, website_key=KEY,
                                                     send_hub_data=False, update_automatically=False))
    for _ in range(100):
        program.look()
        now[0] += 10
    assert sum(address == DROP for address, _, _ in web.sent) == 4 and capsys.readouterr().out.count("no connection") == 1


# ---------------------------------------------------------------------------------------------- the key file

def key_file(folder, key=KEY):
    companion.write_file(companion.CONFIG, companion.EMPTY_CONFIG)
    (folder / "website.toml").write_text(f'url = "{SITE}/"\nkey = "{key}"\n', encoding="utf-8")


def test_the_key_file_moves_into_the_config(folder, web, capsys):
    key_file(folder)
    settings = companion.Settings()
    companion.take_website_file(settings)
    assert (settings.website_address, settings.website_key) == (SITE, KEY) and web.sent == []
    assert f'website_key = "{KEY}"' in companion.CONFIG.read_text("utf-8") and not (folder / "website.toml").exists()
    assert KEY not in capsys.readouterr().out


def test_an_old_key_file_does_not_replace_a_working_key(folder, web):
    key_file(folder, OTHER)
    settings = companion.Settings(website_address=SITE, website_key=KEY)
    says(web, b"", 401)
    companion.take_website_file(settings)
    assert settings.website_key == KEY and not (folder / "website.toml").exists()
    key_file(folder, OTHER)
    says(web, WAITING)
    companion.take_website_file(settings)
    assert settings.website_key == OTHER


def test_a_damaged_key_file_is_explained(folder):
    key_file(folder)
    (folder / "website.toml").write_text("url = ")
    with pytest.raises(companion.Problem, match="cannot be read"):
        companion.take_website_file(companion.Settings())


# ---------------------------------------------------------------------------------------------- the admin's PC

def test_in_a_repository_git_never_sees_the_names(tmp_path, web, game):
    """The admin's AddOns folder is a link into the repository."""
    _, saved, box = game
    project = tmp_path / "project"
    addon = project / "addon" / "AmazingHub"
    addon.mkdir(parents=True)
    for file in box.parent.iterdir():
        file.rename(addon / file.name)
    box.parent.rmdir()
    box.parent.symlink_to(addon, target_is_directory=True)

    def git(*command):
        return subprocess.run(["git", "-C", str(project), "-c", "user.name=T", "-c", "user.email=t@example.com", *command],
                              capture_output=True, text=True, check=True).stdout
    git("init", "-q")
    says(web, WAITING)
    before = (addon / "Inbox.lua").read_text()
    with pytest.raises(companion.Problem, match="git"):
        companion.bring_website_into_game(SETTINGS, [saved])
    assert (addon / "Inbox.lua").read_text() == before, "git does not know the file: hands off"
    git("add", "-A")
    git("commit", "-qm", "x")
    companion.bring_website_into_game(SETTINGS, [saved])
    assert "Ann Brook" in (addon / "Inbox.lua").read_text() and git("status", "--porcelain") == ""
    git("commit", "-qam", "y", "--allow-empty")
    assert "Ann Brook" not in git("show", "HEAD:addon/AmazingHub/Inbox.lua")
