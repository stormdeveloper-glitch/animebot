"""Firebase Admin: sayt va Flutter ilova o'rtasidagi umumiy ko'prik.

- verify_id_token: ilovadan kelgan so'rovdagi Firebase ID tokenni tekshiradi (kalitsiz ishlaydi)
- send_push / firestore: FIREBASE_CREDENTIALS (service account) kerak
"""
import asyncio
import json
import os

import firebase_admin
from firebase_admin import auth, credentials, firestore as _fs, messaging

from config import FIREBASE_CREDENTIALS, FIREBASE_PROJECT_ID

_app = None


def get_app():
    global _app
    if _app is None:
        raw = FIREBASE_CREDENTIALS.strip()
        if not raw:
            cred = credentials.ApplicationDefault()  # lazy: faqat kalit kerak bo'lgan chaqiruvda yuklanadi
        elif os.path.isfile(raw):
            cred = credentials.Certificate(raw)
        else:
            cred = credentials.Certificate(json.loads(raw))
        _app = firebase_admin.initialize_app(cred, {"projectId": FIREBASE_PROJECT_ID})
    return _app


async def verify_id_token(token: str) -> dict | None:
    """To'g'ri token bo'lsa decoded claims (uid, email...), aks holda None."""
    if not token:
        return None
    try:
        return await asyncio.to_thread(auth.verify_id_token, token, get_app())
    except Exception:
        return None


async def user_from_request(request) -> dict | None:
    header = request.headers.get("Authorization", "")
    return await verify_id_token(header[7:].strip() if header.startswith("Bearer ") else "")


async def send_push(title: str, body: str, *, token: str = "", topic: str = "", data: dict | None = None) -> str:
    msg = messaging.Message(
        notification=messaging.Notification(title=title, body=body),
        data={k: str(v) for k, v in (data or {}).items()},
        token=token or None,
        topic=topic or None,
    )
    return await asyncio.to_thread(messaging.send, msg, False, get_app())


def firestore():
    return _fs.client(get_app())
