"""nom_en bo'sh animelar uchun AniList'dan inglizcha nom taklifi (faqat qo'lda ishga tushiriladi).

Standart holat — faqat hisobot (bazaga yozmaydi):
    python scripts/backfill_nom_en.py
Ishonchli (ball >= 0.85) takliflarni yozish:
    python scripts/backfill_nom_en.py --apply
Qo'shimcha: --limit N (nechta anime), --ai (AniList topolmasa AI taklifi), --db PATH
"""
import argparse
import asyncio
import os
import sys

import aiosqlite

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from utils.anime_title import find_anilist_match  # noqa: E402

APPLY_MIN_SCORE = 0.85
ANILIST_PAUSE = 1.0  # AniList: daqiqasiga 90 so'rov


async def backfill(db_path, search, ai=None, apply=False, limit=0, pause=ANILIST_PAUSE, out=print):
    """Takliflar ro'yxati: (id, nom, taklif, ball, yozildimi)."""
    # SQLite yo'q faylni jim yaratib yuboradi: bo'sh/yo'q bazada aniq xabar beramiz
    if not os.path.isfile(db_path) or os.path.getsize(db_path) == 0:
        out(f"Baza topilmadi yoki bo'sh: {db_path}\n"
            "Haqiqiy baza serverda (Railway). Skriptni server konsolida yoki --db <baza nusxasi> bilan ishga tushiring.")
        return []
    async with aiosqlite.connect(db_path) as db:
        async with db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='animelar'") as c:
            if not await c.fetchone():
                out(f"Bazada 'animelar' jadvali yo'q: {db_path}")
                return []
    sql ="SELECT id, nom FROM animelar WHERE nom_en IS NULL OR TRIM(nom_en)='' ORDER BY id"
    if limit:
        sql += f" LIMIT {int(limit)}"
    async with aiosqlite.connect(db_path) as db:
        async with db.execute(sql) as c:
            rows = await c.fetchall()
    out(f"nom_en bo'sh: {len(rows)} ta anime ({'YOZISH' if apply else 'faqat hisobot'})")
    report = []
    for anime_id, nom in rows:
        item, score, source = await find_anilist_match(nom or "", "", search, ai)
        suggestion = (item or {}).get("english") or (item or {}).get("romaji") or (item or {}).get("title") or ""
        written = False
        if apply and suggestion and score >= APPLY_MIN_SCORE:
            async with aiosqlite.connect(db_path) as db:
                cur = await db.execute(
                    "UPDATE animelar SET nom_en=? WHERE id=? AND (nom_en IS NULL OR TRIM(nom_en)='')",
                    (suggestion, anime_id))
                await db.commit()
                written = cur.rowcount == 1
        mark = "\tYOZILDI" if written else ""
        out(f"{anime_id}\t{nom}\t{suggestion or '-'}\t{score:.2f}\t{source}{mark}")
        report.append((anime_id, nom, suggestion, score, written))
        if pause:
            await asyncio.sleep(pause)
    return report


async def _main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--apply", action="store_true", help=f"ball >= {APPLY_MIN_SCORE} takliflarni bazaga yozish")
    p.add_argument("--limit", type=int, default=0)
    p.add_argument("--ai", action="store_true", help="AniList topolmasa AI taklifi (AniList'da tekshiriladi)")
    p.add_argument("--db", default=None)
    args = p.parse_args()

    import web_server  # og'ir import: faqat skript ishga tushganda
    from utils.ai_assistant import chat_with_ai
    from config import DB_PATH
    await backfill(args.db or DB_PATH, web_server._search_anilist_posters,
                   chat_with_ai if args.ai else None, apply=args.apply, limit=args.limit)


if __name__ == "__main__":
    asyncio.run(_main())
