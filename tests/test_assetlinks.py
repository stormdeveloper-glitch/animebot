"""GET /.well-known/assetlinks.json: Android App Links fayli JSON sifatida, middleware'lardan o'tib qaytadi.

Ishga tushirish: python tests/test_assetlinks.py
"""
import asyncio
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from aiohttp.test_utils import TestClient, TestServer  # noqa: E402

import web_server  # noqa: E402


async def main():
    async with TestClient(TestServer(web_server.create_app())) as client:
        r = await client.get("/.well-known/assetlinks.json")
        assert r.status == 200, r.status
        assert r.headers["Content-Type"].startswith("application/json"), r.headers["Content-Type"]
        data = await r.json()
        target = data[0]["target"]
        assert target["package_name"] == "uz.animeofficial.app"
        assert len(target["sha256_cert_fingerprints"]) == 3
    print("OK")


asyncio.run(main())
