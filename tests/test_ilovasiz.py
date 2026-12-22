""""Ilovasiz" anime/kino: Android va Windows ilovalariga berilmaydi, sayt va botda qoladi.

Ishga tushirish: python tests/test_ilovasiz.py
"""
import asyncio
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import aiosqlite  # noqa: E402
from aiohttp.test_utils import TestClient, TestServer  # noqa: E402

import database  # noqa: E402
import utils.firebase  # noqa: E402
import web_server  # noqa: E402
from handlers import admin_handlers  # noqa: E402

DB = os.path.join(tempfile.mkdtemp(), "t.db")
database.DB_PATH = web_server.DB_PATH = admin_handlers.DB_PATH = DB
DESKTOP = {"User-Agent": "Dart/3.9 (dart:io)"}
SITE = {"User-Agent": "Mozilla/5.0"}


async def ok(*_):
    return None


async def fake_info(_):
    return {"url": "x"}


utils.firebase.check_app_request = ok  # App Check bu testda tekshirilmaydi
web_server.resolve_file_id = fake_info


async def main():
    await database.init_sqlite_db()
    base = dict(nom="Ochiq", qismi="1", davlat="Y", tili="O", yili="2020", janri="D", status="Yakunlangan", fandub="F")
    assert await admin_handlers.insert_anime_from_state(base, "r") == 1
    assert await admin_handlers.insert_anime_from_state({**base, "nom": "Yashirin kino", "ilovasiz": 1}, "r") == 2
    async with aiosqlite.connect(DB) as db:
        await db.execute("INSERT INTO anime_datas (id, file_id, qism) VALUES (1,'f1',1), (2,'f2',1)")
        await db.execute("INSERT INTO anime_edits (source_url, video_url, anime_id) VALUES ('s','v',2)")
        await db.commit()

    async with TestClient(TestServer(web_server.create_app())) as client:
        async def get(path, headers):
            return await (await client.get(path, headers=headers)).json()

        async def ids(path, headers):
            return sorted(a["id"] for a in (await get(path, headers))["animes"])

        assert await ids("/api/animes", SITE) == [1, 2]
        assert await ids("/api/animes", DESKTOP) == [1]
        assert await ids("/api/animes?q=yashirin", DESKTOP) == []
        assert await ids("/api/app/animes", SITE) == [1]
        for path, headers, total in (
            ("/api/episodes/2", SITE, 1), ("/api/episodes/2", DESKTOP, 0), ("/api/episodes/1", DESKTOP, 1),
            ("/api/app/episodes/2", SITE, 0), ("/api/app/episodes/1", SITE, 1),
        ):
            assert (await get(path, headers))["total"] == total, (path, headers)
        assert (await client.get("/api/app/stream/2")).status == 404
        assert (await get("/api/anime-edits", SITE))["edits"][0]["anime_id"] == 2
        assert (await get("/api/anime-edits", DESKTOP))["edits"][0]["anime_id"] is None

        # Admin panel: ro'yxatda belgi bor, yuborilmagan maydon belgini o'chirmaydi
        web_server._admin_authorized = lambda req: True
        form = {"nom": "Yashirin kino", "nom_en": "X", "rams": "r", "tavsif": "t"}
        flag = lambda d: {a["id"]: a["ilovasiz"] for a in d["animes"]}  # noqa: E731
        assert flag(await get("/api/admin/animes", SITE)) == {1: 0, 2: 1}
        assert (await client.put("/api/admin/animes/2", json=form)).status == 200
        assert flag(await get("/api/admin/animes", SITE))[2] == 1
        assert (await client.put("/api/admin/animes/2", json={**form, "ilovasiz": "0"})).status == 200
        assert flag(await get("/api/admin/animes", SITE))[2] == 0
        assert (await client.post("/api/admin/animes", json={**form, "ilovasiz": "1"})).status == 200
        assert flag(await get("/api/admin/animes", SITE))[3] == 1

    assert "Yashirin" in (await web_server.run_tool("search_local_anime", "Yashirin"))[0]
    async with aiosqlite.connect(DB) as db:
        await db.execute("UPDATE animelar SET ilovasiz=1 WHERE id=2")
        await db.commit()
    assert "topilmadi" in (await web_server.run_tool("search_local_anime", "Yashirin", True))[0]
    print("test_ilovasiz: hammasi o'tdi")


asyncio.run(main())
