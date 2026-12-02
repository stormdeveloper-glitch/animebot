"""Telegramdan videoni MTProto orqali bo'laklab o'qish (Bot API 20 MB cheklovisiz).

Bot tokeni faqat serverda: ilova videoni /api/app/stream/{data_id} orqali oladi.
"""
import asyncio

from pyrogram import Client
from pyrogram.file_id import FileId

from config import BOT_TOKEN, DATA_DIR, TG_API_HASH, TG_API_ID

CHUNK = 1024 * 1024  # Telegram upload.getFile 1 MB bo'laklari
MAX_CHUNKS = 4096    # 4 GB (premium fayl chegarasi)

_client: Client | None = None
_lock = asyncio.Lock()
# shortcut: hajm faqat xotirada keshlanadi, server qayta ishga tushsa qayta o'lchanadi;
# ko'p qism bo'lsa anime_datas ga file_size ustuni qo'shib, yuklashda saqlash kerak
_sizes: dict[str, int] = {}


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


async def _chunk(fid: FileId, index: int) -> bytes:
    try:
        async for part in (await client()).get_file(fid, limit=1, offset=index):
            return part
    except Exception:
        pass  # fayl chegarasidan tashqari (OFFSET_INVALID va h.k.)
    return b""


async def file_size(file_id: str) -> int:
    """Bot file_id'da hajm yo'q, shuning uchun oxirgi bo'lakni ikkilik qidiruv bilan topamiz (~12 so'rov)."""
    if file_id in _sizes:
        return _sizes[file_id]
    fid = FileId.decode(file_id)
    if not await _chunk(fid, 0):
        raise FileNotFoundError(file_id)
    lo, hi = 0, MAX_CHUNKS  # lo — mavjud bo'lak, hi — mavjud bo'lmagan
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if await _chunk(fid, mid):
            lo = mid
        else:
            hi = mid
    size = lo * CHUNK + len(await _chunk(fid, lo))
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


async def iter_range(file_id: str, start: int, end: int):
    """[start, end] baytlarini ketma-ket qaytaradi."""
    fid = FileId.decode(file_id)
    first = start // CHUNK
    count = end // CHUNK - first + 1
    pos = first * CHUNK
    async for part in (await client()).get_file(fid, limit=count, offset=first):
        lo, hi = max(start - pos, 0), min(end + 1 - pos, len(part))
        if lo < hi:
            yield part[lo:hi]
        pos += len(part)
        if pos > end:
            break
