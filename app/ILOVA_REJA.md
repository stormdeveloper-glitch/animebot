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
