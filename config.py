import os
from dotenv import load_dotenv

load_dotenv()

BOT_TOKEN = os.getenv("BOT_TOKEN")
BOT_USERNAME = os.getenv("BOT_USERNAME")
SUPER_ADMIN_ID = int(os.getenv("SUPER_ADMIN_ID", 0))
ADMIN_IDS = [int(x) for x in os.getenv("ADMIN_IDS", "").split(",") if x]
MAIN_CHANNEL_ID = os.getenv("MAIN_CHANNEL_ID")
MAIN_CHANNEL_USERNAME = os.getenv("MAIN_CHANNEL_USERNAME", "")
# --- AI: OpenRouter (faqat bepul modellar) ---
OPENROUTER_API_KEY = os.getenv("OPENROUTER_API_KEY", "").strip()
OPENROUTER_BASE_URL = os.getenv("OPENROUTER_BASE_URL", "https://openrouter.ai/api/v1").rstrip("/")
OPENROUTER_MODELS = [m.strip() for m in os.getenv("OPENROUTER_MODELS", "").split(",") if m.strip()]
OPENROUTER_APP_NAME = os.getenv("OPENROUTER_APP_NAME", "ANIME UZ").strip()
OPENROUTER_SITE_URL = os.getenv("OPENROUTER_SITE_URL", "").strip()

# --- GROQ AI (qo'shimcha bepul provayder, ixtiyoriy) ---
GROQ_API_KEY = os.getenv("GROQ_API_KEY", "").strip()
GROQ_MODEL_GENERAL = os.getenv("GROQ_MODEL_GENERAL", "llama-3.3-70b-versatile")

# Provayderlar tartibi va model limitiga yetganda almashish
AI_PROVIDER_ORDER = [p.strip().lower() for p in os.getenv("AI_PROVIDER_ORDER", "openrouter,groq").split(",") if p.strip()]
AI_MODEL_COOLDOWN_SECONDS = int(os.getenv("AI_MODEL_COOLDOWN_SECONDS", "600"))
AI_MAX_MODEL_ATTEMPTS = int(os.getenv("AI_MAX_MODEL_ATTEMPTS", "4"))

# --- AI chat: kunlik bepul urinishlar ---
AI_DAILY_LIMIT = 20
AI_QUOTA_TZ_OFFSET = 5  # Toshkent (UTC+5)
AI_IP_DAILY_GUARD = 60

# --- Yuminaning ovozi (Gemini TTS). Kalit bo'sh bo'lsa brauzerning o'z ovozi ishlaydi ---
GEMINI_API_KEY = os.getenv("GEMINI_API_KEY", "").strip()
# Suhbatda Gemini faqat zaxira: bepul modellarning hammasi javob bermagandagina ishlaydi. 0 bo'lsa suhbatda umuman ishlatilmaydi
GEMINI_CHAT_MODEL = "gemini-3.5-flash-lite"
GEMINI_CHAT_DAILY = 100  # butun sayt va bot uchun kunlik so'rovlar
GEMINI_TTS_MODEL = "gemini-3.8-flash-lite-tts"
GEMINI_TTS_VOICE = "Leda"
GEMINI_TTS_DAILY = 300  # butun sayt uchun kunlik chegara: yangi ovozlar va eshitilgan gaplar alohida sanaladi
GEMINI_STT_MODEL = "gemini-transcribe-1"  # o'zbekcha gapni matnga aylantirish
WEB_PUBLIC_ORIGIN = os.getenv("WEB_PUBLIC_ORIGIN", "").rstrip("/")
WEB_SESSION_TTL_HOURS = int(os.getenv("WEB_SESSION_TTL_HOURS", "24"))
WEB_RATE_LIMIT_PER_MIN = int(os.getenv("WEB_RATE_LIMIT_PER_MIN", "180"))
WEB_API_RATE_LIMIT_PER_MIN = int(os.getenv("WEB_API_RATE_LIMIT_PER_MIN", "90"))
WEB_MEDIA_RATE_LIMIT_PER_MIN = int(os.getenv("WEB_MEDIA_RATE_LIMIT_PER_MIN", "120"))
WEB_MAX_CONCURRENT_REQUESTS = int(os.getenv("WEB_MAX_CONCURRENT_REQUESTS", "80"))
WEB_REQUEST_TIMEOUT_SECONDS = int(os.getenv("WEB_REQUEST_TIMEOUT_SECONDS", "25"))
BOT_USER_RATE_LIMIT_PER_MIN = int(os.getenv("BOT_USER_RATE_LIMIT_PER_MIN", "80"))

# --- Animatsiyali (custom) emoji ---
# Telegram custom emoji (<tg-emoji>) ni faqat Fragment'da username sotib olgan botlar
# yoki egasi Premium bo'lgan botlar yubora oladi. Aks holda Telegram butun xabarni
# rad etadi ("can't parse entities") va foydalanuvchi hech narsa ko'rmaydi.
# Shuning uchun standart holatda oddiy emoji yuboriladi; "1" qilib yoqsangiz animatsiyali.
CUSTOM_EMOJI_ENABLED = os.getenv("CUSTOM_EMOJI_ENABLED", "0").strip().lower() in {"1", "true", "yes", "on"}

# --- ANILIST API ---
ANILIST_CLIENT_ID = os.getenv("ANILIST_CLIENT_ID", "").strip()
ANILIST_CLIENT_SECRET = os.getenv("ANILIST_CLIENT_SECRET", "").strip()
ANILIST_REDIRECT_URI = os.getenv("ANILIST_REDIRECT_URI", "").strip()

# ── Support Bot ───────────────────────────────────────────────────────────────
SUPPORT_BOT_TOKEN   = os.getenv("SUPPORT_BOT_TOKEN", "")       # Support botning tokeni
SUPPORT_GROUP_ID    = int(os.getenv("SUPPORT_GROUP_ID", 0))    # Admin guruhi ID (-100...)
SUPPORT_BOT_USERNAME = os.getenv("SUPPORT_BOT_USERNAME", "")   # @support_bot_username
MAIN_BOT_USERNAME   = os.getenv("BOT_USERNAME", "")            # Asosiy bot username (info uchun)

# Google OAuth
GOOGLE_CLIENT_ID     = os.getenv("GOOGLE_CLIENT_ID", "")
GOOGLE_CLIENT_SECRET = os.getenv("GOOGLE_CLIENT_SECRET", "")
GOOGLE_REDIRECT_URI  = os.getenv("GOOGLE_REDIRECT_URI", "")  # https://yoursite.railway.app/callback

# TezCheck (Click/Payme) — VIP to'lovi. Kalit va kassa bo'sh bo'lsa VIP eskicha, chek orqali ishlaydi
TEZCHECK_API_KEY        = os.getenv("TEZCHECK_API_KEY", "").strip()
TEZCHECK_CASH_DESK      = os.getenv("TEZCHECK_CASH_DESK", "").strip()       # cdk_...
TEZCHECK_WEBHOOK_SECRET = os.getenv("TEZCHECK_WEBHOOK_SECRET", "").strip()  # whsec_...

# Firebase (sayt + Flutter ilova uchun umumiy backend)
FIREBASE_PROJECT_ID  = os.getenv("FIREBASE_PROJECT_ID", "animebot-uz")
FIREBASE_CREDENTIALS = os.getenv("FIREBASE_CREDENTIALS", "")  # service account JSON fayl yo'li yoki JSON matni
# Web config maxfiy emas (brauzerga beriladi), himoya Security Rules orqali
FIREBASE_WEB_CONFIG = {
    "apiKey": os.getenv("FIREBASE_API_KEY", "AIzaSyAErcdR6YBbOyRtsc-JmCj99EqY4N5nbOk"),
    "authDomain": f"{FIREBASE_PROJECT_ID}.firebaseapp.com",
    "projectId": FIREBASE_PROJECT_ID,
    "storageBucket": f"{FIREBASE_PROJECT_ID}.firebasestorage.app",
    "messagingSenderId": os.getenv("FIREBASE_SENDER_ID", "821095843200"),
    "appId": os.getenv("FIREBASE_WEB_APP_ID", "1:821095843200:web:b7f8d86827d317c2612d65"),
}

# Flutter ilova tekshiruvi (/api/app/* so'rovlari uchun)
APP_PACKAGE_NAME   = os.getenv("APP_PACKAGE_NAME", "uz.animeofficial.app")
APP_MIN_VERSION    = os.getenv("APP_MIN_VERSION", "1.0.0")
APP_FIREBASE_IDS   = [x.strip() for x in os.getenv(
    "APP_FIREBASE_IDS", "1:821095843200:android:2b396fe28a14efbd612d65,1:821095843200:android:2acd62b54a10e4f1612d65").split(",") if x.strip()]
APP_CHECK_REQUIRED = os.getenv("APP_CHECK_REQUIRED", "1") != "0"  # litsenziya: Firebase App Check (Play Integrity)

# Telegram MTProto (server videoni bot nomidan stream qiladi; token telefonga bormaydi)
TG_API_ID   = int(os.getenv("TG_API_ID", "0") or 0)   # my.telegram.org
TG_API_HASH = os.getenv("TG_API_HASH", "")

# Google AdSense (sayt): publisher ID, masalan ca-pub-1234567890123456. Bo'sh bo'lsa reklama o'chiq
ADSENSE_CLIENT = os.getenv("ADSENSE_CLIENT", "").strip()

# Spotify OAuth
SPOTIFY_CLIENT_ID     = os.getenv("SPOTIFY_CLIENT_ID", "")
SPOTIFY_CLIENT_SECRET = os.getenv("SPOTIFY_CLIENT_SECRET", "")
SPOTIFY_REDIRECT_URI  = os.getenv("SPOTIFY_REDIRECT_URI", "")  # https://yoursite.railway.app/callbackspotify

BASE_DIR = os.path.dirname(os.path.abspath(__file__))

# Railway Volume uchun yo'lni tekshirish
if os.path.exists("/app/data"):
    DATA_DIR = "/app/data"
else:
    DATA_DIR = os.path.join(BASE_DIR, "data")

DB_PATH = os.path.join(DATA_DIR, "bot.db")
DATABASE_URL = os.getenv("DATABASE_URL", "")
MYSQL_URL = os.getenv("MYSQL_URL", "")

BUCKET = os.getenv("BUCKET", "")
REGION = os.getenv("REGION", "")
ENDPOINT = os.getenv("ENDPOINT", "")
ACCESS_KEY_ID = os.getenv("ACCESS_KEY_ID", "")
SECRET_ACCESS_KEY = os.getenv("SECRET_ACCESS_KEY", "")

# Instagram Graph API — professional akkauntdagi reel/postlarni import qilish uchun
INSTAGRAM_ACCESS_TOKEN = os.getenv("INSTAGRAM_ACCESS_TOKEN", "")
INSTAGRAM_USER_ID = os.getenv("INSTAGRAM_USER_ID", "")
INSTAGRAM_API_VERSION = os.getenv("INSTAGRAM_API_VERSION", "v24.0")

# Papkani yaratish (agar yo'q bo'lsa)
os.makedirs(DATA_DIR, exist_ok=True)
