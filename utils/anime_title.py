"""Anime nomidan AniList mosligini topish: nomni tozalash, o'xshashlik bali, AI zaxirasi.

Tarmoqqa o'zi chiqmaydi: qidiruv va AI funksiyalari tashqaridan beriladi (test qilish oson).
"""
import difflib
import re
from typing import Awaitable, Callable, Optional

MIN_SCORE = 0.75

_APOSTROPHES = str.maketrans({"ʻ": "'", "ʼ": "'", "’": "'", "‘": "'", "`": "'"})
_NOISE = [
    r"\[[^\]]*\]",                                                      # [18+], [HD], [Ongoing]
    r"\((?:[^)]*(?:\d{4}|\+|tilida|tarjima|uz)[^)]*)\)",               # (2023), (18+), (o'zbek tilida)
    r"\b\d+\s*-?\s*(?:fasl|sezon|season|mavsum|qism(?:lar)?|seriya)\b",  # 2-fasl, 12 qism
    r"\b(?:fasl|sezon|season|mavsum)\s*\d+\b",                          # season 2
    r"\b(?:19|20)\d{2}\b",                                              # yil
    r"\b(?:o'?zbek|uzbek)\s+tilida\b",
    r"\b(?:barcha|hamma)\s+qismlar(?:i)?\b",
    r"\b(?:anime|anima|tarjima|tarjimasi|hd|full|ongoing|tugallangan)\b",
    r"\d+\s*\+",                                                        # 18+
]


def clean_title(title: str) -> str:
    """Fasl/qism/yil/yosh toifasi kabi qo'shimchalarsiz nom (asl harf registri saqlanadi)."""
    s = (title or "").translate(_APOSTROPHES)
    for pattern in _NOISE:
        s = re.sub(pattern, " ", s, flags=re.IGNORECASE)
    s = re.sub(r"\s{2,}", " ", s)
    return s.strip(" -–—:|,.;/")


def _norm(title: str) -> str:
    s = (title or "").translate(_APOSTROPHES).lower()
    s = re.sub(r"[^\w\s]", " ", s)
    return re.sub(r"\s+", " ", s).strip()


def similarity(a: str, b: str) -> float:
    a, b = _norm(a), _norm(b)
    if not a or not b:
        return 0.0
    if a == b:
        return 1.0
    return difflib.SequenceMatcher(None, a, b).ratio()


def search_queries(nom: str, nom_en: str = "") -> list[str]:
    """AniList'da qidiriladigan nomlar: avval inglizchasi (rasmiy nomda "Season 2" bo'ladi — o'zi ham, tozalangani ham),
    keyin tozalangan o'zbekchasi."""
    out = []
    for q in ((nom_en or "").strip(), clean_title(nom_en), clean_title(nom)):
        if q and q.lower() not in (x.lower() for x in out):
            out.append(q)
    return out


def best_anilist_match(queries: list[str], results: list[dict]) -> tuple[Optional[dict], float]:
    """`_search_anilist_posters` natijalaridan eng o'xshashi va bali; bal < MIN_SCORE bo'lsa (None, bal)."""
    best, best_score = None, 0.0
    for item in results or []:
        titles = [item.get("english"), item.get("romaji"), item.get("native"), item.get("title"),
                  *(item.get("synonyms") or [])]
        score = max((similarity(q, t) for q in queries for t in titles if t), default=0.0)
        if score > best_score:
            best, best_score = item, score
    return (best, best_score) if best_score >= MIN_SCORE else (None, best_score)


def parse_ai_title(text: str) -> str:
    """AI javobidan faqat nomni oladi: birinchi qator, tirnoq va "English title:" kabi prefikslarsiz."""
    line = (text or "").strip().splitlines()[0] if (text or "").strip() else ""
    line = re.sub(r"^(?:english|romaji|title|nomi?)\s*(?:title)?\s*[:\-]\s*", "", line, flags=re.IGNORECASE)
    line = line.strip(" \"'«»*`.")
    return "" if len(line) > 120 or line.lower() in {"unknown", "noma'lum", "none", "-"} else line


AI_SYSTEM_PROMPT = (
    "You map anime titles written in Uzbek (often a literal translation) to the official English or romaji "
    "title used on AniList. Answer with the exact official title only, one line, no explanation. "
    "Never invent or translate a title yourself. If you are not certain, answer: unknown"
)
AI_CONFIRM_PROMPT = (
    "You verify anime title matches. Given an Uzbek title and a candidate anime from AniList, answer 'yes' "
    "only if you are certain they are the same anime (same series and season). Otherwise answer 'no'. "
    "Answer with one word: yes or no."
)
# AI taklifi AniList'dagi rasmiy nomga deyarli aynan mos bo'lishi kerak (taxminiy o'xshashlik yetmaydi)
AI_MIN_SCORE = 0.9


async def _ai_confirms(ai, nom: str, item: dict) -> bool:
    """Ikkinchi tekshiruv: AI nomzodni aynan shu anime deb tasdiqlasagina True."""
    names = " / ".join(dict.fromkeys(t for t in (item.get("english"), item.get("romaji"), item.get("native")) if t))
    year = f" ({item['year']})" if item.get("year") else ""
    try:
        answer = await ai(AI_CONFIRM_PROMPT, f"Uzbek title: {nom}\nCandidate: {names}{year}")
    except Exception:
        return False
    return (answer or "").strip().lower().strip(" .!\"'*").startswith("yes")


async def find_anilist_match(
    nom: str,
    nom_en: str,
    search: Callable[[str], Awaitable[list[dict]]],
    ai: Optional[Callable[[str, str], Awaitable[Optional[str]]]] = None,
) -> tuple[Optional[dict], float, str]:
    """(natija, bal, manba). Manba: "anilist" yoki "ai". AI taklifi AniList'da aynan topilishi va AI tomonidan
    qayta tasdiqlanishi shart — aks holda natija yo'q (adashib boshqa animening nomi yozilmasin)."""
    queries = search_queries(nom, nom_en)
    best_score = 0.0
    for q in queries:
        # Faqat shu so'rov bilan baholanadi: "X Season 2" qidiruvida 1-fasl "X" ham to'liq mos bo'lib qolmasin
        item, score = best_anilist_match([q], await search(q))
        if item:
            return item, score, "anilist"
        best_score = max(best_score, score)
    if ai is None or not queries:
        return None, best_score, "anilist"
    try:
        guess = parse_ai_title(await ai(AI_SYSTEM_PROMPT, clean_title(nom) or nom) or "")
    except Exception:
        guess = ""
    if not guess:
        return None, best_score, "anilist"
    item, score = best_anilist_match([guess], await search(guess))
    if not item or score < AI_MIN_SCORE or not await _ai_confirms(ai, clean_title(nom) or nom, item):
        return None, max(best_score, score), "ai"
    return item, score, "ai"
