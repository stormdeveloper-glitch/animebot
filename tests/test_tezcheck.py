"""TezCheck VIP to'lovi: VIP faqat haqiqiy to'lovga va bir marta beriladi, webhook imzosi tekshiriladi.

Ishga tushirish: python tests/test_tezcheck.py
"""
import asyncio
import hashlib
import hmac
import json
import os
import sys
import tempfile
import time
from datetime import date, timedelta

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import aiosqlite  # noqa: E402
from aiohttp.test_utils import TestClient, TestServer  # noqa: E402

import database  # noqa: E402
import web_server  # noqa: E402
from utils import tezcheck  # noqa: E402

DB = os.path.join(tempfile.mkdtemp(), "t.db")
database.DB_PATH = tezcheck.DB_PATH = web_server.DB_PATH = DB
tezcheck.TEZCHECK_API_KEY, tezcheck.TEZCHECK_CASH_DESK = "k", "d"
tezcheck.TEZCHECK_WEBHOOK_SECRET = "whsec_test"

calls, notified, bills = [], [], {}


async def fake_api(path, body=None, method="POST"):
    calls.append((path, body))
    await asyncio.sleep(0)
    if path == "/bills":
        bill_id = f"link_{len(bills) + 1}"
        bills[bill_id] = {
            "bill": {"id": bill_id, "paid": False, "livemode": None, **body}, "payment": None,
        }
        return {"bill": {"id": bill_id}, "payment_url": "https://pay.example/" + bill_id}
    return bills[path.rsplit("/", 1)[1]]


async def fake_notify(bot, order):
    notified.append(order["id"])


tezcheck.api_call, tezcheck.notify_paid = fake_api, fake_notify
web_server.BOT_TOKEN = "1:test"


def pay(bill_id, **bill):
    bills[bill_id]["bill"].update({"paid": True, "livemode": True, **bill})
    bills[bill_id]["payment"] = {"state": "succeeded"}


def signed(event, ts=None, secret="whsec_test", prefix="v1="):
    raw, ts = json.dumps(event).encode(), str(ts or int(time.time()))
    sig = hmac.new(secret.encode(), f"{ts}.whd_1.".encode() + raw, hashlib.sha256).hexdigest()
    return {"data": raw, "headers": {
        "X-Checkout-Timestamp": ts, "X-Checkout-Delivery": "whd_1", "X-Checkout-Signature": "v1=eski," + prefix + sig}}


async def vip(user_id):
    async with aiosqlite.connect(DB) as db:
        return await (await db.execute("SELECT kun, date FROM vip_status WHERE user_id=?", (user_id,))).fetchone()


def after(days):
    return (days, (date.today() + timedelta(days=days)).isoformat())


async def main():
    await database.init_sqlite_db()
    await database.init_sqlite_db()  # qayta ishga tushganda ustunlar xato bermaydi

    _, url = await tezcheck.create_vip_bill(7, 30, 5000)
    assert url.startswith("https://") and calls[0][1]["amount_minor"] == 500000  # tiyin
    assert (await tezcheck.settle("link_1"))[0] == "unpaid" and await vip(7) is None

    # Sinov to'lovi va boshqa summa VIP bermaydi
    pay("link_1", livemode=False)
    assert (await tezcheck.settle("link_1"))[0] == "test"
    pay("link_1", amount_minor=100)
    assert (await tezcheck.settle("link_1"))[0] == "mismatch" and await vip(7) is None

    # Webhook va tugma bir vaqtda: VIP bir marta
    pay("link_1", amount_minor=500000)
    res = await asyncio.gather(*(tezcheck.settle("link_1") for _ in range(5)))
    assert sorted(r[0] for r in res) == ["done"] * 4 + ["paid"], res
    assert await vip(7) == after(30), await vip(7)
    assert (await tezcheck.settle("link_yoq"))[0] == "unknown"

    async with TestClient(TestServer(web_server.create_app())) as client:
        async def hook(**kw):
            return (await client.post("/webhooks/tezcheck", **kw)).status

        # Uzaytirish qolgan kunlarning ustiga qo'shiladi; takroriy webhook ta'sir qilmaydi
        await tezcheck.create_vip_bill(7, 60, 10000)
        event = {"type": "payment.succeeded", "data": {"bill_id": "link_2"}}
        assert await hook(**signed(event)) == 503  # API hali "to'lanmagan" deydi -> qayta yuborilsin
        pay("link_2")
        assert await hook(**signed(event, secret="boshqa")) == 401
        assert await hook(**signed(event, ts=int(time.time()) - 1000)) == 401
        assert await hook(**signed(event, prefix="v2=")) == 401
        assert await hook(data=b"{}") == 401
        assert await vip(7) == after(30)
        assert await hook(**signed(event)) == 200 and await hook(**signed(event)) == 200
        assert await vip(7) == after(90) and notified == [2], (await vip(7), notified)
        assert await hook(**signed({"type": "payment.failed", "data": {"bill_id": "link_2"}})) == 200
        assert await hook(**signed([])) == 400

    # Muddati o'tgan VIP bugundan hisoblanadi
    async with aiosqlite.connect(DB) as db:
        await db.execute("INSERT INTO vip_status (user_id, kun, date) VALUES (8, 30, '2020-01-01')")
        await tezcheck.grant_vip(db, 8, 30)
        await db.commit()
    assert await vip(8) == after(30)

    assert all(map(tezcheck.is_uzs, ("so'm", "soʻm", "UZS", "so‘m"))) and not tezcheck.is_uzs("$")
    tezcheck.TEZCHECK_WEBHOOK_SECRET = ""
    assert not tezcheck.verify_webhook(signed({}, secret="")["headers"], b"{}")  # kalitsiz hech narsa o'tmaydi
    print("test_tezcheck: hammasi o'tdi")


asyncio.run(main())
