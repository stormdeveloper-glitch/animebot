"""utils.anime_title: nomni tozalash, AniList mosligi va AI zaxirasi.

Ishga tushirish: python tests/test_anime_title.py
"""
import asyncio
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from utils.anime_title import (  # noqa: E402
    AI_CONFIRM_PROMPT, best_anilist_match, clean_title, find_anilist_match, parse_ai_title, search_queries,
)

# --- clean_title: real ko'rinishdagi nomlar
cases = {
    "Naruto 2-fasl": "Naruto",
    "Jujutsu Kaisen [18+]": "Jujutsu Kaisen",
    "Iblislar qotili (o'zbek tilida)": "Iblislar qotili",
    "One Piece barcha qismlari": "One Piece",
    "Solo Leveling Season 2 (2025)": "Solo Leveling",
    "Titanlar hujumi 4 fasl": "Titanlar hujumi",
    "Bleach: Ming yillik qon urushi anime": "Bleach: Ming yillik qon urushi",
    "Chainsaw Man 12 qism HD": "Chainsaw Man",
    "Oʻlim daftari": "O'lim daftari",
    "Frieren 16+": "Frieren",
}
for raw, want in cases.items():
    got = clean_title(raw)
    assert got == want, f"{raw!r}: {got!r} != {want!r}"

assert search_queries("Naruto 2-fasl", "Naruto Shippuden") == ["Naruto Shippuden", "Naruto"]
assert search_queries("Naruto", "naruto") == ["naruto"]
assert search_queries("", "") == []

# --- best_anilist_match
RESULTS = [
    {"id": 1, "english": "Naruto Shippuden", "romaji": "Naruto: Shippuuden", "native": "", "poster_url": "u1"},
    {"id": 2, "english": "Naruto", "romaji": "NARUTO", "native": "ナルト", "poster_url": "u2"},
]
item, score = best_anilist_match(["Naruto"], RESULTS)
assert item["id"] == 2 and score == 1.0
item, score = best_anilist_match(["Boruto"], RESULTS)
assert item is None and score < 0.75
item, _ = best_anilist_match(["Kimetsu no Yaiba"], [
    {"id": 3, "english": "Demon Slayer", "romaji": "", "synonyms": ["Kimetsu no Yaiba"], "poster_url": "u3"}])
assert item["id"] == 3, "synonyms bo'yicha topilishi kerak"

# --- parse_ai_title
assert parse_ai_title('English title: "Attack on Titan"\nIzoh...') == "Attack on Titan"
assert parse_ai_title("Death Note.") == "Death Note"
assert parse_ai_title("unknown") == ""
assert parse_ai_title("") == ""
assert parse_ai_title("x" * 200) == ""

# --- find_anilist_match: AniList topsa AI chaqirilmaydi; topolmasa AI taklifi AniList'da tekshiriladi
DB = {
    "attack on titan": [{"id": 10, "english": "Attack on Titan", "romaji": "Shingeki no Kyojin", "poster_url": "aot"}],
    "naruto": RESULTS,
}
searches, ai_calls = [], []


async def search(q):
    searches.append(q)
    return DB.get(q.lower(), [])


def make_ai(answer, confirm="yes"):
    async def ai(system, user):
        if system == AI_CONFIRM_PROMPT:
            return confirm
        ai_calls.append(user)
        return answer
    return ai


item, score, src = asyncio.run(find_anilist_match("Naruto 2-fasl", "", search, make_ai("x")))
assert item["id"] == 2 and src == "anilist" and not ai_calls

item, score, src = asyncio.run(find_anilist_match("Titanlar hujumi 4 fasl", "", search, make_ai("Attack on Titan")))
assert item["id"] == 10 and src == "ai" and ai_calls == ["Titanlar hujumi"], (item, ai_calls)

# AI noto'g'ri/yo'q nom bersa — natija yo'q (ko'r-ko'rona ishonilmaydi)
item, score, src = asyncio.run(find_anilist_match("Titanlar hujumi", "", search, make_ai("Some Fake Anime")))
assert item is None
item, score, src = asyncio.run(find_anilist_match("Titanlar hujumi", "", search, None))
assert item is None
# AI nomi AniList'da bor, lekin AI qayta tekshiruvda tasdiqlamasa — yozilmaydi
item, score, src = asyncio.run(find_anilist_match("Titanlar hujumi", "", search, make_ai("Attack on Titan", "no")))
assert item is None and src == "ai"


async def broken_ai(system, user):
    raise RuntimeError("AI ishlamadi")

item, score, src = asyncio.run(find_anilist_match("Titanlar hujumi", "", search, broken_ai))
assert item is None

# Inglizcha nomdagi fasl saqlanadi: 2-fasl qidiruvida 1-fasl tanlanmasin
BAKI = [{"id": 1, "english": "Baki Hanma", "poster_url": "s1"}, {"id": 2, "english": "Baki Hanma Season 2", "poster_url": "s2"}]
assert search_queries("Baki 2-fasl", "Baki Hanma Season 2")[0] == "Baki Hanma Season 2"


async def baki_search(q):
    return BAKI

item, score, src = asyncio.run(find_anilist_match("Baki 2-fasl", "Baki Hanma Season 2", baki_search))
assert item["id"] == 2, item

print("test_anime_title: hammasi o'tdi")
