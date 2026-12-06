"""Ilova akkauntlari: Telegram yoki Google bilan kirish (ikkalasi bitta akkauntga ulanadi) va
saqlanganlar / ko'rish tarixini qurilmalar orasida sinxronlash.

Barcha funksiyalar ochiq aiosqlite ulanishini oladi — sayt (web_server) va bot bir xil mantiqni ishlatadi.
Sinxron ma'lumot serverda zlib bilan siqilgan JSON ko'rinishida saqlanadi.
"""
import hashlib
import json
import secrets
import time
import zlib

LOGIN_TTL = 600  # kirish so'rovi 10 daqiqa amal qiladi
MAX_FAV = 500
MAX_HIST = 100

_SCHEMA = (
    """CREATE TABLE IF NOT EXISTS app_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        telegram_id INTEGER UNIQUE,
        google_sub TEXT UNIQUE,
        name TEXT DEFAULT '',
        email TEXT DEFAULT '',
        photo TEXT DEFAULT '',
        created_at REAL NOT NULL
    )""",
    """CREATE TABLE IF NOT EXISTS app_tokens (
        token_hash TEXT PRIMARY KEY,
        account_id INTEGER NOT NULL,
        created_at REAL NOT NULL
    )""",
    """CREATE TABLE IF NOT EXISTS app_logins (
        code TEXT PRIMARY KEY,
        account_id INTEGER,
        status TEXT NOT NULL DEFAULT 'pending',
        error TEXT DEFAULT '',
        created_at REAL NOT NULL
    )""",
    """CREATE TABLE IF NOT EXISTS app_sync (
        account_id INTEGER PRIMARY KEY,
        data BLOB NOT NULL,
        updated_at REAL NOT NULL
    )""",
)

_IDENT_COL = {"telegram": "telegram_id", "google": "google_sub"}


async def ensure_schema(db) -> None:
    for sql in _SCHEMA:
        await db.execute(sql)


def _hash(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


async def create_login(db, account_id=None) -> str:
    """Yangi kirish so'rovi. account_id berilsa — mavjud akkauntga ikkinchi usulni ulash."""
    await ensure_schema(db)
    await db.execute("DELETE FROM app_logins WHERE created_at < ?", (time.time() - LOGIN_TTL * 3,))
    code = secrets.token_urlsafe(16)
    await db.execute("INSERT INTO app_logins (code, account_id, created_at) VALUES (?, ?, ?)",
                     (code, account_id, time.time()))
    await db.commit()
    return code


async def pending_login(db, code: str) -> bool:
    await ensure_schema(db)
    row = await (await db.execute("SELECT status, created_at FROM app_logins WHERE code=?", (code,))).fetchone()
    return bool(row) and row[0] == "pending" and time.time() - row[1] <= LOGIN_TTL


async def approve_login(db, code: str, kind: str, ident, name: str = "", email: str = "", photo: str = "") -> tuple:
    """Kirishni tasdiqlaydi (bot yoki Google callback). Qaytaradi: (ok, xabar)."""
    col = _IDENT_COL[kind]
    await ensure_schema(db)
    row = await (await db.execute("SELECT account_id, status, created_at FROM app_logins WHERE code=?", (code,))).fetchone()
    if not row or row[1] != "pending" or time.time() - row[2] > LOGIN_TTL:
        return False, "So'rov topilmadi yoki eskirgan. Ilovada qaytadan urinib ko'ring."
    link_to = row[0]
    owner = await (await db.execute(f"SELECT id FROM app_accounts WHERE {col}=?", (ident,))).fetchone()
    if link_to:
        if owner and owner[0] != link_to:
            msg = "Bu akkaunt boshqa AnimeUZ akkauntiga ulangan."
            await db.execute("UPDATE app_logins SET status='rejected', error=? WHERE code=?", (msg, code))
            await db.commit()
            return False, msg
        await db.execute(f"UPDATE app_accounts SET {col}=? WHERE id=?", (ident, link_to))
        account_id = link_to
    elif owner:
        account_id = owner[0]
    else:
        cur = await db.execute(f"INSERT INTO app_accounts ({col}, created_at) VALUES (?, ?)", (ident, time.time()))
        account_id = cur.lastrowid
    # Bo'sh maydonlarni to'ldiramiz: avval ulangan usulning nomi/rasmi ustidan yozilmaydi
    await db.execute(
        "UPDATE app_accounts SET name=CASE WHEN name='' THEN ? ELSE name END, "
        "email=CASE WHEN email='' THEN ? ELSE email END, photo=CASE WHEN photo='' THEN ? ELSE photo END WHERE id=?",
        (name or "", email or "", photo or "", account_id))
    await db.execute("UPDATE app_logins SET status='approved', account_id=? WHERE code=?", (account_id, code))
    await db.commit()
    return True, "Tasdiqlandi"


async def reject_login(db, code: str) -> None:
    await ensure_schema(db)
    await db.execute("UPDATE app_logins SET status='rejected', error='Rad etildi' WHERE code=? AND status='pending'", (code,))
    await db.commit()


async def login_status(db, code: str) -> dict:
    """Ilova shu yerdan so'raydi. Tasdiqlangan bo'lsa token BIR MARTA beriladi."""
    await ensure_schema(db)
    row = await (await db.execute("SELECT account_id, status, error, created_at FROM app_logins WHERE code=?", (code,))).fetchone()
    if not row:
        return {"status": "missing"}
    account_id, status, error, created = row
    if status == "pending":
        return {"status": "expired" if time.time() - created > LOGIN_TTL else "pending"}
    if status != "approved":
        return {"status": status, "error": error or ""}
    token = secrets.token_urlsafe(32)
    await db.execute("INSERT INTO app_tokens (token_hash, account_id, created_at) VALUES (?, ?, ?)",
                     (_hash(token), account_id, time.time()))
    await db.execute("UPDATE app_logins SET status='done' WHERE code=?", (code,))
    await db.commit()
    return {"status": "approved", "token": token, "account": await account_info(db, account_id)}


async def account_by_token(db, token: str):
    if not token:
        return None
    await ensure_schema(db)
    row = await (await db.execute("SELECT account_id FROM app_tokens WHERE token_hash=?", (_hash(token),))).fetchone()
    return row[0] if row else None


async def account_info(db, account_id: int) -> dict:
    row = await (await db.execute(
        "SELECT id, telegram_id, google_sub, name, email, photo FROM app_accounts WHERE id=?", (account_id,))).fetchone()
    if not row:
        return {}
    return {"id": row[0], "telegram": row[1] is not None, "google": row[2] is not None,
            "name": row[3], "email": row[4], "photo": row[5]}


async def logout(db, token: str) -> None:
    await db.execute("DELETE FROM app_tokens WHERE token_hash=?", (_hash(token),))
    await db.commit()


async def delete_account(db, account_id: int) -> None:
    """Akkauntni butunlay o'chiradi (Google Play talabi). Botdagi Telegram ma'lumotlariga tegilmaydi."""
    for table, col in (("app_tokens", "account_id"), ("app_sync", "account_id"),
                       ("app_logins", "account_id"), ("app_accounts", "id")):
        await db.execute(f"DELETE FROM {table} WHERE {col}=?", (account_id,))
    await db.commit()


# ── Sinxronlash ──

def _load(blob) -> dict:
    try:
        return json.loads(zlib.decompress(blob))
    except Exception:
        return {"fav": {}, "hist": {}}


def merge(stored: dict, incoming: dict) -> dict:
    """Har bir anime alohida: yangiroq vaqt yutadi. fav: {id: {t, on, a}}, hist: {id: {..., ts}}."""
    fav = dict(stored.get("fav") or {})
    for item in incoming.get("fav") or []:
        try:
            key, t = str(int(item["id"])), int(item.get("t") or 0)
        except (KeyError, TypeError, ValueError):
            continue
        if key not in fav or t > fav[key]["t"]:
            on = bool(item.get("on"))
            fav[key] = {"t": t, "on": on, "a": item.get("a") if on and isinstance(item.get("a"), dict) else None}
    hist = dict(stored.get("hist") or {})
    for entry in incoming.get("hist") or []:
        try:
            key, ts = str(int(entry["anime"]["id"])), int(entry["ts"])
        except (KeyError, TypeError, ValueError):
            continue
        if key not in hist or ts > int(hist[key].get("ts") or 0):
            hist[key] = entry
    fav = dict(sorted(fav.items(), key=lambda kv: kv[1]["t"], reverse=True)[:MAX_FAV])
    hist = dict(sorted(hist.items(), key=lambda kv: int(kv[1].get("ts") or 0), reverse=True)[:MAX_HIST])
    return {"fav": fav, "hist": hist}


async def sync(db, account_id: int, incoming: dict) -> dict:
    await ensure_schema(db)
    row = await (await db.execute("SELECT data FROM app_sync WHERE account_id=?", (account_id,))).fetchone()
    merged = merge(_load(row[0]) if row else {}, incoming)
    blob = zlib.compress(json.dumps(merged, ensure_ascii=False, separators=(",", ":")).encode(), 9)
    await db.execute("INSERT OR REPLACE INTO app_sync (account_id, data, updated_at) VALUES (?, ?, ?)",
                     (account_id, blob, time.time()))
    await _mirror_to_bot(db, account_id, merged)
    await db.commit()
    return merged


async def _mirror_to_bot(db, account_id: int, merged: dict) -> None:
    """Telegram ulangan bo'lsa: saqlanganlar → watchlist, oxirgi qism → watch_progress (bot ham ko'radi)."""
    row = await (await db.execute("SELECT telegram_id FROM app_accounts WHERE id=?", (account_id,))).fetchone()
    if not row or row[0] is None:
        return
    uid = row[0]
    try:
        for key, item in merged["fav"].items():
            if item["on"]:
                await db.execute("INSERT OR IGNORE INTO watchlist (user_id, anime_id) VALUES (?, ?)", (uid, int(key)))
            else:
                await db.execute("DELETE FROM watchlist WHERE user_id=? AND anime_id=?", (uid, int(key)))
        for key, entry in merged["hist"].items():
            await db.execute(
                "INSERT INTO watch_progress (user_id, anime_id, last_episode, updated_at) VALUES (?, ?, ?, CURRENT_TIMESTAMP) "
                "ON CONFLICT(user_id, anime_id) DO UPDATE SET last_episode=MAX(last_episode, excluded.last_episode), "
                "updated_at=CURRENT_TIMESTAMP",
                (uid, int(key), int(entry.get("qism") or 0)))
    except Exception as exc:  # bot jadvallari yo'q (test bazasi) — ilova sinxroni baribir ishlaydi
        print(f"[app_accounts] botga ko'chirilmadi: {exc}")
