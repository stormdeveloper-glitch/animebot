"""Firebase Admin: sayt va Flutter ilova o'rtasidagi umumiy ko'prik.

- verify_id_token: ilovadan kelgan so'rovdagi Firebase ID tokenni tekshiradi (kalitsiz ishlaydi)
- send_push / firestore: FIREBASE_CREDENTIALS (service account) kerak
"""
import asyncio
import json
import logging
import os

import firebase_admin
from firebase_admin import app_check, auth, credentials, firestore as _fs, messaging

_log = logging.getLogger(__name__)

from config import (
    FIREBASE_CREDENTIALS, FIREBASE_PROJECT_ID,
    APP_PACKAGE_NAME, APP_MIN_VERSION, APP_FIREBASE_IDS, APP_CHECK_REQUIRED,
)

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


def _ver(v: str) -> tuple:
    try:
        return tuple(int(p) for p in v.split("+")[0].split("."))
    except ValueError:
        return ()


class _NoCredential(credentials.Base):
    """App Check JWT'ni tekshirish faqat ochiq JWKS'ni talab qiladi; firebase-admin esa baribir kalit so'raydi."""

    def get_credential(self):
        import google.auth.credentials
        return google.auth.credentials.AnonymousCredentials()


_app_check_app = None


def app_check_app():
    """Service account'siz ishlaydigan alohida app (Railway'da FIREBASE_CREDENTIALS yo'q)."""
    global _app_check_app
    if _app_check_app is None:
        _app_check_app = firebase_admin.initialize_app(_NoCredential(), {"projectId": FIREBASE_PROJECT_ID}, name="app-check")
    return _app_check_app


async def check_app_request(request) -> tuple[int, str] | None:
    """Ilova so'rovini tekshiradi. Xato bo'lsa (status, sabab), to'g'ri bo'lsa None.

    Ilova yuboradigan headerlar: X-App-Package, X-App-Version, X-Firebase-AppCheck.
    """
    h = request.headers
    if h.get("X-App-Package", "") != APP_PACKAGE_NAME:
        return 403, "invalid_package"
    version = _ver(h.get("X-App-Version", ""))
    if not version:
        return 400, "invalid_version"
    if version < _ver(APP_MIN_VERSION):
        return 426, "update_required"
    if APP_CHECK_REQUIRED:
        token = h.get("X-Firebase-AppCheck", "")
        try:
            claims = await asyncio.to_thread(app_check.verify_token, token, app_check_app()) if token else None
        except Exception as e:
            _log.warning("App Check rad: token_len=%d %s: %s", len(token), type(e).__name__, e)
            claims = None
        if not claims or claims.get("sub") not in APP_FIREBASE_IDS:
            _log.warning("App Check rad: token_len=%d sub=%s", len(token), (claims or {}).get("sub"))
            return 401, "invalid_license"
    return None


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
