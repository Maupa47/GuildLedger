#!/usr/bin/env bash
# The guild website: install or update on the server (Ubuntu/Debian, systemd, Caddy). Idempotent: run it again
# to update. Run as root from an unpacked copy of the repository (tools/deploy-web.ps1 does all of this):
#
#   sudo bash web/deploy/setup-web.sh [--config FILE] [--domain NAME] [--caddy]
#
#   --config FILE   install FILE as /etc/guildledger/web.toml (mode 600), replacing the old one
#   --domain NAME   the site's name in the Caddyfile (default: the host of base_url in web.toml)
#   --caddy         point that site in /etc/caddy/Caddyfile at the website (backup first; undone if Caddy
#                   does not accept the result). Without it the script only says what to change.
#
# The bot is not touched: its code (/opt/guildledger/src), its venv, its settings and its service stay as they are.
# The website gets its own code folder and venv, runs as the bot's user and only reads the bot's archive.
set -euo pipefail

APP=/opt/guildledger
DATA=/var/lib/guildledger
ETC=/etc/guildledger
USER_=guildledger
PORT=8137
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"   # repo root: web/ and shared/

CONFIG_IN=""
DOMAIN=""
CADDY=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --config) CONFIG_IN="$2"; shift 2 ;;
    --domain) DOMAIN="$2"; shift 2 ;;
    --caddy) CADDY=1; shift ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done

say() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*"; }

[[ $EUID -eq 0 ]] || { echo "run with sudo" >&2; exit 1; }
[[ -d "$SRC/web/amazing_web" && -d "$SRC/shared/catalog" ]] || { echo "not a GuildLedger source tree with web/: $SRC" >&2; exit 1; }
id "$USER_" >/dev/null 2>&1 || { echo "user $USER_ is missing: install the bot first (bot/deploy/setup.sh)" >&2; exit 1; }

say "packages"
need=()
for p in python3 python3-venv; do dpkg -s "$p" >/dev/null 2>&1 || need+=("$p"); done
if ((${#need[@]})); then apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${need[@]}"; fi

say "folders"
install -d -m 755 -o root -g root "$APP" "$ETC"
install -d -m 700 -o "$USER_" -g "$USER_" "$DATA" "$DATA/backups" "$DATA/web-files"

say "code -> $APP/web-src"
rm -rf "$APP/web-src.new"
mkdir -p "$APP/web-src.new"
cp -r "$SRC/web" "$SRC/shared" "$APP/web-src.new/"
find "$APP/web-src.new" -name '__pycache__' -prune -exec rm -rf {} + \
  -o \( -name '*.toml' ! -name 'pyproject.toml' ! -name 'web.example.toml' -o -name '*.db' -o -name '*.db-wal' -o -name '*.db-shm' -o -name '*.log' \) -exec rm -f {} +
rm -rf "$APP/web-src.old"
[[ -d "$APP/web-src" ]] && mv "$APP/web-src" "$APP/web-src.old"
mv "$APP/web-src.new" "$APP/web-src"
chown -R root:root "$APP/web-src"

say "python venv $APP/web-venv"
[[ -x "$APP/web-venv/bin/python" ]] || python3 -m venv "$APP/web-venv"
"$APP/web-venv/bin/pip" install -q --upgrade pip
"$APP/web-venv/bin/pip" install -q --upgrade "$APP/web-src/web"
rm -rf "$APP/web-src.old"

say "settings $ETC/web.toml"
if [[ -n "$CONFIG_IN" ]]; then
  install -m 600 -o "$USER_" -g "$USER_" "$CONFIG_IN" "$ETC/web.toml"
  shred -u "$CONFIG_IN" 2>/dev/null || rm -f "$CONFIG_IN"   # it holds two secrets: no copy left behind
elif [[ ! -f "$ETC/web.toml" ]]; then
  install -m 600 -o "$USER_" -g "$USER_" "$APP/web-src/web/deploy/web.example.toml" "$ETC/web.toml"
  warn "new settings from the example: fill in $ETC/web.toml (sudo nano $ETC/web.toml), then run setup again"
fi
chown "$USER_:$USER_" "$ETC/web.toml"
chmod 600 "$ETC/web.toml"

say "systemd units"
install -m 644 "$APP/web-src/web/deploy/guildledger-web.service" /etc/systemd/system/
install -m 644 "$APP/web-src/web/deploy/guildledger-web-backup.service" /etc/systemd/system/
install -m 644 "$APP/web-src/web/deploy/guildledger-web-backup.timer" /etc/systemd/system/
systemctl daemon-reload
systemctl enable -q guildledger-web.service
systemctl enable -q --now guildledger-web-backup.timer

say "check"
RUN=(sudo -u "$USER_" "$APP/web-venv/bin/python" -m amazing_web --config "$ETC/web.toml")
if "${RUN[@]}" check; then
  "${RUN[@]}" seed || true
  systemctl restart guildledger-web.service
  sleep 3
  systemctl --no-pager --lines=0 status guildledger-web.service || true
  if command -v curl >/dev/null && curl -fsS -o /dev/null "http://127.0.0.1:$PORT/"; then
    echo "the website answers on 127.0.0.1:$PORT"
  else
    warn "the website does not answer on 127.0.0.1:$PORT yet:"
    journalctl -u guildledger-web.service -n 15 --no-pager -o cat || true
  fi
else
  warn "settings not complete yet (lines marked FAIL): the website is installed but not started"
  exit 1
fi

say "Caddy"
CADDYFILE=/etc/caddy/Caddyfile
[[ -n "$DOMAIN" ]] || DOMAIN="$("$APP/web-venv/bin/python" -c 'import sys,tomllib,urllib.parse as u; print(u.urlparse(tomllib.load(open(sys.argv[1],"rb")).get("base_url","")).hostname or "")' "$ETC/web.toml")"
OLD_PAGE=0   # 1 = the website runs, but visitors still get the old page
show_block() {
  OLD_PAGE=1
  echo "  $DOMAIN {"
  echo "      encode zstd gzip"
  echo "      request_body {"
  echo "          max_size 40MB"
  echo "      }"
  echo "      reverse_proxy 127.0.0.1:$PORT"
  echo "      header {"
  echo "          -Server"
  echo "      }"
  echo "  }"
}
if [[ -z "$DOMAIN" || "$DOMAIN" == "127.0.0.1" || "$DOMAIN" == "localhost" ]]; then
  warn "no public address in web.toml (base_url): Caddy left alone"
elif [[ ! -f "$CADDYFILE" ]]; then
  warn "no $CADDYFILE: the website runs on 127.0.0.1:$PORT; a web server has to pass $DOMAIN on to it:"
  show_block
elif grep -Eq "^[[:space:]]*reverse_proxy[[:space:]]+127\.0\.0\.1:$PORT[[:space:]]*$" "$CADDYFILE"; then
  echo "Caddy already passes $DOMAIN on to the website"
elif ((CADDY)); then
  NEW="$(mktemp)"
  rc=0
  python3 "$APP/web-src/web/deploy/caddy_site.py" "$CADDYFILE" "$DOMAIN" "127.0.0.1:$PORT" > "$NEW" || rc=$?
  if [[ $rc -eq 0 ]]; then
    BACKUP="$CADDYFILE.before-web-$(date +%Y%m%d-%H%M%S)"
    cp -p "$CADDYFILE" "$BACKUP"
    cat "$NEW" > "$CADDYFILE"
    if caddy validate --config "$CADDYFILE" --adapter caddyfile >/dev/null 2>&1 && systemctl reload caddy; then
      echo "Caddy now passes $DOMAIN on to the website (the old file: $BACKUP)"
    else
      cp -p "$BACKUP" "$CADDYFILE"
      systemctl reload caddy || true
      warn "Caddy did not accept the change: the old Caddyfile is back. Put this block in by hand:"
      show_block
    fi
  elif [[ $rc -ne 3 ]]; then
    warn "the Caddyfile was not changed (reason above). Replace the $DOMAIN block by:"
    show_block
  fi
  rm -f "$NEW"
else
  warn "Caddy still serves the old page. Run this script with --caddy, or replace the $DOMAIN block in $CADDYFILE by:"
  show_block
  echo "  then: sudo caddy validate --config $CADDYFILE && sudo systemctl reload caddy"
fi

say "room on the disk"
df -h "$DATA" | tail -1 | awk '{print "  " $4 " free of " $2 " (the gallery may take what gallery_cap_mb in web.toml allows)"}'
if ((OLD_PAGE)); then
  warn "installed and running, but $DOMAIN still shows the old page (see the Caddy lines above)"
  exit 5
fi
say "done"
