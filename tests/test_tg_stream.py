"""tg_stream: Range parse, hajm o'lchash va bo'laklarni kesish (soxta Telegram client bilan).

Ishga tushirish: python tests/test_tg_stream.py
"""
import asyncio
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from utils import tg_stream  # noqa: E402

DATA = bytes(i % 251 for i in range(3 * tg_stream.CHUNK + 12345))


class FakeClient:
    async def get_file(self, fid, limit=0, offset=0):
        for i in range(offset, offset + limit):
            part = DATA[i * tg_stream.CHUNK:(i + 1) * tg_stream.CHUNK]
            if not part:
                return
            yield part


async def fake_client():
    return FakeClient()


async def main():
    tg_stream.client = fake_client
    tg_stream.FileId.decode = staticmethod(lambda s: s)

    size = len(DATA)
    assert tg_stream.parse_range("bytes=0-", size) == (0, size - 1)
    assert tg_stream.parse_range("bytes=10-20", size) == (10, 20)
    assert tg_stream.parse_range("bytes=-100", size) == (size - 100, size - 1)
    assert tg_stream.parse_range("bytes=5-999999999", size) == (5, size - 1)
    assert tg_stream.parse_range(f"bytes={size}-", size) is None
    assert tg_stream.parse_range("bytes=abc", size) is None

    assert await tg_stream.file_size("f") == size

    for start, end in [(0, size - 1), (100, 200), (tg_stream.CHUNK - 5, tg_stream.CHUNK + 5),
                       (2 * tg_stream.CHUNK, size - 1), (size - 1, size - 1)]:
        got = b"".join([p async for p in tg_stream.iter_range("f", start, end)])
        assert got == DATA[start:end + 1], (start, end)
    print("ok")


asyncio.run(main())
