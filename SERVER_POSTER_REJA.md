# Aqlli poster — server rejasi

Avtomatik davom ettirish ("animeuz-aqlli-poster" scheduled task) shu fayldan o'qiydi: birinchi `[ ]` bandni bajaradi va `[x]` qiladi.

## Muammo
- Telegram posteri MP4 (animatsiya) bo'lsa `web_server.py: _video_first_frame` doim 1-kadrni oladi — ko'pincha qora ekran yoki logo.
- `nom_en` bo'sh bo'lsa `_fallback_poster_for_anime` o'zbekcha `nom` bilan AniList'dan qidiradi va ko'pincha topolmaydi.

## Qoidalar
- Ish papkasi: `D:\anime bot\animebot\.claude\worktrees\firebase-flutter-integration-999f58` (branch `claude/firebase-flutter-integration-999f58`).
- Faqat shu worktree'dagi server fayllari (`web_server.py`, `handlers/`, `utils/`) va `tests/` o'zgaradi. Flutter ilova (`app/`) ga tegilmaydi.
- **Push, deploy, Railway yo'q.** Faqat commit. Foydalanuvchi ertalab ko'rib, o'zi deploy qiladi.
- Ma'lumotlar bazasida: jadval o'chirish/qayta yaratish, ommaviy UPDATE/DELETE yo'q. Faqat bo'sh `nom_en` maydonini ishonchli moslikda to'ldirish ruxsat (3-band).
- Maxfiy kalitlar (`.env`, tokenlar) o'qilmaydi va yozilmaydi.
- Har banddan keyin: `python -m py_compile web_server.py` (va o'zgargan fayllar) xatosiz, `python tests/test_tg_stream.py` va yangi testlar o'tsin. pytest o'rnatilmagan — testlar `tests/test_tg_stream.py` uslubida oddiy `python tests/test_x.py` bilan ishlaydi (assert'lar).
- AniList limiti: daqiqasiga 90 so'rov — ommaviy ishlarda so'rovlar orasida kamida 1 soniya.
- Commit xabari o'zbekcha, oxirida `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Bandlar
- [x] Aqlli kadr: `_video_first_frame` o'rniga `_video_best_frame` — avval `-ss 1` va ffmpeg `thumbnail` filtri (eng xarakterli kadr) bilan kadr olinadi; natija deyarli qora bo'lsa (masalan `signalstats` YAVG < 25 yoki fayl hajmi juda kichik) boshqa vaqtdan (`-ss` 30% atrofida) qayta uriniladi; hech biri chiqmasa eski 1-kadr usuli. Video qisqa bo'lsa (`-ss` uzunlikdan katta) ham ishlashi kerak. Test: ffmpeg bilan sun'iy video yarat (`-f lavfi -i color=black:d=1` + `testsrc:d=2` concat), qora bo'lmagan kadr tanlanishini tekshir; ffmpeg yo'q bo'lsa test "o'tkazib yuborildi" deydi
- [x] Inglizcha nomni topish: `utils/anime_title.py` — `clean_title(nom)` (fasl/qism/yil/[18+]/"anime"/"o'zbek tilida" kabi qo'shimchalarni olib tashlaydi) va `best_anilist_match(nom, nom_en, natijalar)` — `_search_anilist_posters` natijalaridan english/romaji/native bilan `difflib` o'xshashligi bo'yicha eng yaxshisini va ishonch balini (0..1) qaytaradi. Ishonch < 0.75 bo'lsa natija yo'q deb hisoblanadi. Agar AniList topolmasa va `utils/ai_assistant.chat_with_ai` ishlasa — AI'dan faqat inglizcha/romaji nomni so'ra, so'ng uni AniList'da qayta tekshir (AI javobiga ko'r-ko'rona ishonilmaydi). `tests/test_anime_title.py`: 8-10 ta real ko'rinishdagi nom bilan test
- [ ] Poster tartibi: `_fallback_poster_for_anime` yangi moslashtiruvchidan foydalanadi; Telegram posteri MP4 bo'lsa avval ishonchli AniList posteri olinadi, topilmasa aqlli kadr. Ishonchli moslik topilganda `nom_en` faqat BO'SH bo'lsa bazaga yoziladi va `[poster] nom_en topildi: <id> <nom> -> <english> (<ball>)` deb log qilinadi. Mavjud `nom_en` hech qachon ustidan yozilmaydi
- [ ] Bot admin oqimi: `handlers/admin_handlers.py` da anime qo'shishda inglizcha nom `/skip` qilinsa, o'zbekcha nomdan avtomatik moslik qidiriladi va adminga "Topildi: <english> — to'g'rimi?" deb tasdiqlash tugmalari (Ha / Yo'q) bilan ko'rsatiladi; admin tasdiqlamaguncha saqlanmaydi
- [ ] Ommaviy to'ldirish (faqat qo'lda ishga tushadi): `scripts/backfill_nom_en.py` — `nom_en` bo'sh animelarni topib, standart holatda faqat `--dry-run` hisobot chiqaradi (id, nom, taklif, ball); `--apply` berilgandagina ball >= 0.85 bo'lganlarni yozadi. Skript tunda ishga TUSHIRILMAYDI — faqat yoziladi va dry-run kichik soxta ma'lumot bilan test qilinadi
