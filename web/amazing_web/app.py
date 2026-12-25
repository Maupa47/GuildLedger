"""The application: routes, static files, protected uploads, security headers."""

from __future__ import annotations

import asyncio
import contextlib
import logging
from pathlib import Path

from starlette.applications import Starlette
from starlette.concurrency import run_in_threadpool
from starlette.middleware import Middleware
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import FileResponse, PlainTextResponse, Response
from starlette.routing import Mount, Route
from starlette.staticfiles import StaticFiles

from . import catalog, jobs
from .config import Config
from .core import HERE, ROUTES, VERIFIED, Ctx, Templates
from .db import DB

CSP = ("default-src 'self'; img-src 'self' data: https://cdn.discordapp.com https://*.worldofwarcraft.com"
       " https://*.blizzard.com https://*.battle.net https://wow.zamimg.com https://i.ytimg.com;"
       " script-src 'self' https://wow.zamimg.com; style-src 'self' 'unsafe-inline' https://wow.zamimg.com;"
       " connect-src 'self' https://*.wowhead.com https://wow.zamimg.com; font-src 'self' https://wow.zamimg.com;"
       " frame-src https://www.youtube-nocookie.com https://player.twitch.tv https://clips.twitch.tv;"
       " frame-ancestors 'none'; base-uri 'self'; form-action 'self' https://discord.com; object-src 'none'")


class Headers(BaseHTTPMiddleware):
    async def dispatch(self, request: Request, call_next):
        resp = await call_next(request)
        h = resp.headers
        h.setdefault("Content-Security-Policy", CSP)
        h.setdefault("X-Content-Type-Options", "nosniff")
        h.setdefault("Referrer-Policy", "same-origin")
        h.setdefault("Permissions-Policy", "camera=(), microphone=(), geolocation=()")
        if request.app.state.cfg.secure:
            h.setdefault("Strict-Transport-Security", "max-age=31536000")
        path = request.url.path
        if path.startswith("/static/"):
            h["Cache-Control"] = "public, max-age=31536000, immutable" if "v=" in request.url.query else "public, max-age=3600"
        elif "Cache-Control" not in h:
            h["Cache-Control"] = "no-store" if request.cookies.get("amz_s") else "no-cache"
        return resp


async def media(request: Request) -> Response:
    """Uploaded pictures: verified members only (real names are in them). The landing picture: whoever is signed in
    (the page that shows it needs a sign-in too)."""
    name = request.path_params["name"]
    base = Path(request.app.state.cfg.files_dir).resolve()
    kind = request.path_params["kind"]
    if kind not in ("gallery", "thumb", "site") or "/" in name or name.startswith("."):
        return PlainTextResponse("Not found", 404)
    c = Ctx(request.app, request)
    c.load_user()
    if not c.user or (kind != "site" and c.level < VERIFIED):
        return PlainTextResponse("Sign in first", 403)
    f = (base / kind / name).resolve()
    if base not in f.parents or not f.is_file():
        return PlainTextResponse("Not found", 404)
    return FileResponse(f, headers={"Cache-Control": "private, max-age=86400" if kind != "site" else "private, max-age=3600"})


async def sw(request: Request) -> Response:
    return FileResponse(HERE / "static" / "js" / "sw.js", media_type="text/javascript",
                        headers={"Cache-Control": "no-cache", "Service-Worker-Allowed": "/"})


async def manifest(request: Request) -> Response:
    return FileResponse(HERE / "static" / "manifest.webmanifest", media_type="application/manifest+json")


async def robots(request: Request) -> Response:
    return PlainTextResponse("User-agent: *\nAllow: /$\nDisallow: /\n")


def create_app(cfg: Config) -> Starlette:
    from . import auth  # noqa: F401  (registers its routes)
    from .pages import admin, community, companion, guild, home, loot, me, officer, public, raids, roster  # noqa: F401

    catalog.configure(cfg.catalog_dirs())
    for sub in ("gallery", "thumb", "site"):
        Path(cfg.files_dir, sub).mkdir(parents=True, exist_ok=True)
    @contextlib.asynccontextmanager
    async def lifespan(app: Starlette):
        async def loop() -> None:
            while True:
                try:
                    await run_in_threadpool(jobs.tick, app.state.db, cfg)
                except Exception:                       # a failed round must not stop the next one
                    logging.getLogger("amazing_web").exception("background round failed")
                await asyncio.sleep(jobs.EVERY)
        task = asyncio.create_task(loop())
        try:
            yield
        finally:
            task.cancel()

    app = Starlette(lifespan=lifespan, routes=[
        *ROUTES,
        Route("/files/{kind}/{name}", media),
        Route("/sw.js", sw),
        Route("/manifest.webmanifest", manifest),
        Route("/robots.txt", robots),
        Mount("/static", StaticFiles(directory=HERE / "static"), name="static"),
    ], middleware=[Middleware(Headers)])
    app.state.cfg = cfg
    app.state.db = DB(cfg.archive_db, cfg.web_db)
    app.state.templates = Templates(cfg)

    async def not_found(request: Request, exc) -> Response:
        c = Ctx(request.app, request)
        c.load_user()
        return c.not_found()
    app.add_exception_handler(404, not_found)
    return app
