"""web_server._video_best_frame: qora/bo'sh kadrni o'tkazib, xarakterli kadrni tanlash.

ffmpeg o'rniga soxta jarayon ishlatiladi (lokalda ffmpeg shart emas).
Ishga tushirish: python tests/test_poster_frame.py
"""
import asyncio
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import web_server  # noqa: E402

BIG = b"\xff\xd8\xff" + b"x" * 9000 + b"\xff\xd9"


class FakeProc:
    def __init__(self, returncode=0):
        self.returncode = returncode

    async def communicate(self):
        return b"", b""


def fake_exec(outputs, calls):
    """outputs[i]: i-urinishda yoziladigan kadr (None = kadr chiqmadi)."""
    async def _exec(*cmd, **_):
        calls.append(cmd)
        out = outputs[len(calls) - 1]
        if out is not None:
            with open(cmd[-1], "wb") as f:
                f.write(out)
        return FakeProc()
    return _exec


def run(outputs):
    calls = []
    orig = asyncio.create_subprocess_exec
    asyncio.create_subprocess_exec = fake_exec(outputs, calls)
    try:
        return asyncio.run(web_server._video_best_frame(b"\x00\x00\x00\x18ftypmp42")), calls
    finally:
        asyncio.create_subprocess_exec = orig


# 1-urinish (-ss 1) kadrsiz, 2-si qora (kichik), 3-si yaxshi -> yaxshisi
frame, calls = run([None, b"dark", BIG])
assert frame == BIG, frame[:10]
assert len(calls) == 3
assert "-ss" in calls[0] and "thumbnail=60" in calls[0]

# Birinchi urinish yaxshi bo'lsa qolganlari chaqirilmaydi
frame, calls = run([BIG, None, None])
assert frame == BIG and len(calls) == 1

# Hammasi kichik -> eng kattasi (hech bo'lmasa nimadir)
frame, calls = run([b"aa", b"aaaa", b"a"])
assert frame == b"aaaa"

# Hech biri chiqmasa -> None
frame, calls = run([None, None, None])
assert frame is None

print("test_poster_frame: hammasi o'tdi")
