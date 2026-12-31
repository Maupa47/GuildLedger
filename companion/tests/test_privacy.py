"""What companion.py promises about privacy (parts 1, 2, 3 and 7). Synthetic data only."""

import ast
import gzip
import json
import re
import threading
import urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

import companion
import pytest
from hub_fixture import write_old

LINK = "https://discord.com/api/webhooks/1/s3cr3t-tok"
KEY = "k" * 43
SOURCE = Path(companion.__file__).read_text("utf-8")


# ---------------------------------------------------------------------------------------------- the door to the internet

@pytest.mark.parametrize("address,website,allowed", [
    (LINK, "", True),
    (LINK + "?wait=true", "", True),
    ("https://ptb.discord.com/api/webhooks/1/tok", "", True),
    ("https://discordapp.com/api/webhooks/1/tok", "", True),
    (companion.GITHUB + "companion.zip", "", True),
    ("https://guild.example/api/drop", "https://guild.example", True),
    ("http://127.0.0.1:8000/api/drop", "http://127.0.0.1:8000", True),
    ("http://discord.com/api/webhooks/1/tok", "", False),
    ("https://discord.com.evil.example/api/webhooks/1/tok", "", False),
    ("https://evil.example/https://discord.com/api/webhooks/1/tok", "", False),
    ("https://discord.com/api/webhooks/1/tok/../../../users", "", False),
    ("https://discord.com/api/webhooks/1/tok\n", "", False),
    ("https://github.com/somebody/else/releases/latest/download/companion.zip", "", False),
    ("https://guild.example/api/drop", "", False),
    ("https://guild.example/api/upload", "https://guild.example", True),
    ("https://guild.example/api/upload", "", False),
    ("https://guild.example/api/other", "https://guild.example", False),
    ("https://evil.example/api/drop", "https://guild.example", False),
    ("http://guild.example/api/drop", "http://guild.example", False),
    ("https://user@guild.example/api/drop", "https://user@guild.example", False),
])
def test_only_three_places_can_be_reached(address, website, allowed):
    assert companion.is_allowed(address, website) is allowed
    if not allowed:
        with pytest.raises(companion.Problem, match="nothing was sent") as problem:
            companion.internet(address, b"data", website=website)
        assert "evil" not in str(problem.value)


def test_there_is_only_one_door():
    """No other function in companion.py opens a connection, and no module that could is imported unnoticed."""
    tree = ast.parse(SOURCE)
    door = next(node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == "internet")
    outside = [line for number, line in enumerate(SOURCE.splitlines(), 1) if not door.lineno <= number <= door.end_lineno]
    assert [line.strip() for line in outside if re.search(r"urlopen|build_opener|\burllib\.request\.\w", line)] == [
        "class _StayHere(urllib.request.HTTPRedirectHandler):"]
    imported = {alias.name.split(".")[0] for node in ast.walk(tree) if isinstance(node, ast.Import) for alias in node.names}
    imported |= {node.module.split(".")[0] for node in ast.walk(tree) if isinstance(node, ast.ImportFrom)}
    assert imported == {"gzip", "hashlib", "io", "json", "math", "os", "re", "subprocess", "sys", "time", "tomllib", "urllib",
                        "zipfile", "dataclasses", "pathlib", "winreg", "msvcrt", "fcntl"}


def test_an_answer_cannot_send_the_key_on_to_another_address(monkeypatch):
    monkeypatch.undo()                                  # this test may use the internet, on this machine only
    seen = []

    class Site(BaseHTTPRequestHandler):
        def do_GET(self):  # noqa: N802
            seen.append((self.path, self.headers.get("Authorization")))
            self.send_response(302)
            self.send_header("Location", "/elsewhere")
            self.end_headers()

        def log_message(self, *args):
            pass

    server = HTTPServer(("127.0.0.1", 0), Site)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    monkeypatch.setattr(urllib.request, "getproxies", lambda: {})
    try:
        with pytest.raises(companion.Problem, match="error 302"):
            companion.ask_website(f"http://127.0.0.1:{server.server_port}", KEY)
    finally:
        server.shutdown()
    assert seen == [("/api/drop", f"Bearer {KEY}")]


def test_no_connection_does_not_show_the_address(monkeypatch):
    def broken(*args, **kwargs):
        raise OSError(f"cannot reach {LINK}")
    monkeypatch.setattr(companion.urllib.request.OpenerDirector, "open", broken)
    with pytest.raises(companion.Problem) as problem:
        companion.internet(LINK)
    assert "s3cr3t" not in str(problem.value) and problem.value.__cause__ is None


# ---------------------------------------------------------------------------------------------- what is shown and remembered

def test_the_readme_and_the_window_say_where_it_goes(capsys):
    readme = (Path(companion.__file__).parent / "README.md").read_text("utf-8")
    for place in ("Discord", "website", "GitHub", "send_hub_data", "/gl officer on", "Never"):
        assert place.lower() in readme.lower()
    companion.tell_what_is_sent(companion.Settings())
    companion.tell_what_is_sent(companion.Settings(send_hub_data=False))
    shown = capsys.readouterr().out
    assert shown.count("guild chat") == 2 and shown.count("guild bank") == 1 and "nothing from Amazing Hub" in shown


def test_every_kind_that_is_sent_is_in_the_list():
    """The names that part 6 gives to its rows are exactly the ones that part 1 explains."""
    part6 = SOURCE.split("# PART 6 ")[1].split("# PART 7 ")[0]
    assert set(re.findall(r'yield "(\w+)"', part6)) == set(companion.SENT_FROM_AMAZING_HUB)


def test_secrets_are_never_printed():
    settings = companion.Settings(your_name="Ann", upload_link=LINK, website_key=KEY)
    assert "s3cr3t" not in repr(settings) and KEY not in repr(settings)


def test_the_window_shows_numbers_not_content(folder, web, game, capsys):
    """A whole round: chat, link codes and the guild's link key go out, none of it is printed or kept in the folder."""
    wow, saved, _ = game
    links = ('["guilds"] = {\n["100200300"] = {\n["links"] = { { ["id"] = "l1", ["t"] = 1794420000, ["k"] = "link", ["code"] = "CODE77" },'
             ' { ["id"] = "k1", ["t"] = 1794420000, ["k"] = "key", ["code"] = "GUILDKEY99" } },')
    write_old(saved, saved.read_text("utf-8").replace('["guilds"] = {\n["100200300"] = {', links))
    settings = companion.Settings(your_name="Ann", upload_link=LINK, wow_folder=str(wow))
    companion.Companion(settings).look()
    sent = "".join(gzip.decompress(body[body.index(b"\x1f\x8b"):body.rindex(b"\r\n--")]).decode() for _, body, _ in web.sent)
    assert "GUILDKEY99" in sent and "CODE77" in sent and "hello guild" in sent
    shown = capsys.readouterr().out
    kept = "".join(p.read_text("utf-8", errors="replace") for p in folder.rglob("*") if p.is_file())
    for private in ("GUILDKEY99", "CODE77", "hello guild", "Alia", "s3cr3t"):
        assert private not in shown and private not in kept
    assert "7 chat" in shown and "2 link" in shown


# ---------------------------------------------------------------------------------------------- the upload

ROWS = [("7", "chat", {"id": f"{n}:1", "t": n, "m": f"line {n}"}) for n in range(10)]


def files(web):
    out = []
    for _, body, headers in web.sent:
        description = json.loads(body.split(b"\r\n\r\n")[1].split(b"\r\n--")[0])
        packed = body[body.index(b"\x1f\x8b"):body.rindex(b"\r\n--")]
        assert headers["Content-Type"].startswith("multipart/form-data") and description["allowed_mentions"] == {"parse": []}
        out.append((description["content"], [json.loads(line) for line in gzip.decompress(packed).splitlines()]))
    return out


def test_an_upload_is_what_the_schema_says(web):
    confirmed = []
    companion.upload(ROWS, {"7": "Synthetic Guild"}, companion.Settings(your_name="Ann Brook", upload_link=LINK), confirmed.extend)
    ((message, lines),) = files(web)
    assert re.fullmatch(r"gl1 Ann Brook 10 [0-9a-f]{64}", message) and confirmed == ROWS
    assert lines[0] == {"type": "guild", "guild": "7", "name": "Synthetic Guild"}
    assert lines[1] == {"type": "chat", "guild": "7", "collector": "Ann Brook", "id": "0:1", "t": 0, "m": "line 0"}


def test_large_uploads_are_split_and_what_arrived_is_not_sent_again(web, monkeypatch):
    monkeypatch.setattr(companion, "ROWS_PER_FILE", 4)
    web.answers[LINK] = [companion.Answer(200, {}, b""), companion.Answer(500, {}, b"")]
    confirmed = []
    with pytest.raises(companion.Problem, match="error 500"):
        companion.upload(ROWS, {}, companion.Settings(upload_link=LINK), confirmed.extend)
    assert confirmed == ROWS[:4]
    monkeypatch.setattr(companion, "LARGEST_FILE", 1)
    web.answers.clear()
    web.sent.clear()
    companion.upload(ROWS, {}, companion.Settings(upload_link=LINK), confirmed.extend)
    sent = files(web)
    assert len(sent) == 10 and all(len(lines) == 2 for _, lines in sent)


def test_too_fast_waits_and_a_dead_link_says_what_to_do(web, monkeypatch):
    slept = []
    monkeypatch.setattr(companion.time, "sleep", slept.append)
    web.answers[LINK] = [companion.Answer(429, {"retry-after": "3.5"}, b""), companion.Answer(404, {}, b"")]
    with pytest.raises(companion.Problem, match="companion-setup"):
        companion.upload(ROWS, {}, companion.Settings(upload_link=LINK), lambda rows: None)
    assert slept == [3.5]


def test_the_time_of_looking_is_not_a_change():
    row = {"pool": "", "member": "ann", "cur": 5, "seen": 1}
    same = {"cur": 5, "seen": 2, "pool": "", "member": "ann"}
    assert companion.fingerprint("7", "standing", row) == companion.fingerprint("7", "standing", same)
    assert companion.fingerprint("7", "standing", row) != companion.fingerprint("7", "standing", {**row, "cur": 6})
    assert companion.fingerprint("7", "raid", {"r": {5: "n"}}) == companion.fingerprint("7", "raid", {"r": {"5": "n"}})
