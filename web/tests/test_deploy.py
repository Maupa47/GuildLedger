"""The deploy helpers: the Caddyfile change touches the guild's site and nothing else; the unit and example fit the code."""

from __future__ import annotations

import importlib.util
import tomllib
from pathlib import Path

from amazing_web import config

DEPLOY = Path(__file__).resolve().parents[1] / "deploy"
spec = importlib.util.spec_from_file_location("caddy_site", DEPLOY / "caddy_site.py")
caddy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(caddy)
UP = "127.0.0.1:8137"

STATIC = """# the guild's page
{
\temail admin@example.org
}

amazing-forever.com, www.amazing-forever.com {
\troot * /var/www/amazing
\tencode gzip
\tfile_server   # the landing page {not a block}
}

other.example {
\treverse_proxy 127.0.0.1:9000
}
"""


def test_the_guilds_file_server_becomes_the_website_and_the_rest_stays():
    new, what = caddy.rewrite(STATIC, "amazing-forever.com", UP)
    assert "replaced" in what
    assert "amazing-forever.com, www.amazing-forever.com {\n\tencode zstd gzip\n" in new and f"\treverse_proxy {UP}\n\theader {{\n\t\t-Server\n\t}}\n}}" in new
    assert "/var/www/amazing" not in new and "max_size 40MB" in new
    assert "email admin@example.org" in new and "other.example {\n\treverse_proxy 127.0.0.1:9000\n}" in new
    assert caddy._blocks(new) is not None and len(caddy._blocks(new)) == 3
    again, what = caddy.rewrite(new, "amazing-forever.com", UP)                   # running the setup again changes nothing
    assert again == new and "already" in what


# the shape of the guild's own file on the day of the first deploy: a redirect from www, the page with its own
# headers (a policy that would forbid every script and form of the website) and a way back from a missing page
WITH_HEADERS = """www.amazing-forever.com {
        redir https://amazing-forever.com{uri} permanent
}

amazing-forever.com {
        root * /var/www/amazing
        encode zstd gzip
        file_server
        header {
                Strict-Transport-Security "max-age=31536000"
                X-Frame-Options "DENY"
                Content-Security-Policy "default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; form-action 'none'"
                -Server
        }
        @static path *.png *.webp *.jpg
        header @static Cache-Control "public, max-age=86400"
        handle_errors {
                redir https://amazing-forever.com/
        }
}
"""


def test_a_file_server_with_headers_and_a_way_back_from_errors_is_still_a_file_server():
    new, what = caddy.rewrite(WITH_HEADERS, "amazing-forever.com", UP)
    assert "replaced" in what
    assert new.startswith("www.amazing-forever.com {\n        redir https://amazing-forever.com{uri} permanent\n}\n")   # untouched
    mine = new[new.index("\namazing-forever.com {"):]
    assert f"reverse_proxy {UP}" in mine and "-Server" in mine
    for gone in ("file_server", "/var/www/amazing", "Content-Security-Policy", "X-Frame-Options", "handle_errors", "@static"):
        assert gone not in mine, gone                     # the website sends its own policy; the old one would block it
    assert len(caddy._blocks(new)) == 2
    assert caddy.rewrite(new, "amazing-forever.com", UP) == (new, "already points at the website")
    # but a redirect or an answer outside the error handling still means: somebody routes here, hands off
    for extra in ("\tredir /old /new\n", "\thandle_errors {\n\t\trespond 404\n\t}\n\thandle /api/* {\n\t\trespond 200\n\t}\n"):
        text = "amazing-forever.com {\n\tfile_server\n" + extra + "}\n"
        assert caddy.rewrite(text, "amazing-forever.com", UP)[0] is None, text
    nested = "amazing-forever.com {\n\tfile_server\n\thandle_errors {\n\t\t@gone status 404\n\t\thandle @gone {\n\t\t\tredir /\n\t\t}\n\t}\n}\n"
    assert "replaced" in caddy.rewrite(nested, "amazing-forever.com", UP)[1]


def test_the_setup_says_when_the_old_page_is_still_shown():
    sh = (DEPLOY / "setup-web.sh").read_text("utf-8")
    assert "OLD_PAGE=1" in sh and "exit 5" in sh
    assert sh.index("exit 5") < sh.rindex('say "done"')
    ps = (DEPLOY.parents[1] / "tools" / "deploy-web.ps1").read_text("utf-8")
    assert ps.index("$LASTEXITCODE -eq 5") < ps.index('Step "deployed:')


def test_the_short_form_and_a_missing_site():
    new, _ = caddy.rewrite("amazing-forever.com\nroot * /var/www/amazing\nfile_server\n", "amazing-forever.com", UP)
    assert new.startswith("amazing-forever.com {\n") and f"reverse_proxy {UP}" in new and "file_server" not in new
    new, what = caddy.rewrite('other.example {\n\trespond "hi"\n}\n', "amazing-forever.com", UP)
    assert "added" in what and new.startswith("other.example {") and new.rstrip().endswith("}") and "amazing-forever.com {" in new
    new, what = caddy.rewrite("", "amazing-forever.com", UP)
    assert new.startswith("amazing-forever.com {") and "added" in what


def test_anything_unusual_is_left_alone():
    for text in ("amazing-forever.com {\n\treverse_proxy 127.0.0.1:3000\n}\n",                    # proxies somewhere else already
                 "amazing-forever.com {\n\thandle /api/* {\n\t\trespond 200\n\t}\n\tfile_server\n}\n",
                 "amazing-forever.com {\n\tfile_server\n}\nhttp://amazing-forever.com {\n\tredir https://{host}{uri}\n}\n",
                 "amazing-forever.com {\n\tfile_server\n",                                        # a brace is missing
                 "other.example\nfile_server\n"):
        new, what = caddy.rewrite(text, "amazing-forever.com", UP)
        assert new is None and what, text
    assert caddy.rewrite("notamazing-forever.com {\n\tfile_server\n}\n", "amazing-forever.com", UP)[1] == "added a site block"


def test_the_example_settings_are_the_settings_the_code_reads(tmp_path):
    raw = tomllib.loads((DEPLOY / "web.example.toml").read_text("utf-8"))
    flat = {f"{k}_{k2}" if isinstance(v, dict) else k for k, v in raw.items() for k2 in (v if isinstance(v, dict) else [None])}
    assert flat <= set(config.Config.__dataclass_fields__), flat - set(config.Config.__dataclass_fields__)
    cfg = config.load(str(DEPLOY / "web.example.toml"))
    assert cfg.demo_login is False and cfg.host == "127.0.0.1" and cfg.secure and cfg.admins == []
    assert cfg.archive_db != cfg.web_db and "config.toml" not in (DEPLOY / "web.example.toml").read_text("utf-8").replace("web.toml", "")


def test_the_service_runs_what_exists_and_stays_local():
    unit = (DEPLOY / "guildledger-web.service").read_text("utf-8")
    assert "-m amazing_web --config /etc/guildledger/web.toml serve" in unit and "User=guildledger" in unit
    assert "ProtectSystem=strict" in unit and "ReadWritePaths=/var/lib/guildledger" in unit
    setup = "\n".join(ln for ln in (DEPLOY / "setup-web.sh").read_text("utf-8").splitlines() if not ln.lstrip().startswith("#"))
    assert "config.toml" not in setup.replace("web.toml", ""), "the website's setup never touches the bot's config"
    assert "/opt/guildledger/src" not in setup.replace("/opt/guildledger/src/shared", ""), "the bot's code folder is the bot's"


def test_the_windows_script_fills_the_example_settings_in():
    """tools/deploy-web.ps1 -FirstTime: its replacements, run here as Python's (the same expressions), each hit once."""
    import re
    ps1 = (DEPLOY.parents[1] / "tools" / "deploy-web.ps1").read_text("utf-8")
    rules = re.findall(r"\$cfg = \$cfg -replace '([^']+)', (.+)", ps1)
    assert len(rules) == 7
    values = {"$Domain": "amazing-forever.com", "$admin": "123456789012345678", "$dcId": "111111111111111111", "$dcSecret": "dc-s3cret_\"x\"",
              "$bzId": "bz-id", "$bzSecret": "bz-s3cret", "$invite": "https://discord.gg/abc"}
    text = (DEPLOY / "web.example.toml").read_text("utf-8")
    for pattern, by in rules:
        var = next(v for v in sorted(values, key=len, reverse=True) if v in by)
        value = values[var]
        quoted = '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'
        if var == "$Domain":
            quoted = '"https://' + value + '"'
        new = f"admins = [{value}]" if var == "$admin" else ("base_url = " + quoted if var == "$Domain" else None)
        text, n = re.subn(pattern, (lambda m: new) if new else (lambda m: m.group(1) + quoted), text)
        assert n == 1, pattern
    cfg = tomllib.loads(text)
    assert cfg["base_url"] == "https://amazing-forever.com" and cfg["admins"] == [123456789012345678]
    assert cfg["discord"] == {"client_id": "111111111111111111", "client_secret": 'dc-s3cret_"x"', "invite": "https://discord.gg/abc"}
    assert cfg["blizzard"] == {"client_id": "bz-id", "client_secret": "bz-s3cret"}
    assert "Remove-Item -Recurse -Force $stage" in ps1.rsplit("finally", 1)[1], "the staged secrets are deleted whatever happens"
