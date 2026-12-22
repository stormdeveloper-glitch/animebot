"""Yuminaning ovozi: matn tozalanadi, Gemini'ga Leda ovozi bilan to'g'ri so'rov ketadi, kalit brauzerga chiqmaydi, chegaralar ishlaydi."""
import asyncio
import base64
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from aiohttp import web
from aiohttp.test_utils import TestClient, TestServer

import utils.ovoz as ov
import web_server as ws

WAV = b"RIFF" + b"\0" * 60


async def main():
    assert ov.ovoz_matni("**Salom!** `x` <laugh> [saytga](https://a.b/c) https://a.b 😀 [ANIME_CARD:1|a|b]") == "Salom! x saytga"
    assert ov.ovoz_matni("```py\nprint(1)\n```") == "" and ov.ovoz_matni(None) == ""
    uzun = ov.ovoz_matni("Bu bir gap, u yetarlicha uzun. " * 40)
    assert len(uzun) <= ov.MAX_BELGI and uzun.endswith("uzun.")

    kelgan, holat = [], {"status": 200, "data": base64.b64encode(WAV).decode()}

    async def gemini(r):
        kelgan.append((r.headers.get("x-goog-api-key"), await r.json()))
        return web.json_response({"steps": [{"type": "model_output", "content": [{"type": holat.get("tur", "audio"), "data": holat["data"], "text": holat["data"]}]}]}, status=holat["status"])

    g = web.Application()
    g.router.add_post("/v", gemini)
    a = web.Application(client_max_size=2 * 1024 * 1024)
    a.router.add_post("/api/ai/ovoz", ws.api_ai_ovoz)
    a.router.add_post("/api/ai/eshit", ws.api_ai_eshit)
    async with TestServer(g) as gs, TestClient(TestServer(a)) as c:
        ov._URL = str(gs.make_url("/v"))

        async def zip_yoq(wav):
            return wav, "audio/wav"

        ov._siq = zip_yoq

        async def so(matn, personaj="qish"):
            r = await c.post("/api/ai/ovoz", json={"matn": matn, "personaj": personaj})
            return r.status, await r.read()

        ws.GEMINI_API_KEY = ov.GEMINI_API_KEY = ""
        assert (await so("salom"))[0] == 501
        ws.GEMINI_API_KEY = ov.GEMINI_API_KEY = "sirli"
        assert await so("salom") == (200, WAV)
        assert await so("salom") == (200, WAV) and len(kelgan) == 1, "ikkinchisi keshdan"
        kalit, b = kelgan[0]
        assert kalit == "sirli" and b["generation_config"]["speech_config"] == [{"voice": "Leda"}] and b["input"][0]["content"][0]["text"] == "salom"
        for yomon in (("", "qish"), ("salom", "yoq"), ("salom", ["qish"]), ("😀", "qish")):
            assert (await so(*yomon))[0] == 400
        assert (await c.post("/api/ai/ovoz", data="buzuq")).status == 400
        holat["status"] = 500
        s, t = await so("xato bo'ladi")
        assert s == 503 and b"sirli" not in t
        holat.update(status=200, data="@@@")
        assert (await so("buzuq audio"))[0] == 503
        holat["data"] = base64.b64encode(WAV).decode()
        ov.GEMINI_TTS_DAILY = ov._kun["ovoz"]
        assert (await so("limitdan keyin"))[0] == 503 and len(kelgan) == 3
        assert [(await so("salom"))[0] for _ in range(6)][-1] == 429

        # eshitish: WAV o'zbekcha matnga aylanadi
        async def esh(b):
            r = await c.post("/api/ai/eshit", data=b, headers={"Content-Type": "audio/wav"})
            return r.status, await r.json()

        ov.GEMINI_TTS_DAILY = 300
        gap = b"RIFF\0\0\0\0WAVE" + b"\0" * 60
        holat.update(tur="text", data="  Salom,\n Yumina ")
        assert await esh(gap) == (200, {"ok": True, "matn": "Salom, Yumina"})
        b = kelgan[-1][1]
        assert b["generation_config"]["transcription_config"]["language_codes"] == ["uz-UZ"] and base64.b64decode(b["input"][0]["data"]) == gap
        n = len(kelgan)
        assert (await esh(b"ID3" + gap))[0] == 400 and (await esh(b""))[0] == 400 and (await esh(gap + b"\0" * 1024 * 1024))[0] == 413 and len(kelgan) == n
        holat["data"] = ""
        assert (await esh(gap))[0] == 503
        assert [(await esh(gap))[0] for _ in range(12)][-1] == 429
        holat["status"], n = 429, len(kelgan)
        assert await ov.ovozdan_matn(gap) == "" and await ov.ovozdan_matn(gap) == "" and len(kelgan) == n + 1, "429 dan keyin dam oladi"
        ws.GEMINI_API_KEY = ""
        assert (await esh(gap))[0] == 501


asyncio.run(main())
print("OK")
