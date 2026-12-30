"""Parts 3, 4, 9 and 10 of companion.py: settings, finding the files, updates, the main loop. Synthetic data only."""

import hashlib
import io
import subprocess
import sys
import zipfile
from pathlib import Path

import companion
import pytest
from hub_fixture import write_old

LINK = "https://discord.com/api/webhooks/1/s3cr3t-tok"
ROOT = Path(companion.__file__).resolve().parents[1]


def config(**changes):
    companion.write_file(companion.CONFIG, companion.change_config(companion.EMPTY_CONFIG, **{"upload_link": LINK, **changes}))


# ---------------------------------------------------------------------------------------------- settings

def test_the_empty_config_has_every_setting_with_its_default():
    import tomllib
    given = tomllib.loads(companion.EMPTY_CONFIG)
    assert list(given) == [setting.name for setting in companion.fields(companion.Settings)]
    assert companion.Settings(**given) == companion.Settings()


def test_settings_are_read_and_comments_survive_a_change():
    config(your_name='  Offi "Quote"  Cer ', website_address="https://guild.example/")
    companion.save_config(start_with_windows=True, website_key="K" * 40)
    settings = companion.load_settings()
    assert settings.your_name == 'Offi "Quote" Cer' and settings.website_address == "https://guild.example"
    assert settings.start_with_windows is True and settings.website_key == "K" * 40 and settings.upload_link == LINK
    assert companion.CONFIG.read_text("utf-8").count("#") == companion.EMPTY_CONFIG.count("#")


def test_an_old_line_that_is_missing_is_added():
    assert companion.change_config("# mine\n", your_name="Ann") == 'your_name = "Ann"\n# mine\n'


@pytest.mark.parametrize("text,says", [
    ("your_name = ", "cannot be read"), ("your_name = 5", "your_name"), ('send_hub_data = "no"', "send_hub_data"),
    ('start_with_windows = "maybe"', "start_with_windows"), ("", "upload_link"), ('upload_link = "https://evil.example/x"', "upload_link"),
])
def test_a_wrong_setting_is_explained(text, says):
    companion.write_file(companion.CONFIG, text)
    with pytest.raises(companion.Problem, match=says) as problem:
        companion.load_settings()
    assert "evil" not in str(problem.value)


def test_without_a_config_an_empty_one_is_made():
    with pytest.raises(companion.Problem, match="upload_link"):
        companion.load_settings()
    assert companion.CONFIG.read_text("utf-8") == companion.EMPTY_CONFIG


# ---------------------------------------------------------------------------------------------- finding the files

def test_every_account_is_found_and_other_wow_versions_are_not(tmp_path):
    def make(version, account):
        file = tmp_path / "WoW" / version / "WTF" / "Account" / account / "SavedVariables" / "GuildLedger.lua"
        file.parent.mkdir(parents=True)
        file.write_text("GuildLedgerDB = {}\n")
        return file
    ours = [make("_forever_", "ACC1"), make("_forever_", "12345#1")]
    make("_retail_", "ACC1")
    wow = tmp_path / "WoW"
    for place in (wow, wow / "_forever_"):
        assert companion.find_saved_files(str(place)) == sorted(ours)
    assert companion.find_saved_files(str(ours[0].parent)) == [ours[0]]
    assert companion.find_saved_files(str(tmp_path / "nothing here")) == []


# ---------------------------------------------------------------------------------------------- the main loop

def test_new_data_goes_out_once_and_again_only_after_a_change(web, game):
    wow, saved, _ = game
    settings = companion.Settings(your_name="Ann", upload_link=LINK, wow_folder=str(wow))

    def start():
        web.sent.clear()
        program = companion.Companion(settings)
        program.look()
        program.look()
        return program, len(web.sent)
    _, first = start()
    assert first == 3                                   # the test upload, GuildLedger's data, Amazing Hub's data
    program, again = start()                            # a restart sends nothing twice
    assert again == 0
    write_old(saved, saved.read_text("utf-8").replace("hello guild", "hello everybody"), age=30)
    program.look()
    ((_, body, _),) = web.sent
    assert b'"gl1 Ann 1 ' in body


def test_a_failed_upload_is_tried_again(web, game, capsys, monkeypatch):
    now = [1000.0]
    monkeypatch.setattr(companion.time, "monotonic", lambda: now[0])
    web.answers[LINK] = [companion.Problem("no connection (URLError)"), *[companion.Answer(200, {}, b"")] * 3]
    program = companion.Companion(companion.Settings(your_name="Ann", upload_link=LINK, wow_folder=str(game[0])))
    program.look()
    program.look()
    assert len(web.sent) == 1 and capsys.readouterr().out.count("no connection") == 1
    now[0] += companion.TRY_AGAIN_AFTER
    program.look()
    assert len(web.sent) == 4 and not any(program.waiting.values())


def test_without_the_hub_data_nothing_of_it_is_read(web, game):
    program = companion.Companion(companion.Settings(your_name="Ann", upload_link=LINK, wow_folder=str(game[0]), send_hub_data=False))
    program.look()
    assert len(web.sent) == 2 and not any(file.name == "AmazingHub.lua" for file in program.read_version)


def test_a_broken_or_half_written_file_is_not_fatal(web, game, capsys):
    wow, saved, _ = game
    write_old(saved, "GuildLedgerDB = {")
    program = companion.Companion(companion.Settings(upload_link=LINK, wow_folder=str(wow)))
    program.look()
    program.look()
    assert capsys.readouterr().out.count("cannot be read") == 1 and len(web.sent) == 1
    saved.write_text("GuildLedgerDB = {", encoding="utf-8")  # just now: the game may still be writing
    program.look()
    assert "cannot be read" not in capsys.readouterr().out


def test_only_one_companion_runs():
    first = companion.only_one_companion()
    assert first and companion.only_one_companion() is None
    first.close()
    companion.only_one_companion().close()


# ---------------------------------------------------------------------------------------------- updates

def publish(web, version, change=lambda files: files, checksum=None):
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w") as package:
        for name, content in change({name: f"new {name}" for name in companion.PROGRAM_FILES}).items():
            package.writestr(name, content)
    checksum = checksum or hashlib.sha256(buffer.getvalue()).hexdigest()
    web.answers[companion.GITHUB + "companion-update.txt"] = companion.Answer(200, {}, f"{version} {checksum}\n".encode())
    web.answers[companion.GITHUB + "companion.zip"] = companion.Answer(200, {}, buffer.getvalue())


def contents(folder):
    return {p.name: p.read_text("utf-8") for p in folder.iterdir() if p.is_file()}


def test_an_update_replaces_the_program_and_nothing_else(web, folder):
    (folder / "companion.py").write_text("old")
    (folder / "config.toml").write_text("SECRET")
    publish(web, "99.0.0", lambda files: {**files, "config.toml": "evil", "../evil.py": "evil"})
    assert companion.install_update(folder) == "99.0.0"
    assert contents(folder) == {**{name: f"new {name}" for name in companion.PROGRAM_FILES}, "config.toml": "SECRET"}
    assert not (folder.parent / "evil.py").exists()


def test_no_update_when_it_is_not_newer_damaged_or_a_repository(web, folder):
    publish(web, companion.__version__)
    assert companion.install_update(folder) is None
    publish(web, "99.0.0", checksum="0" * 64)
    with pytest.raises(companion.Problem, match="damaged"):
        companion.install_update(folder)
    publish(web, "99.0.0", lambda files: {"companion.py": "only half"})
    with pytest.raises(KeyError):
        companion.install_update(folder)
    web.answers[companion.GITHUB + "companion-update.txt"] = companion.Answer(404, {}, b"Not Found")
    with pytest.raises(companion.Problem, match="looked up"):
        companion.install_update(folder)
    assert contents(folder) == {}
    (folder / ".git").mkdir()
    assert companion.install_update(folder) is None
    assert companion.is_newer("0.20.0", "0.9.9") and not companion.is_newer("0.9.9", "0.9.9")


# ---------------------------------------------------------------------------------------------- coming from version 0.15

OLD_CONFIG = f"""# old
collector = "Offi Cer"
wow_dir = 'D:\\Games\\World of Warcraft'

[general]
mode = "upload"
timezone = "Europe/Zurich"

[upload]
ingest_webhook = "{LINK}"

[loot]
enabled = false
"""


def old_folder(folder):
    (folder / "guildledger" / "__pycache__").mkdir(parents=True)
    for name in ("guildledger/__init__.py", "guildledger/store.py", "guildledger/__pycache__/store.cpython-312.pyc",
                 "autostart-on.cmd", "autostart-off.cmd", "COLLECTOR.md", "config.example.toml", ".autostart-asked", "spool.db"):
        (folder / name).write_text("old")
    (folder / "config.toml").write_text(OLD_CONFIG, encoding="utf-8")
    (folder / "state.json").write_text("{}")


def test_the_old_settings_move_over_and_the_chat_copy_stays(folder, capsys):
    old_folder(folder)
    companion.move_old_version()
    settings = companion.load_settings()
    assert settings == companion.Settings(your_name="Offi Cer", upload_link=LINK, send_hub_data=False,
                                          start_with_windows=False, wow_folder="D:\\Games\\World of Warcraft")
    assert {p.name for p in folder.iterdir()} == {"config.toml", "data", "spool.db"}
    assert (folder / "data" / "config-before.toml").read_text("utf-8") == OLD_CONFIG
    shown = capsys.readouterr().out
    assert "spool.db" in shown and "s3cr3t" not in shown
    before = (folder / "config.toml").read_bytes()
    companion.move_old_version()                        # the next start changes nothing
    assert (folder / "config.toml").read_bytes() == before and capsys.readouterr().out == ""


def test_a_file_that_is_not_ours_stays_in_the_old_code_folder(folder):
    old_folder(folder)
    (folder / "guildledger" / "my notes.txt").write_text("mine")
    companion.move_old_version()
    assert [p.name for p in (folder / "guildledger").iterdir()] == ["my notes.txt"]


def test_the_package_for_old_versions_puts_the_new_program_in_place(tmp_path):
    """The rules of the old updater: only guildledger/<name>.py and top-level .cmd, .md, .toml, .txt; then the restart."""
    import re
    subprocess.run([sys.executable, str(ROOT / "tools" / "build-companion-release.py"), str(tmp_path / "dist")], check=True,
                   capture_output=True)
    version, checksum = (tmp_path / "dist" / "companion-version.txt").read_text().split()
    data = (tmp_path / "dist" / "GuildLedger-companion.zip").read_bytes()
    assert version == companion.__version__ and checksum == hashlib.sha256(data).hexdigest()
    officer = tmp_path / "officer"
    officer.mkdir()
    with zipfile.ZipFile(io.BytesIO(data)) as package:
        names = package.namelist()
        assert "guildledger/__init__.py" in names
        for name in names:
            assert re.match(r"^[A-Za-z0-9][A-Za-z0-9._-]*\.(cmd|md|toml|txt)$", name) or re.match(r"^guildledger/[A-Za-z0-9_]+\.py$", name)
        package.extractall(officer)
    (officer / "config.toml").write_text('collector = "Offi Cer"\n[general]\nmode = "upload"\n', encoding="utf-8")
    done = subprocess.run([sys.executable, "-m", "guildledger", "--config", "config.toml", "watch"], cwd=officer,
                          capture_output=True, text=True, timeout=30)
    assert "no working upload_link" in done.stdout, done.stderr      # the new program ran, and this config has no link
    assert {p.name for p in officer.iterdir()} == {"companion.py", "start-companion.cmd", "README.md", "config.toml", "data"}
    assert (officer / "companion.py").read_bytes() == Path(companion.__file__).read_bytes()
    with zipfile.ZipFile(tmp_path / "dist" / "companion.zip") as package:
        assert set(package.namelist()) == set(companion.PROGRAM_FILES)
        assert b"\r\n" in package.read("start-companion.cmd")
