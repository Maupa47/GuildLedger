#!/usr/bin/env python3
"""Points the guild's site in a Caddyfile at the website (reverse proxy), leaving every other site alone.

    python3 caddy_site.py /etc/caddy/Caddyfile amazing-forever.com 127.0.0.1:8137

Prints the new Caddyfile; exit code 0 = changed, 3 = already done (prints nothing), 4 = cannot do it safely
(the reason goes to stderr). Standard library only: it runs on the server before anything is installed.
"""

from __future__ import annotations

import re
import sys

BODY = """\tencode zstd gzip
\trequest_body {{
\t\tmax_size 40MB
\t}}
\treverse_proxy {upstream}
\theader {{
\t\t-Server
\t}}
"""


def _blocks(text: str) -> list[tuple[int, int, int, str]] | None:
    """Top-level blocks as (start of header line, index of '{', index after the closing '}', header). None = unbalanced."""
    out, depth, i, line_start, open_at, header = [], 0, 0, 0, -1, ""
    n = len(text)
    while i < n:
        ch = text[i]
        if ch == "\n":
            line_start = i + 1
        elif ch == "#" and (i == 0 or text[i - 1] in " \t\n"):
            j = text.find("\n", i)
            i = n if j < 0 else j
            continue
        elif ch in "\"`":
            j = text.find(ch, i + 1)
            if j < 0:
                return None
            i = j
        elif ch == "{" and (i + 1 >= n or text[i + 1] in " \t\r\n") and (i == 0 or text[i - 1] in " \t\n"):
            if depth == 0:
                open_at, header, start = i, text[line_start:i].strip(), line_start
            depth += 1
        elif ch == "}" and (i == 0 or text[i - 1] in " \t\n") and (i + 1 >= n or text[i + 1] in " \t\r\n"):
            depth -= 1
            if depth < 0:
                return None
            if depth == 0:
                out.append((start, open_at, i + 1, header))
        i += 1
    return out if depth == 0 else None


def _hosts(header: str) -> set[str]:
    hosts = set()
    for addr in re.split(r"[,\s]+", header):
        addr = re.sub(r"^https?://", "", addr.strip())
        addr = addr.split("/")[0].split(":")[0].lower()
        if addr:
            hosts.add(addr)
    return hosts


BUSY = re.compile(r"^\s*(reverse_proxy|php_fastcgi|handle|handle_path|route|redir|respond)\b", re.M)
ON_ERROR = re.compile(r"^[ \t]*handle_errors\b[^\n{]*\{[ \t]*$", re.M)


def _busy(inner: str) -> bool:
    """Does the site do more than serve files? What it does only on an error (`handle_errors { ... }`, such as
    sending a missing page back to the start) belongs to the file server and does not count."""
    plain, i = [], 0
    for m in ON_ERROR.finditer(inner):
        if m.start() < i:
            continue
        depth, j = 1, m.end()
        while j < len(inner) and depth:
            depth += {"{": 1, "}": -1}.get(inner[j], 0)
            j += 1
        plain.append(inner[i:m.start()])
        i = j
    plain.append(inner[i:])
    return bool(BUSY.search("".join(plain)))


def rewrite(text: str, domain: str, upstream: str) -> tuple[str | None, str]:
    """(the new Caddyfile or None, what happened)."""
    blocks = _blocks(text)
    if blocks is None:
        return None, "the Caddyfile's braces do not match; not touching it"
    body = BODY.format(upstream=upstream)
    lines = [ln for ln in text.splitlines() if ln.strip() and not ln.strip().startswith("#")]
    if not blocks and lines:
        # the short form: one site, its address on the first line, no braces
        if domain.lower() not in _hosts(lines[0]):
            return None, "the Caddyfile holds one site in the short form and it is not ours; change it by hand"
        rest = "\n".join(lines[1:])
        if re.search(r"^\s*reverse_proxy\s+" + re.escape(upstream) + r"\s*$", rest, re.M):
            return text, "already points at the website"
        if _busy(rest):
            return None, f"the {domain} site does more than serve files; change it by hand"
        return f"{lines[0].strip()} {{\n{body}}}\n", "replaced the site's file server by the website"
    mine = [b for b in blocks if domain.lower() in _hosts(b[3])]
    if len(mine) > 1:
        return None, f"{domain} has more than one site block; not touching it"
    if not mine:
        sep = "" if not text.strip() else ("\n" if text.endswith("\n") else "\n\n")
        return text + sep + f"{domain} {{\n{body}}}\n", "added a site block"
    _, open_at, end, _ = mine[0]
    inner = text[open_at + 1:end - 1]
    if re.search(r"^\s*reverse_proxy\s+" + re.escape(upstream) + r"\s*$", inner, re.M):
        return text, "already points at the website"
    if _busy(inner):
        return None, f"the {domain} block does more than serve files; change it by hand"
    return text[:open_at + 1] + "\n" + body + "}" + text[end:], "replaced the site's file server by the website"


def main(argv: list[str]) -> int:
    if len(argv) != 4:
        print(__doc__, file=sys.stderr)
        return 2
    path, domain, upstream = argv[1:]
    with open(path, encoding="utf-8") as f:
        text = f.read()
    new, what = rewrite(text, domain, upstream)
    print(what, file=sys.stderr)
    if new is None:
        return 4
    if new == text:
        return 3
    sys.stdout.write(new)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
