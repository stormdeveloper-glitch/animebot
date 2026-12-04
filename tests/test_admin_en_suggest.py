"""Bot admin oqimi: /skip qilinganda inglizcha nom taklifi va Ha/Yo'q tasdig'i.

Soxta Message/State/CallbackQuery bilan (Telegram'ga ulanmaydi).
Ishga tushirish: python tests/test_admin_en_suggest.py
"""
import asyncio
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from handlers import admin_handlers as ah  # noqa: E402


class FakeState:
    def __init__(self, data):
        self.data, self.state = dict(data), None

    async def get_data(self):
        return dict(self.data)

    async def update_data(self, **kw):
        self.data.update(kw)

    async def set_state(self, st):
        self.state = st


class FakeMessage:
    def __init__(self, text=""):
        self.text, self.sent = text, []

    async def answer(self, text, **kw):
        self.sent.append(("text", text, kw.get("reply_markup")))

    async def answer_photo(self, photo, caption="", **kw):
        self.sent.append(("photo", caption, kw.get("reply_markup")))

    async def edit_reply_markup(self, reply_markup=None):
        pass


class FakeCallback:
    def __init__(self, data, message):
        self.data, self.message, self.answers = data, message, []

    async def answer(self, text=""):
        self.answers.append(text)


async def fake_poster(q):
    return {"poster_url": "https://x/aot.jpg", "matched_title": "Attack on Titan"} if q == "Attack on Titan" else {}


async def fake_ai(system, user):
    from utils.anime_title import AI_CONFIRM_PROMPT
    return "yes" if system == AI_CONFIRM_PROMPT else "Attack on Titan"

ah.fetch_anilist_poster = fake_poster
ah.chat_with_ai = fake_ai

# /skip -> taklif ko'rsatiladi, keyingi qadamga o'tilmaydi
state = FakeState({"nom": "Titanlar hujumi 4-fasl"})
msg = FakeMessage("/skip")
asyncio.run(ah.process_anime_english_name(msg, state))
assert msg.sent and msg.sent[0][0] == "photo" and "Attack on Titan" in msg.sent[0][1], msg.sent
assert state.state is None, "tasdiqlanmaguncha qism so'ralmasligi kerak"
assert "nom_en" not in state.data

# "Ha" -> nom_en va poster saqlanadi, qism soni so'raladi
cb = FakeCallback("anien:yes", msg)
asyncio.run(ah.confirm_suggested_english_name(cb, state))
assert state.data["nom_en"] == "Attack on Titan"
assert state.data["anilist_poster_url"] == "https://x/aot.jpg"
assert state.state == ah.AdminStates.add_anime_episodes

# "Yo'q" -> hech narsa saqlanmaydi
state = FakeState({"nom": "Titanlar hujumi"})
msg = FakeMessage("/skip")
asyncio.run(ah.process_anime_english_name(msg, state))
asyncio.run(ah.confirm_suggested_english_name(FakeCallback("anien:no", msg), state))
assert "nom_en" not in state.data and state.state == ah.AdminStates.add_anime_episodes

# Topilmasa -> to'g'ridan-to'g'ri qism soni so'raladi


async def no_ai(system, user):
    return "unknown"

ah.chat_with_ai = no_ai
state = FakeState({"nom": "Butunlay noma'lum"})
msg = FakeMessage("/skip")
asyncio.run(ah.process_anime_english_name(msg, state))
assert state.state == ah.AdminStates.add_anime_episodes and msg.sent[0][0] == "text"

print("test_admin_en_suggest: hammasi o'tdi")
