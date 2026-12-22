"""Gemini zaxirasi: faqat bepul modellar javob bermaganda, oxirgi navbatda va kunlik chegara ichida ishlaydi."""
import asyncio
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.stdout.reconfigure(encoding="utf-8")
import utils.ai_provider as p


async def main():
    yol, ishlaydi = [], {"or": True, "ge": True}

    async def openrouter(model, *a):
        yol.append(model)
        return (True, "bepul", None) if ishlaydi["or"] else (False, None, None)

    async def gemini(*a):
        p._gemini_kun["soni"] += 1
        yol.append("gemini")
        return (True, "zaxira", None) if ishlaydi["ge"] else (False, None, None)

    async def modellar(force=False):
        return ["m1", "m2", "m3", "m4", "m5"]

    p._call_openrouter, p._call_gemini, p.get_free_models = openrouter, gemini, modellar
    p.OPENROUTER_API_KEY, p.GEMINI_API_KEY, p.GROQ_API_KEY, p.GEMINI_CHAT_DAILY = "x", "x", "", 2

    async def sora(**k):
        yol.clear()
        p._cooldowns.clear()
        return await p.chat_completion([], max_attempts=3, **k), list(yol)

    assert await sora() == ("bepul", ["m1"]), "bepul model ishlasa Gemini chaqirilmaydi"
    ishlaydi["or"] = False
    assert await sora() == ("zaxira", ["m1", "m2", "m3", "gemini"])
    assert await sora(deadline=time.monotonic() + 12) == ("zaxira", ["gemini"]), "vaqt oz qolsa zaxiraga o'tadi"
    assert await sora() == (None, ["m1", "m2", "m3"]), "kunlik chegara"
    p._gemini_kun["kun"] = 0
    ishlaydi["ge"] = False
    assert (await sora())[1][-1] == "gemini"
    yol.clear()
    await p.chat_completion([], max_attempts=3)
    assert "gemini" not in yol, "xatodan keyin dam oladi"
    p.GEMINI_API_KEY = ""
    assert "gemini" not in (await sora())[1]


asyncio.run(main())
print("OK")
