"""app_accounts: Telegram/Google kirish, ikki usulni bitta akkauntga ulash, sinxron birlashtirish, o'chirish.

Ishga tushirish: python tests/test_app_accounts.py
"""
import asyncio
import os
import sqlite3
import sys
import tempfile

import aiosqlite

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import app_accounts as A  # noqa: E402

DB = os.path.join(tempfile.mkdtemp(), "t.db")
con = sqlite3.connect(DB)
con.execute("CREATE TABLE watchlist (user_id INTEGER, anime_id INTEGER, PRIMARY KEY (user_id, anime_id))")
con.execute("CREATE TABLE watch_progress (user_id INTEGER, anime_id INTEGER, last_episode INTEGER DEFAULT 0, "
            "updated_at DATETIME, PRIMARY KEY (user_id, anime_id))")
con.commit()
con.close()


def anime(i):
    return {"id": i, "nom": f"A{i}"}


async def login(db, kind, ident, token=None):
    account_id = await A.account_by_token(db, token) if token else None
    code = await A.create_login(db, account_id)
    assert (await A.login_status(db, code))["status"] == "pending"
    ok, msg = await A.approve_login(db, code, kind, ident, name=f"{kind}-user")
    st = await A.login_status(db, code)
    return ok, msg, st


async def main():
    async with aiosqlite.connect(DB) as db:
        # Telegram bilan kirish → token bir marta beriladi
        ok, _, st = await login(db, "telegram", 111)
        assert ok and st["status"] == "approved" and st["account"]["telegram"], st
        tg_token = st["token"]
        code_used = await A.create_login(db)
        await A.approve_login(db, code_used, "telegram", 111)
        await A.login_status(db, code_used)
        assert (await A.login_status(db, code_used))["status"] == "done"  # ikkinchi marta token yo'q

        # Shu akkauntga Google ulash → bitta akkaunt, ikkala usul
        ok, _, st = await login(db, "google", "g-1", token=tg_token)
        assert ok and st["account"]["telegram"] and st["account"]["google"], st
        assert st["account"]["id"] == await A.account_by_token(db, tg_token)

        # Keyin Google bilan alohida kirish o'sha akkauntga tushadi
        ok, _, st = await login(db, "google", "g-1")
        assert st["account"]["id"] == await A.account_by_token(db, tg_token)

        # Boshqa akkauntdagi Telegram'ni ulab bo'lmaydi
        _, _, other = await login(db, "telegram", 222)
        ok, msg, st = await login(db, "telegram", 111, token=other["token"])
        assert not ok and st["status"] == "rejected" and "boshqa" in st["error"], (msg, st)

        # Rad etish
        code = await A.create_login(db)
        await A.reject_login(db, code)
        assert (await A.login_status(db, code))["status"] == "rejected"

        # Sinxron: ikki qurilma, har bir anime bo'yicha yangiroq vaqt yutadi
        acc = await A.account_by_token(db, tg_token)
        await A.sync(db, acc, {"fav": [{"id": 1, "t": 100, "on": True, "a": anime(1)},
                                       {"id": 2, "t": 100, "on": True, "a": anime(2)}],
                               "hist": [{"anime": anime(1), "dataId": 10, "qism": 3, "posMs": 5000, "ts": 100}]})
        merged = await A.sync(db, acc, {"fav": [{"id": 2, "t": 200, "on": False},          # 2-qurilmada o'chirildi
                                                {"id": 1, "t": 50, "on": False}],          # eski o'chirish — e'tiborsiz
                                        "hist": [{"anime": anime(1), "dataId": 11, "qism": 2, "posMs": 1, "ts": 90},
                                                 {"anime": anime(3), "dataId": 30, "qism": 1, "posMs": 0, "ts": 150}]})
        assert merged["fav"]["1"]["on"] and not merged["fav"]["2"]["on"] and merged["fav"]["2"]["a"] is None, merged
        assert merged["hist"]["1"]["qism"] == 3 and merged["hist"]["3"]["qism"] == 1, merged
        assert list(merged["hist"]) == ["3", "1"]  # yangisi birinchi

        # Serverda siqilgan holda saqlanadi
        blob = (await (await db.execute("SELECT data FROM app_sync WHERE account_id=?", (acc,))).fetchone())[0]
        assert isinstance(blob, bytes) and blob[:1] == b"\x78", blob[:4]  # zlib sarlavhasi

        # Botga ko'chirildi (Telegram ulangan): watchlist va watch_progress
        wl = {r[0] for r in await (await db.execute("SELECT anime_id FROM watchlist WHERE user_id=111")).fetchall()}
        assert wl == {1}, wl
        wp = dict(await (await db.execute("SELECT anime_id, last_episode FROM watch_progress WHERE user_id=111")).fetchall())
        assert wp == {1: 3, 3: 1}, wp

        # Yaroqsiz yozuvlar e'tiborsiz qoladi
        await A.sync(db, acc, {"fav": [{"id": "x"}, {}], "hist": [{"ts": 1}, "bad"]})

        # Chiqish va akkauntni o'chirish
        await A.logout(db, tg_token)
        assert await A.account_by_token(db, tg_token) is None
        await A.delete_account(db, acc)
        assert await A.account_info(db, acc) == {}
        assert not await (await db.execute("SELECT 1 FROM app_sync WHERE account_id=?", (acc,))).fetchone()
    print("OK")


asyncio.run(main())
