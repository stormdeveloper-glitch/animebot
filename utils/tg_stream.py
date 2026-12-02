"""Telegramdan videoni MTProto orqali bo'laklab o'qish (Bot API 20 MB cheklovisiz).

Bot tokeni faqat serverda: ilova videoni /api/app/stream/{data_id} orqali oladi.
Har DC uchun bitta media sessiya ochiq turadi va hamma so'rovlar uni qayta ishlatadi
(Pyrofork'ning get_file'i har chaqiruvda yangi sessiya ochib, FLOOD_WAIT xavfini oshiradi).
"""
import asyncio
import hashlib
import os
import time

import aiosqlite
from pyrogram import Client, raw
from pyrogram.errors import BadRequest, RPCError
from pyrogram.file_id import FileId, FileType
from pyrogram.session import Auth, Session

from config import BOT_TOKEN, DATA_DIR, DB_PATH, TG_API_HASH, TG_API_ID

CHUNK = 1024 * 1024  # Telegram upload.getFile 1 MB bo'laklari
MAX_CHUNKS = 4096    # 4 GB (premium fayl chegarasi)

_client: Client | None = None
_lock = asyncio.Lock()
_sessions: dict[int, Session] = {}
_sessions_lock = asyncio.Lock()
_sizes: dict[str, int] = {}

# Server diskidagi vaqtinchalik kesh: ommabop qism Telegram'dan bir marta olinadi, keyin diskdan beriladi.
# Uzoq saqlanmaydi — doimiy nusxa foydalanuvchi telefonida (ilova keshi).
CACHE_DIR = os.path.join(DATA_DIR, "stream_cache")
CACHE_MAX_BYTES = int(float(os.getenv("STREAM_CACHE_GB", "3")) * 1024 ** 3)
CACHE_TTL = int(float(os.getenv("STREAM_CACHE_HOURS", "6")) * 3600)
_fills: dict[str, asyncio.Task] = {}
_fill_sem = asyncio.Semaphore(2)  # bir vaqtda ko'pi bilan 2 ta fayl Telegram'dan keshga yuklanadi
_cleaner: asyncio.Task | None = None


def enabled() -> bool:
    return bool(TG_API_ID and TG_API_HASH and BOT_TOKEN)


async def client() -> Client:
    global _client
    async with _lock:
        if _client is None:
            c = Client("stream_bot", api_id=TG_API_ID, api_hash=TG_API_HASH, bot_token=BOT_TOKEN,
                       workdir=DATA_DIR, no_updates=True)  # updatelar aiogram'da qoladi
            await c.start()
            _client = c
    return _client


async def _session(dc_id: int) -> Session:
    async with _sessions_lock:
        s = _sessions.get(dc_id)
        if s is None:
            c = await client()
            test = await c.storage.test_mode()
            if dc_id == await c.storage.dc_id():
                s = Session(c, dc_id, await c.storage.auth_key(), test, is_media=True)
                await s.start()
            else:
                s = Session(c, dc_id, await Auth(c, dc_id, test).create(), test, is_media=True)
                await s.start()
                exported = await c.invoke(raw.functions.auth.ExportAuthorization(dc_id=dc_id))
                await s.invoke(raw.functions.auth.ImportAuthorization(id=exported.id, bytes=exported.bytes))
            _sessions[dc_id] = s
        return s


async def _drop_session(dc_id: int) -> None:
    async with _sessions_lock:
        s = _sessions.pop(dc_id, None)
    if s:
        try:
            await s.stop()
        except Exception:
            pass


def _location(fid: FileId):
    if fid.file_type == FileType.PHOTO:
        return raw.types.InputPhotoFileLocation(
            id=fid.media_id, access_hash=fid.access_hash,
            file_reference=fid.file_reference, thumb_size=fid.thumbnail_size)
    return raw.types.InputDocumentFileLocation(
        id=fid.media_id, access_hash=fid.access_hash,
        file_reference=fid.file_reference, thumb_size=fid.thumbnail_size)


async def _read(fid: FileId, index: int) -> bytes:
    """index-bo'lakni o'qiydi. Fayl oxiridan keyin b"" qaytaradi; tarmoq xatosida bir marta qayta ulanadi."""
    req = raw.functions.upload.GetFile(location=_location(fid), offset=index * CHUNK, limit=CHUNK)
    for attempt in (1, 2):
        try:
            r = await (await _session(fid.dc_id)).invoke(req, sleep_threshold=30)
            break
        except RPCError:
            raise
        except Exception:
            await _drop_session(fid.dc_id)  # uzilgan sessiya — yangisini ochamiz
            if attempt == 2:
                raise
    if isinstance(r, raw.types.upload.File):
        return r.bytes
    # CDN redirect (botlarda kam uchraydi) — Pyrofork'ning to'liq yo'liga topshiramiz
    async for part in (await client()).get_file(fid, limit=1, offset=index):
        return part
    return b""


async def _exists(fid: FileId, index: int) -> bool:
    try:
        return bool(await _read(fid, index))
    except BadRequest:
        return False  # OFFSET_INVALID: fayl chegarasidan tashqari


async def _db_size(file_id: str) -> int | None:
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("CREATE TABLE IF NOT EXISTS tg_file_sizes (file_id TEXT PRIMARY KEY, size INTEGER NOT NULL)")
        async with db.execute("SELECT size FROM tg_file_sizes WHERE file_id=?", (file_id,)) as c:
            row = await c.fetchone()
    return row[0] if row else None


async def _save_size(file_id: str, size: int) -> None:
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("INSERT OR REPLACE INTO tg_file_sizes (file_id, size) VALUES (?, ?)", (file_id, size))
        await db.commit()


async def file_size(file_id: str) -> int:
    """Bot file_id'da hajm yo'q: bir marta ikkilik qidiruv bilan o'lchab (~12 so'rov), bazaga yozamiz."""
    if file_id in _sizes:
        return _sizes[file_id]
    size = await _db_size(file_id)
    if size is None:
        fid = FileId.decode(file_id)
        if not await _exists(fid, 0):
            raise FileNotFoundError(file_id)
        lo, hi = 0, MAX_CHUNKS  # lo — mavjud bo'lak, hi — mavjud bo'lmagan
        while hi - lo > 1:
            mid = (lo + hi) // 2
            if await _exists(fid, mid):
                lo = mid
            else:
                hi = mid
        size = lo * CHUNK + len(await _read(fid, lo))
        await _save_size(file_id, size)
    _sizes[file_id] = size
    return size


def parse_range(header: str, size: int) -> tuple[int, int] | None:
    """'bytes=a-b' -> (a, b) inklyuziv; noto'g'ri bo'lsa None."""
    if not header.startswith("bytes="):
        return None
    start_s, _, end_s = header[6:].split(",")[0].strip().partition("-")
    try:
        if start_s == "":
            start, end = max(0, size - int(end_s)), size - 1
        else:
            start, end = int(start_s), min(int(end_s), size - 1) if end_s else size - 1
    except ValueError:
        return None
    return (start, end) if 0 <= start <= end < size else None


def _cache_file(file_id: str) -> str:
    return os.path.join(CACHE_DIR, hashlib.sha1(file_id.encode()).hexdigest() + ".mp4")


def cached_path(file_id: str) -> str | None:
    """Diskda tayyor nusxa bo'lsa yo'li (oxirgi foydalanish vaqti yangilanadi)."""
    path = _cache_file(file_id)
    try:
        os.utime(path)
        return path
    except FileNotFoundError:
        return None


def cleanup(need: int = 0, now: float | None = None) -> None:
    """Muddati o'tganlarni va chegaradan oshganini (eng eski ochilganidan boshlab) o'chiradi."""
    if not os.path.isdir(CACHE_DIR):
        return
    now = now or time.time()
    active = {_cache_file(f) + ".part" for f in _fills}
    keep, total = [], 0
    for e in os.scandir(CACHE_DIR):
        st = e.stat()
        if e.path in active:
            total += st.st_size
        elif e.name.endswith(".part") or now - st.st_mtime > CACHE_TTL:
            os.remove(e.path)  # to'xtab qolgan yuklash yoki muddati o'tgan
        else:
            keep.append((st.st_mtime, st.st_size, e.path))
            total += st.st_size
    for _, size, path in sorted(keep):
        if total + need <= CACHE_MAX_BYTES:
            break
        os.remove(path)
        total -= size


async def _cleaner_loop() -> None:
    while True:
        await asyncio.sleep(600)
        try:
            cleanup()
        except Exception as e:
            print(f"[stream_cache] tozalash xatosi: {e}")


async def _fill(file_id: str, size: int) -> None:
    path = _cache_file(file_id)
    part = path + ".part"
    try:
        async with _fill_sem:
            os.makedirs(CACHE_DIR, exist_ok=True)
            cleanup(need=size)
            with open(part, "wb") as f:
                async for chunk in iter_range(file_id, 0, size - 1):
                    f.write(chunk)
            if os.path.getsize(part) == size:
                os.replace(part, path)
    except Exception as e:
        print(f"[stream_cache] keshga yozilmadi: {e}")
    finally:
        _fills.pop(file_id, None)
        if os.path.exists(part):
            os.remove(part)


def start_fill(file_id: str, size: int) -> None:
    """Fon vazifasi: faylni to'liq keshga yuklaydi (har fayl uchun bitta)."""
    global _cleaner
    if _cleaner is None:
        _cleaner = asyncio.create_task(_cleaner_loop())
    if file_id not in _fills and size <= CACHE_MAX_BYTES:
        _fills[file_id] = asyncio.create_task(_fill(file_id, size))


async def iter_range(file_id: str, start: int, end: int):
    """[start, end] baytlarini ketma-ket qaytaradi."""
    fid = FileId.decode(file_id)
    for index in range(start // CHUNK, end // CHUNK + 1):
        part = await _read(fid, index)
        if not part:
            break
        pos = index * CHUNK
        lo, hi = max(start - pos, 0), min(end + 1 - pos, len(part))
        if lo < hi:
            yield part[lo:hi]
