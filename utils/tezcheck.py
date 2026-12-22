"""TezCheck (Click/Payme) orqali VIP to'lovi. Hujjat: https://tezcheck.uz/api-docs

Oqim: create_vip_bill() havola beradi -> mijoz to'laydi -> webhook yoki "To'lovni tekshirish"
tugmasi settle() ni chaqiradi. Webhook faqat signal: VIP har doim API'dan qayta so'ralgan
javob (paid + livemode + summa) bo'yicha va har bir to'lovga bir marta beriladi.
"""
import asyncio
import hashlib
import hmac
import html
import logging
import time
from datetime import date, datetime, timedelta

import aiohttp
import aiosqlite

from config import (
    BOT_USERNAME, DB_PATH, TEZCHECK_API_KEY, TEZCHECK_CASH_DESK, TEZCHECK_WEBHOOK_SECRET,
)
from utils.tenant import current_tenant

logger = logging.getLogger("tezcheck")

API_URL = "https://api.tezcheck.uz/api/merchant/v1"
VIP_PLANS = (30, 60, 90)


class TezcheckError(Exception):
    pass


def enabled() -> bool:
    """Klon botlarda o'chiq: pul asosiy bot egasining kassasiga tushib ketmasin."""
    return bool(TEZCHECK_API_KEY and TEZCHECK_CASH_DESK) and not current_tenant()


def is_uzs(currency: str) -> bool:
    letters = "".join(ch for ch in (currency or "").lower() if ch.isascii() and ch.isalpha())
    return letters in {"som", "sum", "uzs"}


async def api_call(path: str, body: dict | None = None, method: str = "POST") -> dict:
    headers = {
        "Authorization": f"Bearer {TEZCHECK_API_KEY}",
        "X-Cash-Desk-Code": TEZCHECK_CASH_DESK,
        "Accept": "application/json",
    }
    try:
        # Webhook javobi 10 soniyadan oshmasligi kerak, shuning uchun 8
        async with aiohttp.ClientSession(timeout=aiohttp.ClientTimeout(total=8)) as session:
            async with session.request(method, API_URL + path, json=body, headers=headers) as resp:
                payload = await resp.json(content_type=None)
                status = resp.status
    except (aiohttp.ClientError, asyncio.TimeoutError, ValueError) as e:
        raise TezcheckError(f"ulanish xatosi: {type(e).__name__}") from e
    if status >= 300 or not isinstance(payload, dict) or not isinstance(payload.get("data"), dict):
        err = payload.get("error") if isinstance(payload, dict) else None
        err = err if isinstance(err, dict) else {}
        raise TezcheckError(f"HTTP {status} {err.get('code', '')} ({err.get('request_id', '')})")
    return payload["data"]


async def create_vip_bill(user_id: int, days: int, amount: int) -> tuple[int, str]:
    """To'lov yozuvi va hisob yaratadi: (payment_id, to'lov havolasi). amount — so'mda."""
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            "INSERT INTO payments (user_id, amount, purpose, status, vip_days) "
            "VALUES (?, ?, 'vip_subscription', 'awaiting', ?)",
            (user_id, amount, days),
        )
        payment_id = cur.lastrowid
        await db.commit()

    try:
        body = {
            "amount_minor": amount * 100,  # tiyin
            "title": f"AnimeUZ VIP {days} kun #{payment_id}",
            "external_reference": f"vip-{payment_id}",
        }
        if BOT_USERNAME:
            body["return_url"] = f"https://t.me/{BOT_USERNAME.lstrip('@')}"
        data = await api_call("/bills", body)
        bill_id = (data.get("bill") or {}).get("id")
        url = data.get("payment_url") or ""
        if not bill_id or not url.startswith("https://"):
            raise TezcheckError("javobda hisob yoki havola yo'q")
    except TezcheckError as e:
        logger.error("Hisob yaratilmadi (#%s): %s", payment_id, e)
        await _update_payment("status", "failed", payment_id)
        raise
    await _update_payment("bill_id", bill_id, payment_id)
    return payment_id, url


async def _update_payment(column: str, value: str, payment_id: int) -> None:
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(f"UPDATE payments SET {column}=? WHERE id=?", (value, payment_id))
        await db.commit()


async def grant_vip(db: aiosqlite.Connection, user_id: int, days: int) -> str:
    """VIP beradi yoki qolgan muddat ustiga qo'shadi; tugash sanasini qaytaradi. Commit chaqiruvchida."""
    async with db.execute("SELECT date FROM vip_status WHERE user_id=?", (user_id,)) as c:
        row = await c.fetchone()
    today = date.today()
    try:
        start = max(today, datetime.strptime(row[0], "%Y-%m-%d").date())
    except (TypeError, ValueError):
        start = today
    expiry = start + timedelta(days=days)
    await db.execute(
        "INSERT INTO vip_status (user_id, kun, date) VALUES (?, ?, ?) "
        "ON CONFLICT(user_id) DO UPDATE SET kun=excluded.kun, date=excluded.date",
        (user_id, (expiry - today).days, expiry.isoformat()),
    )
    return expiry.isoformat()


async def settle(bill_id: str) -> tuple[str, dict]:
    """Hisobni TezCheck'dan tekshiradi va to'langan bo'lsa VIP beradi.

    Holat: paid (hozir berildi), done (avval berilgan), unpaid, test (haqiqiy pul emas),
    mismatch (summa/buyurtma mos emas), unknown (bizning hisob emas).
    """
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT id, user_id, amount, vip_days, status FROM payments WHERE bill_id=?", (bill_id,)
        ) as c:
            row = await c.fetchone()
    if not row:
        return "unknown", {}
    order = dict(zip(("id", "user_id", "amount", "days", "status"), row))
    if order["status"] != "awaiting":
        return "done", order

    data = await api_call(f"/bills/{bill_id}")
    bill, payment = data.get("bill") or {}, data.get("payment") or {}
    if bill.get("paid") is not True or payment.get("state") != "succeeded":
        return "unpaid", order
    if bill.get("livemode") is not True:
        return "test", order
    if bill.get("amount_minor") != order["amount"] * 100 or bill.get("external_reference") != f"vip-{order['id']}":
        logger.error("To'lov #%s mos kelmadi: bill=%s", order["id"], bill_id)
        return "mismatch", order

    async with aiosqlite.connect(DB_PATH) as db:
        # Webhook va tugma bir vaqtda kelsa ham faqat bittasi 'awaiting' ni egallaydi
        cur = await db.execute(
            "UPDATE payments SET status='approved' WHERE id=? AND status='awaiting'", (order["id"],)
        )
        if cur.rowcount != 1:
            return "done", order
        order["expiry"] = await grant_vip(db, order["user_id"], order["days"])
        await db.commit()
    return "paid", order


def verify_webhook(headers, raw: bytes) -> bool:
    """X-Checkout-Signature: v1=HMAC-SHA256("{timestamp}.{delivery}.{raw_body}"), ±5 daqiqa."""
    timestamp = headers.get("X-Checkout-Timestamp", "")
    if not TEZCHECK_WEBHOOK_SECRET or not (timestamp.isascii() and timestamp.isdigit()):
        return False
    if abs(time.time() - int(timestamp)) > 300:
        return False
    signed = f"{timestamp}.{headers.get('X-Checkout-Delivery', '')}.".encode() + raw
    expected = "v1=" + hmac.new(TEZCHECK_WEBHOOK_SECRET.encode(), signed, hashlib.sha256).hexdigest()
    # Maxfiy kalit almashtirilayotganda sarlavhada ikkita imzo keladi
    return any(
        hmac.compare_digest(expected.encode(), part.strip().encode("utf-8", "replace"))
        for part in headers.get("X-Checkout-Signature", "").split(",")
    )


async def notify_paid(bot, order: dict) -> None:
    """Foydalanuvchi va adminlarga xabar. VIP allaqachon berilgan — xato bo'lsa faqat logga yoziladi."""
    from utils import payment_admin_ids
    user_text = (
        f"✅ <b>To'lov qabul qilindi, VIP faollashdi!</b>\n\n"
        f"💎 Muddati: <b>{order['days']} kun</b>\n"
        f"📅 Tugash: <b>{order['expiry']}</b>\n"
        f"💵 To'langan: <b>{order['amount']} so'm</b>"
    )
    admin_text = (
        f"💎 <b>TezCheck: yangi VIP to'lov</b>\n\n"
        f"👤 User: <code>{order['user_id']}</code>\n"
        f"📅 Muddati: <b>{order['days']} kun</b>\n"
        f"💰 Summa: <b>{order['amount']} so'm</b>\n"
        f"🆔 To'lov ID: #{order['id']}"
    )
    for chat_id, text in [(order["user_id"], user_text), *((a, admin_text) for a in payment_admin_ids())]:
        try:
            await bot.send_message(chat_id, text, parse_mode="HTML")
        except Exception as e:
            logger.warning("To'lov #%s xabari yuborilmadi (%s): %s", order["id"], chat_id, e)


async def status_text(webhook_url: str) -> str:
    """Admin uchun sozlama tekshiruvi (/tezcheck)."""
    if not enabled():
        return "⚪ TezCheck o'chiq: TEZCHECK_API_KEY va TEZCHECK_CASH_DESK kiritilmagan. VIP chek orqali ishlaydi."
    try:
        data = await api_call("/me", method="GET")
    except TezcheckError as e:
        return f"❌ TezCheck ulanmadi: <code>{html.escape(str(e))}</code>"
    desk = html.escape(str((data.get("cash_desk") or {}).get("name", "?")))
    hook = "✅ kiritilgan" if TEZCHECK_WEBHOOK_SECRET else "❌ TEZCHECK_WEBHOOK_SECRET kiritilmagan"
    return (
        f"✅ <b>TezCheck ulangan</b>\n\n🏪 Kassa: <b>{desk}</b>\n🔐 Webhook kaliti: {hook}\n"
        f"🔗 Webhook manzili:\n<code>{html.escape(webhook_url)}</code>"
    )
