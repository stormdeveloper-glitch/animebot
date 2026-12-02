"""tg_stream: Range parse, hajm o'lchash/bazaga saqlash, bo'laklarni kesish va sessiyani qayta ishlatish.

Ishga tushirish: python tests/test_tg_stream.py
"""
import asyncio
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from pyrogram import raw  # noqa: E402
from pyrogram.errors import BadRequest  # noqa: E402

from utils import tg_stream  # noqa: E402

DATA = bytes(i % 251 for i in range(3 * tg_stream.CHUNK + 12345))
calls = {"sessions": 0, "invokes": 0, "fail_next": False}


class OffsetInvalid(BadRequest):
    ID = "OFFSET_INVALID"


class FakeSession:
    async def invoke(self, req, sleep_threshold=0):
        calls["invokes"] += 1
        if calls["fail_next"]:
            calls["fail_next"] = False
            raise ConnectionError("uzildi")
        part = DATA[req.offset:req.offset + req.limit]
        if req.offset > len(DATA):
            raise OffsetInvalid()
        return raw.types.upload.File(type=raw.types.storage.FileUnknown(), mtime=0, bytes=part)

    async def stop(self):
        pass


async def fake_session(dc_id):
    s = tg_stream._sessions.get(dc_id)
    if s is None:
        calls["sessions"] += 1
        s = tg_stream._sessions[dc_id] = FakeSession()
    return s


class Fid:
    dc_id = 2
    file_type = None
    media_id = access_hash = thumbnail_size = 0
    file_reference = b""


async def main():
    tg_stream._session = fake_session
    tg_stream._location = lambda fid: None
    tg_stream.FileId.decode = staticmethod(lambda s: Fid())
    tg_stream.DB_PATH = os.path.join(tempfile.mkdtemp(), "t.db")

    size = len(DATA)
    assert tg_stream.parse_range("bytes=0-", size) == (0, size - 1)
    assert tg_stream.parse_range("bytes=10-20", size) == (10, 20)
    assert tg_stream.parse_range("bytes=-100", size) == (size - 100, size - 1)
    assert tg_stream.parse_range("bytes=5-999999999", size) == (5, size - 1)
    assert tg_stream.parse_range(f"bytes={size}-", size) is None
    assert tg_stream.parse_range("bytes=abc", size) is None

    # hajm: o'lchanadi, bazaga yoziladi, keyin xotira tozalansa ham Telegram'ga so'rov ketmaydi
    assert await tg_stream.file_size("f") == size
    tg_stream._sizes.clear()
    before = calls["invokes"]
    assert await tg_stream.file_size("f") == size
    assert calls["invokes"] == before, "hajm bazadan olinishi kerak"

    for start, end in [(0, size - 1), (100, 200), (tg_stream.CHUNK - 5, tg_stream.CHUNK + 5),
                       (2 * tg_stream.CHUNK, size - 1), (size - 1, size - 1)]:
        got = b"".join([p async for p in tg_stream.iter_range("f", start, end)])
        assert got == DATA[start:end + 1], (start, end)

    # ko'p so'rov bitta sessiyadan o'tadi
    assert calls["sessions"] == 1, calls

    # uzilgan sessiya tashlanadi va bir marta qayta ulanadi
    calls["fail_next"] = True
    got = b"".join([p async for p in tg_stream.iter_range("f", 0, 99)])
    assert got == DATA[:100] and calls["sessions"] == 2, calls

    # server kesh: to'ldiriladi, keyin diskdan beriladi
    tg_stream.CACHE_DIR = tempfile.mkdtemp()
    assert tg_stream.cached_path("f") is None
    tg_stream.start_fill("f", size)
    tg_stream.start_fill("f", size)  # ikkinchi chaqiruv yangi vazifa ochmaydi
    assert len(tg_stream._fills) == 1
    await asyncio.gather(*tg_stream._fills.values())
    path = tg_stream.cached_path("f")
    assert path and open(path, "rb").read() == DATA
    assert not [n for n in os.listdir(tg_stream.CACHE_DIR) if n.endswith(".part")]
    tg_stream._cleaner.cancel()

    # muddati o'tgani o'chadi
    os.utime(path, (0, 0))
    tg_stream.cleanup()
    assert tg_stream.cached_path("f") is None

    # chegaradan oshsa eng eski ochilgani o'chadi
    def put(name, nbytes, mtime):
        p = os.path.join(tg_stream.CACHE_DIR, name)
        with open(p, "wb") as fh:
            fh.write(b"x" * nbytes)
        os.utime(p, (mtime, mtime))
        return p
    now = 10_000_000_000
    tg_stream.CACHE_TTL, tg_stream.CACHE_MAX_BYTES = 10 ** 9, 250
    old, new = put("old.mp4", 100, now - 20), put("new.mp4", 100, now - 10)
    stale = put("dead.mp4.part", 10, now)
    tg_stream.cleanup(need=100, now=now)
    assert not os.path.exists(old) and os.path.exists(new) and not os.path.exists(stale)
    print("ok")


asyncio.run(main())
