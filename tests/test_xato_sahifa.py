"""404/403 sahifasi faqat brauzer ochgan sahifada chiqadi, API va fayl javoblari o'zgarmaydi."""
import asyncio
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from aiohttp import web
from aiohttp.test_utils import TestClient, TestServer

import web_server as ws


async def main():
    async def yopiq(r):
        return web.Response(status=403)

    async def api(r):
        return web.json_response({"ok": False}, status=404)

    app = web.Application(middlewares=[ws.security_headers_middleware])
    app.router.add_get("/yopiq", yopiq)
    app.router.add_get("/api/x", api)
    app.router.add_get("/offline", ws.serve_offline)
    app.router.add_get("/sw.js", ws.serve_sw)
    html = {"Accept": "text/html,*/*"}
    async with TestClient(TestServer(app)) as c:
        for path, status, matn in (("/yoq", 404, "Sahifa topilmadi"), ("/yopiq", 403, "kirish yopiq"), ("/offline", 200, "Internet yo'q")):
            r = await c.get(path, headers=html)
            t = await r.text()
            assert r.status == status and matn in t and "{{" not in t, (path, r.status)
        r = await c.get("/api/x", headers=html)
        assert r.status == 404 and (await r.json()) == {"ok": False}
        r = await c.get("/yoq.png", headers={"Accept": "image/*"})
        assert r.status == 404 and "<html" not in await r.text()
        r = await c.get("/sw.js")
        assert r.status == 200 and "javascript" in r.headers["Content-Type"]


asyncio.run(main())
print("OK")
