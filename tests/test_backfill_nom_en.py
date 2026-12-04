"""scripts/backfill_nom_en.py: dry-run bazaga yozmaydi, --apply faqat ishonchli va bo'sh nom_en'ga yozadi.

Ishga tushirish: python tests/test_backfill_nom_en.py
"""
import asyncio
import os
import sqlite3
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
sys.path.insert(0, os.path.join(ROOT, "scripts"))

from backfill_nom_en import backfill  # noqa: E402

db_path = os.path.join(tempfile.mkdtemp(), "t.db")
con = sqlite3.connect(db_path)
con.execute("CREATE TABLE animelar (id INTEGER PRIMARY KEY, nom TEXT, nom_en TEXT)")
con.executemany("INSERT INTO animelar VALUES (?,?,?)", [
    (1, "Naruto 2-fasl", ""),
    (2, "Narutoo", None),           # o'xshash, lekin ball < 0.85 bo'lishi mumkin
    (3, "Noma'lum", "  "),
    (4, "Bleach", "Bleach"),        # nom_en bor — tanlanmaydi
])
con.commit()
con.close()

DB = {
    "naruto": [{"id": 20, "english": "Naruto", "poster_url": "u"}],
    "narutoo": [{"id": 20, "english": "Naruto", "poster_url": "u"}],
}


async def search(q):
    return DB.get(q.lower(), [])


def nom_en():
    c = sqlite3.connect(db_path)
    try:
        return dict(c.execute("SELECT id, nom_en FROM animelar").fetchall())
    finally:
        c.close()

lines = []
before = nom_en()
report = asyncio.run(backfill(db_path, search, pause=0, out=lines.append))
assert nom_en() == before, "dry-run bazani o'zgartirmasligi kerak"
assert [r[0] for r in report] == [1, 2, 3], report
assert report[0][2] == "Naruto" and report[0][3] == 1.0 and not report[0][4]

report = asyncio.run(backfill(db_path, search, apply=True, pause=0, out=lines.append))
after = nom_en()
assert after[1] == "Naruto"
assert after[3].strip() == "", "topilmagan anime yozilmaydi"
assert after[4] == "Bleach"
score2 = report[1][3]
assert (after[2] == "Naruto") == (score2 >= 0.85), (after[2], score2)

report = asyncio.run(backfill(db_path, search, apply=True, limit=1, pause=0, out=lines.append))
assert len(report) == 1

print("test_backfill_nom_en: hammasi o'tdi")

# Yo'q / bo'sh baza -> tushunarli xabar, xato emas
msgs = []
empty = os.path.join(tempfile.mkdtemp(), "empty.db")
open(empty, "wb").close()
assert asyncio.run(backfill(empty, search, pause=0, out=msgs.append)) == []
assert asyncio.run(backfill(empty + ".yoq", search, pause=0, out=msgs.append)) == []
assert not os.path.exists(empty + ".yoq"), "yo'q baza fayli yaratilmasligi kerak"
assert all("topilmadi" in m for m in msgs), msgs
print("test_backfill_nom_en: bo'sh baza holati ham o'tdi")
