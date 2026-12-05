"""resolve_file_id: eskirgan Bot API havolasi qayta so'raladi, yangisi keshdan olinadi.

Ishga tushirish: python tests/test_media_cache.py
"""
import asyncio
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import web_server  # noqa: E402

calls = []


class _Resp:
    async def json(self):
        calls.append(1)
        return {"ok": True, "result": {"file_path": "videos/new.mp4"}}

    async def __aenter__(self):
        return self

    async def __aexit__(self, *a):
        pass


class _Session:
    def __init__(self, *a, **k):
        pass

    def get(self, url):
        return _Resp()

    async def __aenter__(self):
        return self

    async def __aexit__(self, *a):
        pass


async def main():
    web_server.aiohttp.ClientSession = _Session
    web_server._media_cache["fresh"] = {"url": "u1", "type": "video", "_ts": time.time()}
    web_server._media_cache["old"] = {"url": "u0", "type": "video", "_ts": time.time() - 4000}
    web_server._media_cache["mt"] = {"url": None, "type": "video", "mtproto": True}

    assert (await web_server.resolve_file_id("fresh"))["url"] == "u1"
    assert (await web_server.resolve_file_id("mt"))["mtproto"]
    assert not calls
    assert (await web_server.resolve_file_id("old"))["url"].endswith("videos/new.mp4")
    assert len(calls) == 1
    print("OK")


asyncio.run(main())
