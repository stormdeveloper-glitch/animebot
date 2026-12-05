"""/api/app-links: Play/Store "Tez kunda" holati; faqat admin o'zgartiradi, bool bo'lmagan qiymat e'tiborsiz.

Ishga tushirish: python tests/test_app_links.py
"""
import asyncio
import json
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import web_server  # noqa: E402

web_server.DB_PATH = os.path.join(tempfile.mkdtemp(), "t.db")


class FakeRequest:
    def __init__(self, body=None):
        self._body = body or {}

    async def json(self):
        return self._body


def get():
    return json.loads(asyncio.run(web_server.api_app_links(FakeRequest())).text)


def post(body, authorized=True):
    web_server._admin_authorized = lambda req: authorized
    resp = asyncio.run(web_server.api_admin_app_links(FakeRequest(body)))
    return resp.status, json.loads(resp.text)


d = get()
assert (d["play"], d["msstore"]) == (False, False), d  # yangi baza: ikkalasi ham "Tez kunda"

assert post({"play": True}, authorized=False)[0] >= 400
assert get()["play"] is False

status, d = post({"play": True})
assert status == 200 and d["play"] is True and d["msstore"] is False, d
assert get()["play"] is True

post({"msstore": "yes", "play": False})  # satr qiymat e'tiborsiz, play o'chadi
d = get()
assert (d["play"], d["msstore"]) == (False, False), d
print("OK")
