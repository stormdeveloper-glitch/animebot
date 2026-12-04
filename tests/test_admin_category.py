"""PATCH /api/admin/animes/{id}/category: faqat aniType/janri/yosh_toifa o'zgaradi, qolgan maydonlar tegilmaydi.

Ishga tushirish: python tests/test_admin_category.py
"""
import asyncio
import json
import os
import sqlite3
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import web_server  # noqa: E402

db_path = os.path.join(tempfile.mkdtemp(), "t.db")
con = sqlite3.connect(db_path)
con.execute("CREATE TABLE animelar (id INTEGER PRIMARY KEY, nom TEXT, nom_en TEXT, aniType TEXT, janri TEXT, yosh_toifa TEXT, tavsif TEXT)")
con.execute("INSERT INTO animelar VALUES (1, 'Naruto', 'Naruto', 'OnGoing', 'Jangari', '13+', 'Tavsif')")
con.commit()
con.close()
web_server.DB_PATH = db_path


class FakeRequest:
    def __init__(self, anime_id, body):
        self.match_info = {"anime_id": str(anime_id)}
        self._body = body

    async def json(self):
        return self._body


def call(anime_id, body, authorized=True):
    web_server._admin_authorized = lambda req: authorized
    resp = asyncio.run(web_server.api_admin_update_anime_category(FakeRequest(anime_id, body)))
    return resp.status, json.loads(resp.text)


def row():
    c = sqlite3.connect(db_path)
    try:
        return c.execute("SELECT nom, nom_en, aniType, janri, yosh_toifa, tavsif FROM animelar WHERE id=1").fetchone()
    finally:
        c.close()


status, d = call(1, {"aniType": "Tugagan", "janri": "Drama, Fantastika", "yosh_toifa": "16+"})
assert status == 200 and d["ok"], d
assert row() == ("Naruto", "Naruto", "Tugagan", "Drama, Fantastika", "16+", "Tavsif"), row()

# Faqat bitta maydon yuborilsa, qolganlari o'zgarmaydi
status, d = call(1, {"aniType": "OnGoing"})
assert status == 200 and row()[2:5] == ("OnGoing", "Drama, Fantastika", "16+")

# Ruxsatsiz -> rad etiladi, baza o'zgarmaydi
status, _ = call(1, {"aniType": "Tugagan"}, authorized=False)
assert status in (401, 403) and row()[2] == "OnGoing"

# Validatsiya
assert call(1, {})[0] == 400
assert call(1, {"aniType": ""})[0] == 400
assert call(1, {"yosh_toifa": "x" * 50})[0] == 400
assert call(1, {"nom": "Buzuq"})[0] == 400 and row()[0] == "Naruto", "boshqa maydonlar qabul qilinmaydi"
assert call(999, {"aniType": "OnGoing"})[0] == 404

print("test_admin_category: hammasi o'tdi")
