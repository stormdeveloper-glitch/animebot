# AnimeUZ ilova — ishlar rejasi

Avtomatik davom ettirish (scheduled task) shu fayldan o'qiydi: birinchi `[ ]` bandni bajaradi va `[x]` qiladi.

## Qoidalar
- Ish papkasi: `D:\anime bot\animebot\.claude\worktrees\firebase-flutter-integration-999f58\app`
- Har banddan keyin: `flutter analyze` toza bo'lsin, `flutter test --dart-define=API_BASE=http://127.0.0.1:18765` o'tsin, keyin commit (faqat shu branch, **push qilinmaydi**).
- Server (Python), Railway, maxfiy kalitlar va `main` branchiga tegilmaydi.
- Barcha matnlar o'zbekcha. Ranglar: fon #0D0B15, karta #1B172A, aksent #FF6B4A, binafsha #8B7BFF.
- Paket nomi `uz.animebot.app` o'zgarmaydi.

## Bandlar
- [x] Ikonka: `assets/icon.jpg` (foydalanuvchi logosi) dan launcher ikonka (flutter_launcher_icons), ilova nomi "AnimeUZ", splash rangi #0D0B15
- [x] Pastki menyu (NavigationBar): Bosh sahifa, Katalog, Edits, AI, Ko'proq
- [x] Bosh sahifa: avtomatik aylanadigan banner (PageView), statistika (/api/stats: users, animes, eps), "Davom ettirish", "Ommabop", "Ongoing", "Yangi" qatorlari
- [x] Animatsiyalar: poster → anime sahifasi Hero o'tishi, ro'yxat elementlari fade+slide bilan chiqishi, yuklanishda shimmer skeleton
- [x] Katalog: qidiruv + filtrlar (Barchasi, OnGoing, Tugallangan, Top, Yangi, 0+/7+/13+/16+/18+ — `yosh_toifa` bo'yicha), natija soni
- [x] Sevimlilar va ko'rish tarixi (lokal, shared_preferences): anime sahifasida yurakcha, player oxirgi qism va vaqtni eslaydi
- [x] Edits sahifasi: /api/anime-edits?q=&tag= — vertikal video kartalar, teg bosilsa filtr
- [x] AI chat: POST /api/ai/chat {message, device_id} → {ok, reply}; device_id lokal UUID; /api/ai/quota ko'rsatish
- [x] Global qidiruv (AniList): /api/anilist/search?q=&per=24 va /api/anilist/detail?id=
- [x] Ko'proq: Statistika, Adminlar (/api/admins: name, username, link, photo, is_super), Shikoyat/Taklif (POST /api/report {type, name, username, message}), Galereya (posterlar), Sozlamalar (kesh, versiya), Botga o'tish havolasi
- [x] O'yinlar (Karta jangi, Taxminlash) — Google login (Firebase Auth) kerak; login qilinmaguncha "Tez orada" kartasi
- [x] O'xshash animelar: anime sahifasi pastida "O'xshash animelar" qatori — mavjud katalog ro'yxatidan `janri` bo'yicha eng ko'p umumiy janrli 10 ta anime (o'zi chiqmaydi, server o'zgarmaydi); janr mosligi funksiyasiga test
- [x] Offline rejim: Ko'proq → "Yuklanganlar" sahifasi — video_cache.dart dagi keshlangan qismlar ro'yxati (anime nomi, qism, hajmi), bosilsa internetsiz o'ynaydi, o'chirish tugmasi; internet yo'q bo'lsa bosh sahifada shu sahifaga havola
- [x] Mavzu almashtirish: Sozlamalarda Qorong'i / Yorug' / Tizim tanlovi (shared_preferences), yorug' mavzu ham sayt aksent ranglari (#FF6B4A, #8B7BFF) bilan; mavjud qorong'i mavzu standart bo'lib qoladi
- [x] Push-bildirishnomalar (faqat ilova tomoni): firebase_messaging, Android 13+ bildirishnoma ruxsati, `new_episodes` topic'ga obuna, Sozlamalarda yoqish/o'chirish; bildirishnoma bosilsa `anime_id` bo'yicha anime sahifasi ochiladi. Server yuborish qismi qilinmaydi — buni foydalanuvchi keyin hal qiladi
- [x] Crashlytics: firebase_crashlytics — FlutterError.onError va PlatformDispatcher.onError xatolarni yuboradi (debug rejimda o'chiq). Agar Gradle plagini google-services.json talab qilsa va u yo'q bo'lsa — faqat Dart tomonini qo'sh; buning ham iloji bo'lmasa bandni [x] qilib oxiriga "— QOLDIRILDI: <sabab>" deb yoz — QOLDIRILDI: "faqat Dart" varianti yo'q — paket native Crashlytics SDK'ni ham olib keladi, u Crashlytics Gradle plagini (va google_app_id / google-services.json) bo'lmasa ishga tushishda "build ID missing" bilan ilovani yopishi mumkin; telefon ulanmagan, sinab bo'lmadi, Play qayta yuklash vazifasi sinalmagan buildni yuborishi mumkin. Keyin: google-services.json + com.google.gms.google-services va com.google.firebase.crashlytics plaginlari bilan, telefonda sinab qo'shiladi
