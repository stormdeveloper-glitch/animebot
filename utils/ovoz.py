"""Yuminaning ovozi va qulog'i: Gemini matnni ovozga (Leda), ovozni matnga aylantiradi. Kalit faqat serverda qoladi."""
import asyncio
import base64
import re
import shutil
import time
from collections import OrderedDict

import aiohttp

from config import GEMINI_API_KEY, GEMINI_STT_MODEL, GEMINI_TTS_DAILY, GEMINI_TTS_MODEL, GEMINI_TTS_VOICE

_URL = "https://generativelanguage.googleapis.com/v1beta/interactions"
_USLUB = {
    "maktab": "soft, gentle and friendly, cheerful",
    "qish": "soft, gentle and warm, calm and unhurried",
    "texno": "soft and friendly, playful, slightly quicker",
}
MAX_BELGI = 420
_kesh: OrderedDict[tuple, tuple[bytes, str]] = OrderedDict()   # shortcut: xotirada 40 ta ovoz, server qayta yonsa tozalanadi; ko'p takrorlansa diskka o'tkazing
_kun = {"kun": 0, "ovoz": 0, "eshit": 0}
_dam = {"ovoz": 0.0, "eshit": 0.0}   # Gemini limiti tugasa (429), shu vaqtgacha so'rov yuborilmaydi


def ovoz_matni(matn: str) -> str:
    """Ovozda o'qiladigan toza matn: kod, havola, belgilar va teglar olinadi, uzun javob gap oxirida kesiladi."""
    t = re.sub(r"```.*?(```|$)", " ", str(matn or ""), flags=re.S)
    t = re.sub(r"\[(?:ANIME_CARD|ANILIST_CARD):[^\]]*\]", " ", t)
    t = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", t)
    t = re.sub(r"https?://\S+", " ", t)
    t = re.sub(r"<[^>]*>|[*_`#>|<]", " ", t)   # <...> Gemini uchun ovoz buyrug'i, shuning uchun matnda qolmaydi
    t = re.sub(r"[\U0001F000-\U0001FAFF\u2600-\u27BF\uFE0F\u200D]", "", t)
    t = " ".join(t.split())
    if len(t) > MAX_BELGI:
        qisqa = t[:MAX_BELGI]
        oxir = max(qisqa.rfind(b) for b in (". ", "! ", "? "))
        t = qisqa[:oxir + 1] if oxir > 80 else qisqa.rsplit(" ", 1)[0]
    return t if re.search(r"\w", t) else ""


async def _siq(wav: bytes) -> tuple[bytes, str]:
    """WAV telefon uchun og'ir (sekundiga 48 KB): ffmpeg bo'lsa MP3 qilinadi."""
    if not shutil.which("ffmpeg"):
        return wav, "audio/wav"
    try:
        p = await asyncio.create_subprocess_exec(
            "ffmpeg", "-loglevel", "error", "-i", "pipe:0", "-b:a", "64k", "-f", "mp3", "pipe:1",
            stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.DEVNULL)
        try:
            mp3, _ = await asyncio.wait_for(p.communicate(wav), 10)
        except asyncio.TimeoutError:
            p.kill()
            return wav, "audio/wav"
        return (mp3, "audio/mpeg") if p.returncode == 0 and mp3 else (wav, "audio/wav")
    except OSError:
        return wav, "audio/wav"


async def _gemini(tur: str, body: dict, kalit: str) -> str:
    """Gemini'ga bitta so'rov: javobdagi oxirgi `tur`li bo'lakning `kalit` maydoni. Xato yoki kunlik chegarada bo'sh satr."""
    nom = "ovoz" if tur == "audio" else "eshit"
    bugun = int(time.time() // 86400)
    if _kun["kun"] != bugun:
        _kun.update(kun=bugun, ovoz=0, eshit=0)
    if _kun[nom] >= GEMINI_TTS_DAILY:
        print(f"[{nom}] kunlik umumiy limit tugadi", flush=True)
        return ""
    if time.time() < _dam[nom]:
        return ""
    _kun[nom] += 1
    try:
        async with aiohttp.ClientSession(timeout=aiohttp.ClientTimeout(total=40)) as s:
            async with s.post(_URL, json=body, headers={"x-goog-api-key": GEMINI_API_KEY}) as r:
                if r.status == 429:
                    _dam[nom] = time.time() + 600
                if r.status != 200:
                    print(f"[{nom}] Gemini {r.status}: {(await r.text())[:200]}", flush=True)
                    return ""
                data = await r.json()
        topildi = [c[kalit] for q in data.get("steps", []) if q.get("type") == "model_output"
                   for c in q.get("content", []) if c.get("type") == tur and isinstance(c.get(kalit), str)]
        return topildi[-1] if topildi else ""
    except (aiohttp.ClientError, asyncio.TimeoutError, ValueError, TypeError, AttributeError) as e:
        print(f"[{nom}] xato: {type(e).__name__}", flush=True)
        return ""


async def ovozdan_matn(wav: bytes) -> str:
    """Odam gapini o'zbekcha matnga aylantiradi. Audio hech qayerda saqlanmaydi."""
    matn = await _gemini("text", {
        "model": GEMINI_STT_MODEL,
        "input": [{"type": "audio", "data": base64.b64encode(wav).decode(), "mime_type": "audio/wav"}],
        "generation_config": {"transcription_config": {
            "language_codes": ["uz-UZ"],
            "custom_vocabulary": ["Yumina", "AnimeUz", "anime", "manga", "dublyaj", "Naruto", "One Piece", "Jujutsu Kaisen"],
        }},
    }, "text")
    return " ".join(matn.split())[:800]


async def ovoz_yasa(matn: str, personaj: str) -> tuple[bytes, str] | None:
    """(audio, content-type) yoki ovoz olib bo'lmasa None."""
    if not GEMINI_API_KEY or not matn:
        return None
    kalit = (matn, personaj)
    if kalit in _kesh:
        _kesh.move_to_end(kalit)
        return _kesh[kalit]
    body = {
        "model": GEMINI_TTS_MODEL,
        "input": [{"type": "user_input", "content": [{
            "type": "text", "text": matn,
            "annotations": [{"type": "speech_metadata", "style": _USLUB.get(personaj, _USLUB["maktab"])}],
        }]}],
        "response_format": {"type": "audio"},
        "generation_config": {"speech_config": [{"voice": GEMINI_TTS_VOICE}]},
    }
    try:
        wav = base64.b64decode(await _gemini("audio", body, "data"))
    except ValueError:
        wav = b""
    if wav[:4] != b"RIFF":
        print("[ovoz] javobda WAV yo'q", flush=True)
        return None
    natija = await _siq(wav)
    _kesh[kalit] = natija
    while len(_kesh) > 40:
        _kesh.popitem(last=False)
    return natija
