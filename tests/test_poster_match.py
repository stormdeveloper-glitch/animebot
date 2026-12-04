"""web_server._match_anilist_for_anime: nom_en faqat bo'sh bo'lsa yoziladi, topilmaganlar eslab qolinadi.

Vaqtinchalik SQLite bazada, AniList va AI soxta funksiyalar bilan.
Ishga tushirish: python tests/test_poster_match.py
"""
import asyncio
import os
import sqlite3
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import web_server  # noqa: E402

tmp = tempfile.mkdtemp()
db_path = os.path.join(tmp, "test.db")
con = sqlite3.connect(db_path)
con.execute("CREATE TABLE animelar (id INTEGER PRIMARY KEY, nom TEXT, nom_en TEXT)")
con.executemany("INSERT INTO animelar VALUES (?,?,?)", [
    (1, "Naruto 2-fasl", ""),
    (2, "Naruto", "My Naruto"),
    (3, "Noma'lum anime", None),
])
con.commit()
con.close()

searches = []
ANILIST = {
    "naruto": [{"id": 20, "english": "Naruto", "romaji": "NARUTO", "poster_url": "https://x/naruto.jpg"}],
    "my naruto": [{"id": 20, "english": "Naruto", "romaji": "NARUTO", "poster_url": "https://x/naruto.jpg"}],
}


async def fake_search(q):
    searches.append(q)
    return ANILIST.get(q.lower(), [])


async def fake_ai(system, user):
    return "unknown"

web_server.DB_PATH = db_path
web_server._search_anilist_posters = fake_search
web_server.chat_with_ai = fake_ai
web_server._anilist_misses.clear()


def nom_en(anime_id):
    c = sqlite3.connect(db_path)
    try:
        return c.execute("SELECT nom_en FROM animelar WHERE id=?", (anime_id,)).fetchone()[0]
    finally:
        c.close()


# Bo'sh nom_en -> topilgan inglizcha nom yoziladi
item = asyncio.run(web_server._match_anilist_for_anime(1, "Naruto 2-fasl", ""))
assert item and item["id"] == 20
assert nom_en(1) == "Naruto", nom_en(1)

# Mavjud nom_en hech qachon ustidan yozilmaydi (moslik topilsa ham)
asyncio.run(web_server._match_anilist_for_anime(2, "Naruto", "My Naruto"))
assert nom_en(2) == "My Naruto"

# Topilmasa -> None, baza o'zgarmaydi, qayta so'rovda AniList'ga chiqilmaydi
assert asyncio.run(web_server._match_anilist_for_anime(3, "Noma'lum anime", "")) is None
assert nom_en(3) is None
before = len(searches)
assert asyncio.run(web_server._match_anilist_for_anime(3, "Noma'lum anime", "")) is None
assert len(searches) == before, "topilmagan anime eslab qolinishi kerak"

# _fallback_poster_for_anime yangi moslashtiruvchidan foydalanadi
web_server._anilist_misses.clear()
assert asyncio.run(web_server._fallback_poster_for_anime("1")) == "https://x/naruto.jpg"

print("test_poster_match: hammasi o'tdi")

# --- Sayt admin paneli: yangi anime qo'shishda nom_en aqlli topiladi


async def fake_photo_id(url, name=""):
    return ""


async def weak_fetch(title):
    return {"poster_url": "https://x/noto'g'ri.jpg", "matched_title": "Noto'g'ri Anime"}

web_server._telegram_photo_file_id = fake_photo_id
web_server._fetch_anilist_poster = weak_fetch

# Ishonchli moslik: nom_en va poster AniList'dan
values, meta = asyncio.run(web_server._prepare_admin_anime_payload({"nom": "Naruto 2-fasl", "tavsif": "t"}))
assert values["nom_en"] == "Naruto" and values["rams"] == "https://x/naruto.jpg", values

# Admin o'zi nom_en yozgan bo'lsa — tegilmaydi
values, _ = asyncio.run(web_server._prepare_admin_anime_payload({"nom": "Naruto", "nom_en": "My Naruto", "tavsif": "t"}))
assert values["nom_en"] == "My Naruto"

# Moslik yo'q: poster eng yaqin natijadan, lekin ishonchsiz nom nom_en ga yozilmaydi
values, _ = asyncio.run(web_server._prepare_admin_anime_payload({"nom": "Noma'lum anime", "tavsif": "t"}))
assert values["nom_en"] == "" and values["rams"] == "https://x/noto'g'ri.jpg", values

print("test_poster_match: sayt admin qo'shish oqimi ham o'tdi")

# --- Server ishga tushgandagi avtomatik to'ldirish: AI nomi AniList'da aynan topilib, AI tasdiqlasagina yoziladi
con = sqlite3.connect(db_path)
con.executemany("INSERT INTO animelar VALUES (?,?,?)", [
    (1001, "Titanlar hujumi", ""),      # AI to'g'ri nom beradi va tasdiqlaydi -> yoziladi
    (1002, "Yolg'on hikoya", ""),        # AI AniList'da yo'q nom to'qiydi -> yozilmaydi
    (1003, "Shubhali qahramon", ""),       # nom AniList'da bor, lekin AI tasdiqlamaydi -> yozilmaydi
])
con.commit()
con.close()
ANILIST["attack on titan"] = [{"id": 10, "english": "Attack on Titan", "romaji": "Shingeki no Kyojin", "poster_url": "p"}]
GUESS = {"Titanlar hujumi": "Attack on Titan", "Yolg'on hikoya": "Totally Made Up", "Shubhali qahramon": "Attack on Titan"}


async def checking_ai(system, user):
    if system == web_server_title.AI_CONFIRM_PROMPT:
        return "yes" if user.startswith("Uzbek title: Titanlar hujumi") else "no"
    return GUESS.get(user, "unknown")

import utils.anime_title as web_server_title  # noqa: E402
web_server.chat_with_ai = checking_ai
asyncio.run(web_server._auto_backfill_nom_en(delay=0))
assert nom_en(1001) == "Attack on Titan", nom_en(1001)
assert not nom_en(1002) and not nom_en(1003), (nom_en(1002), nom_en(1003))
assert nom_en(2) == "My Naruto"  # mavjud nom_en ga tegilmaydi
print("test_poster_match: avtomatik nom_en to'ldirish ham o'tdi")
