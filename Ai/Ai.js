/* ══════════════════════════════════════════════════════════
   AnimeUz Ai - ANIME UZ
   Suhbatlar tarixi (localStorage), kunlik 5 urinish, AniList kartalari va kesh.
   ══════════════════════════════════════════════════════════ */

(() => {
    'use strict';

    // ── DOM ──
    const $ = (id) => document.getElementById(id);
    const chatBody = $('chatBody');
    const chatMessages = $('chatMessages');
    const welcome = $('welcome');
    const composer = $('composer');
    const input = $('messageInput');
    const adminInput = $('adminPasswordInput');
    const sendBtn = $('sendBtn');
    const quotaBadge = $('quotaBadge');
    const quotaText = $('quotaText');
    const quotaNote = $('quotaNote');
    const historyPanel = $('historyPanel');
    const historyList = $('historyList');
    const historyBackdrop = $('historyBackdrop');
    const chatMenu = $('chatMenu');

    // ── Konstantalar ──
    const LS_SESSIONS = 'az_ai_chat_sessions';
    const LS_MSG_PREFIX = 'az_ai_chat_msgs_';
    const LS_ACTIVE = 'az_ai_active_session';
    const LS_THEME = 'az_ai_theme';
    const LS_PERSONAJ = 'az_ai_personaj';
    const LS_OVOZ = 'az_ai_ovoz';
    const LS_DEVICE = 'az_device_id';
    const LS_CACHE_VERSION = 'az_ai_cache_version';
    const LS_POSTER_CACHE = 'az_ai_poster_cache_v1';
    const LS_DETAIL_CACHE = 'az_ai_detail_cache_v1';
    const MAX_INPUT = 800;
    const MAX_SESSIONS = 60;
    const MAX_CACHED_POSTERS = 80;
    const MAX_CACHED_DETAILS = 40;
    const DETAIL_CACHE_TTL = 6 * 60 * 60 * 1000;
    const CACHE_CHECK_MS = 15 * 60 * 1000;

    const state = {
        sessions: [],
        activeId: null,
        messages: [],
        waiting: false,
        adminPassword: false,
        quota: { limit: 20, used: 0, remaining: 20, reset_at: null },
        options: { reasoning: false, research: false },
        theme: 'dark',
        speakingBtn: null,
        cacheVersion: localStorage.getItem(LS_CACHE_VERSION) || '',
        cacheNextCheck: 0,
        modalCard: null,
        lastFocused: null,
    };

    // ── Suhbatdosh: bitta Yumina, uch xil kiyim va uslub. Uslubning o'zi serverda (_AI_PERSONAJLAR) ──
    const PERSONAJ = {
        maktab: { nom: 'Yumina', rasm: '/static/qiz3d/yuz-maktab.webp', savol: 'Bugun nimani birga topamiz?', takliflar: ['Bugun nima ko\'rsam bo\'ladi?', 'Naruto haqida gapirib ber', 'Meni kuldirib ber'] },
        qish: { nom: 'Qishki Yumina', rasm: '/static/qiz3d/yuz-qish.webp', savol: 'Choy damladim, nimadan gaplashamiz?', takliflar: ['Qish kechasiga anime tanla', 'Yurakka yaqin anime bormi?', 'Bugun kayfiyatim yo\'q'] },
        texno: { nom: 'Yumina 2050', rasm: '/static/qiz3d/yuz-texno.webp', savol: 'Kelajakdan keldim. Nimani hal qilamiz?', takliflar: ['Ilmiy fantastik anime tavsiya qil', '2050-yil qanaqa?', 'Kod yozishda yordam ber'] },
        oddiy: { nom: 'AnimeUz Ai', rasm: '/Ai/Ai.png', savol: 'Sizga qanday yordam beray?' },
    };
    let personaj = 'oddiy';
    const oddiyTakliflar = [...$('quickPrompts').children];
    let qiz = null;          // 3D ko'rsatgich, birinchi marta kerak bo'lganda yuklanadi
    let qizKiyimi = '';      // hozir ko'rinib turgan kiyim
    const qolSilkit = () => { if (!matchMedia('(prefers-reduced-motion: reduce)').matches) qiz.salom(); };
    const qizTayyor = () => (qiz && qizKiyimi === personaj ? qiz : null);

    function sahnaXabari(matn, qayta) {
        const p = $('sahnaHolat');
        p.textContent = matn;
        if (!qayta) return;
        const b = document.createElement('button');
        b.type = 'button';
        b.textContent = 'Qayta urinish';
        b.onclick = qizniKiyintir;
        p.append(b);
    }

    async function qizniKiyintir() {
        const kim = personaj;
        if (kim === 'oddiy' || qizKiyimi === kim) return;
        sahnaXabari('Yumina kelyapti...');
        try {
            const { yumina } = await import('/static/qiz3d/yumina.js?v=7');
            qiz = qiz || yumina($('sahnaRasm'), { suhbat: true });
            if (kim !== personaj) return;
            const bor = await qiz.kiyim(`/static/qiz3d/${kim}.vrm?v=1`);
            if (kim !== personaj) return;
            if (!bor) throw new Error('model yuklanmadi');
            qizKiyimi = kim;
            sahnaXabari('');
            sahnaOlchami();
            qiz.oyla(state.waiting);
            qiz.tingla(!!gap?.tinglov);
            if (!state.waiting) qolSilkit();
        } catch (err) {
            console.warn('Yumina:', err);
            if (kim === personaj) sahnaXabari("Yumina ko'rinmadi, lekin suhbat ishlaydi.", true);
        }
    }

    function sahnaOlchami() {   // telefonda yozishma boshlangach sahna kichrayadi va yuzini ko'rsatadi; jonli suhbatda katta qoladi
        const kichik = state.messages.length > 0 && !gap;
        $('sahna').classList.toggle('is-kichik', kichik);
        if (qiz) qiz.yaqin(kichik && matchMedia('(max-width: 820px)').matches ? 1 : 0.55);
    }

    function personajTanla(kim) {
        ovozToxta();
        personaj = PERSONAJ[kim] ? kim : 'oddiy';
        ovozTugmasi();
        if (gap && personaj === 'oddiy') gapTugat();
        const p = PERSONAJ[personaj];
        localStorage.setItem(LS_PERSONAJ, personaj);
        document.querySelectorAll('#suhbatdosh button').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.personaj === personaj)));
        $('sahna').hidden = personaj === 'oddiy';
        welcome.classList.toggle('qiz-bor', personaj !== 'oddiy');
        $('welcomeLine').textContent = p.savol;
        $('quickPrompts').replaceChildren(...(p.takliflar || []).map((t) => {
            const b = document.createElement('button');
            b.type = 'button';
            b.dataset.prompt = b.textContent = t;
            return b;
        }), ...(p.takliflar ? [] : oddiyTakliflar));
        input.placeholder = 'Yozing...';
        qizniKiyintir();
    }

    // ── Yuminaning ovozi: server audio beradi (Gemini, Leda), AnalyserNode spektri labni qimirlatadi ──
    let ovozYoniq = localStorage.getItem(LS_OVOZ) === 'on';   // yozishmada javob faqat so'ralsa o'qiladi (Gemini limiti tejaladi), jonli suhbatda doim
    let ovozBor = true;      // serverda kalit bo'lmasa bir marta bilinadi va qayta so'ralmaydi
    let audio = null;
    let tahlil = null;
    let manba = null;
    let ovozTugadi = null;   // gapirish tugashini kutayotgan jonli suhbatni uyg'otadi
    let gapirish = Promise.resolve();
    let ovozNavbat = 0;      // har to'xtatishda oshadi: kechikib kelgan ovoz ijro etilmaydi

    function audioTayyor() {   // brauzer ovozga faqat bosish paytida ruxsat beradi
        try {
            if (!audio) {
                audio = new (window.AudioContext || window.webkitAudioContext)();
                tahlil = audio.createAnalyser();
                tahlil.fftSize = 2048;
                tahlil.smoothingTimeConstant = 0.3;
                tahlil.connect(audio.destination);
            }
            if (audio.state !== 'running') audio.resume().catch(() => {});
        } catch { audio = null; }
    }

    function ovozToxta() {
        ovozNavbat++;
        if (manba) {
            manba.onended = null;
            manba.stop();
            manba.disconnect();
            manba = null;
        }
        if (window.speechSynthesis) window.speechSynthesis.cancel();
        if (qiz) { qiz.ovoz(null); qiz.gapir(0); }
        if (state.speakingBtn) state.speakingBtn.classList.remove('is-on');
        state.speakingBtn = null;
        ovozTugadi?.();
        ovozTugadi = null;
    }

    async function ovozBer(matn, kim, men) {   // true: ovoz boshlandi yoki endi kerak emas; false: boshqa yo'l kerak
        if (!audio || !ovozBor) return false;
        try {
            const res = await fetch('/api/ai/ovoz', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json', ...authHeaders() },
                body: JSON.stringify({ matn: plainText(matn), personaj: kim }),
            });
            if (res.status === 501) ovozBor = false;
            if (!res.ok) return men !== ovozNavbat;
            const bufer = await audio.decodeAudioData(await res.arrayBuffer());
            if (men !== ovozNavbat) return true;
            manba = audio.createBufferSource();
            manba.buffer = bufer;
            manba.connect(tahlil);
            manba.onended = ovozToxta;
            manba.start();
            qizTayyor()?.ovoz(tahlil);
            return true;
        } catch (err) {
            console.warn('Ovoz:', err);
            return men !== ovozNavbat;
        }
    }

    const gapVaqti = (matn) => Math.min(9, Math.max(1.4, plainText(matn).length / 16));   // ovozsiz gapirish davomiyligi

    async function gapirtir(matn) {   // javobni ovozda aytadi va gap tugaguncha kutadi; ovoz bo'lmasa lab taxminiy qimirlaydi
        const men = ovozNavbat;
        const tugash = new Promise((ok) => { ovozTugadi = ok; });
        const boshlandi = personaj !== 'oddiy' && (ovozYoniq || gap) && await ovozBer(matn, personaj, men);
        if (men !== ovozNavbat) return;
        if (gap) gapHolati('gapiryapti');
        if (!boshlandi) {
            if (gap && window.speechSynthesis?.getVoices().some((v) => /^uz/i.test(v.lang))) brauzerOvozi(matn);
            else {
                const s = gapVaqti(matn);
                qizTayyor()?.gapir(s);
                setTimeout(() => { if (men === ovozNavbat) ovozToxta(); }, s * 1000);
            }
        }
        await tugash;
    }

    // ── Jonli suhbat: tinglash -> o'ylash -> gapirish -> yana tinglash ──
    const tinglagich = import('/static/tingla.js?v=1');
    const TINGLASH_XATOSI = {
        ruxsat: "Mikrofonga ruxsat berilmagan. Brauzer sozlamasidan yoqing.",
        mikrofon: 'Mikrofon topilmadi yoki band.',
        sozlanmagan: "Bu brauzer o'zbekchani tanimaydi. Chrome'da ochib ko'ring yoki yozing.",
        tarmoq: "Ovozni matnga aylantirib bo'lmadi. Internetni tekshiring.",
    };
    const tinglashXatosi = (err) => TINGLASH_XATOSI[err.kod] || TINGLASH_XATOSI.tarmoq;
    const GAP_HOLATI = {   // holat matni va asosiy tugmaning vazifasi
        tayyor: ['', 'Yumina bilan gaplashish'],
        tinglayapti: ['Eshityapman, gapiring', 'Gapirib bo\'ldim'],
        oylayapti: ["O'ylayapman...", "O'ylayapti"],
        gapiryapti: ["Gapini bo'lish uchun bosing", "Gapini bo'lish"],
        pauza: ['Davom etish uchun bosing', 'Davom etish'],
    };
    let gap = null;   // {tinglov, jim, davom}

    function gapHolati(holat, izoh = '') {
        $('gap').dataset.holat = holat;
        $('gapHolat').textContent = izoh || GAP_HOLATI[holat][0];
        $('gapBtn').setAttribute('aria-label', GAP_HOLATI[holat][1]);
        $('gapBtn').disabled = holat === 'oylayapti';
        if (holat !== 'oylayapti') $('gapMatn').textContent = '';
    }

    function gapBoshla() {
        if (state.waiting || state.adminPassword) return;
        audioTayyor();
        ovozToxta();
        gap = { tinglov: null, jim: 0, davom: null };
        document.querySelector('.chat-panel').classList.add('is-suhbat');
        $('gapYop').hidden = false;
        sahnaOlchami();
        scrollToBottom();
        gapAylan(gap);
    }

    function gapTugat(xabar) {
        const men = gap;
        if (!men) return;
        gap = null;
        men.tinglov?.bekor();
        men.davom?.();
        ovozToxta();
        qiz?.tingla(false);
        document.querySelector('.chat-panel').classList.remove('is-suhbat');
        $('gapYop').hidden = true;
        gapHolati('tayyor');
        sahnaOlchami();
        autosize();
        if (personaj !== 'oddiy') $('gapBtn').focus();
        if (xabar) toast(xabar, 'error');
    }

    async function gapAylan(men) {
        const pauza = (izoh) => new Promise((ok) => {
            men.jim = 0;
            men.davom = ok;
            gapHolati('pauza', izoh);
        });
        while (gap === men) {
            if (state.quota.remaining <= 0) return gapTugat(`Kunlik ${state.quota.limit} ta urinish tugadi. Ertaga yangilanadi.`);
            let matn = '';
            try {
                const { tingla } = await tinglagich;
                if (gap !== men) return;
                gapHolati('tinglayapti');
                men.tinglov = tingla({
                    audio,
                    qisman: (t) => { if (gap === men) $('gapMatn').textContent = t; },
                    daraja: (d) => $('gap').style.setProperty('--d', d.toFixed(2)),
                });
                qizTayyor()?.tingla(true);
                matn = await men.tinglov.natija;
            } catch (err) {
                men.tinglov = null;
                qiz?.tingla(false);
                if (gap === men) await pauza(tinglashXatosi(err));
                continue;
            }
            men.tinglov = null;
            qiz?.tingla(false);
            if (gap !== men) return;
            if (!matn) {   // jim turilsa mikrofon cheksiz yoniq qolmaydi
                if (++men.jim >= 2) await pauza('Sizni eshitmadim. Tayyor bo\'lsangiz, bosing.');
                continue;
            }
            men.jim = 0;
            $('gapMatn').textContent = matn;
            gapHolati('oylayapti');
            const javob = await submit(matn);
            if (gap !== men) return;
            if (state.adminPassword) return gapTugat();
            if (!javob) {
                if (state.quota.remaining > 0) await pauza('Javob kelmadi. Qayta urinish uchun bosing.');
                continue;
            }
            await gapirish;
            await new Promise((ok) => setTimeout(ok, 250));   // karnaydagi ovoz dumi mikrofonga tushmasin
        }
    }

    function gapBosildi() {
        audioTayyor();
        if (!gap) return gapBoshla();
        if (gap.davom) { const davom = gap.davom; gap.davom = null; davom(); }
        else if (gap.tinglov) gap.tinglov.tugat();
        else ovozToxta();
    }

    function ovozTugmasi() {
        const b = $('ovozBtn');
        b.hidden = personaj === 'oddiy';
        b.setAttribute('aria-pressed', String(ovozYoniq));
        b.title = ovozYoniq ? 'Ovoz yoniq' : 'Ovoz o\'chiq';
    }

    function qizJavobi(matn, xato, kartali) {   // javobga qarab yuz va harakat
        if (!xato) gapirish = gapirtir(matn);
        const q = qizTayyor();
        if (!q) return;
        q.kayfiyat(xato ? 'sad' : kartali ? 'surprised' : 'happy', xato ? 4 : 1.6);
        if (xato) return;
        if (/\b(salom|assalom|xayr)/i.test(matn.slice(0, 60))) qolSilkit();
    }

    // ── Yordamchilar ──
    function deviceId() {
        let id = localStorage.getItem(LS_DEVICE);
        if (!id) {
            id = 'dev_' + Math.random().toString(36).slice(2) + Date.now().toString(36);
            localStorage.setItem(LS_DEVICE, id);
        }
        return id;
    }

    const DEVICE_ID = deviceId();
    const authHeaders = () => {
        const token = localStorage.getItem('az_token') || '';
        return token ? { Authorization: 'Bearer ' + token } : {};
    };

    function escapeHtml(value) {
        return String(value ?? '').replace(/[&<>"']/g, (ch) => ({
            '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
        }[ch]));
    }

    function formatMarkdown(text) {
        let out = escapeHtml(text || '');
        out = out
            .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
            .replace(/(^|[\s(])\*([^*\n]+)\*/g, '$1<em>$2</em>')
            .replace(/`([^`]+)`/g, '<code>$1</code>')
            .replace(/\n/g, '<br>');
        return out;
    }

    function plainText(text) {
        return String(text || '')
            .replace(/\[(?:ANIME_CARD|ANILIST_CARD):[^\]]*\]/g, '')
            .replace(/[*_`#>]/g, '')
            .replace(/<[^>]+>/g, '')
            .trim();
    }

    function toast(message, type = '') {
        const stack = $('toastStack');
        const el = document.createElement('div');
        el.className = 'toast' + (type ? ' is-' + type : '');
        el.textContent = message;
        stack.appendChild(el);
        setTimeout(() => {
            el.classList.add('is-out');
            setTimeout(() => el.remove(), 260);
        }, 3200);
    }

    function scrollToBottom(smooth = true) {
        chatBody.scrollTo({ top: chatBody.scrollHeight, behavior: smooth ? 'smooth' : 'auto' });
    }

    function newId() {
        return 'c' + Date.now().toString(36) + Math.random().toString(36).slice(2, 8);
    }

    function loadJSON(key, fallback) {
        try {
            const raw = localStorage.getItem(key);
            return raw ? JSON.parse(raw) : fallback;
        } catch {
            return fallback;
        }
    }

    // ——— Qurilma keshi (posterlar, ma'lumotlar, havolalar) ———
    function readCacheStore(key) {
        const store = loadJSON(key, null);
        if (!store || typeof store.items !== 'object' || !store.items || store.version !== state.cacheVersion) {
            return { version: state.cacheVersion, items: {} };
        }
        return store;
    }

    function writeCacheStore(key, store) {
        try {
            localStorage.setItem(key, JSON.stringify(store));
        } catch {
            // localStorage to'lgan bo'lsa, eng eski yozuvlarni tozalab qayta urinamiz.
            try {
                const items = Object.entries(store.items || {})
                    .sort((a, b) => (a[1].ts || 0) - (b[1].ts || 0))
                    .slice(-Math.floor(Object.keys(store.items || {}).length / 2));
                store.items = Object.fromEntries(items);
                localStorage.setItem(key, JSON.stringify(store));
            } catch { /* kesh mavjud bo'lmasa ham sahifa ishlaydi */ }
        }
    }

    function pruneCache(store, max) {
        const rows = Object.entries(store.items || {});
        if (rows.length <= max) return;
        rows.sort((a, b) => (a[1].ts || 0) - (b[1].ts || 0));
        store.items = Object.fromEntries(rows.slice(rows.length - max));
    }

    function posterCacheKey(card) {
        return card.kind + ':' + String(card.id);
    }

    function getCachedPoster(card) {
        const store = readCacheStore(LS_POSTER_CACHE);
        const hit = store.items[posterCacheKey(card)];
        return hit && hit.src ? hit.src : '';
    }

    function rememberPoster(card, img) {
        if (!img || !img.src || img.dataset.cacheTried === '1') return;
        const key = posterCacheKey(card);
        try {
            const url = new URL(img.src, window.location.origin);
            const ok = url.origin === window.location.origin
                && (/^\/poster\/[0-9]+$/.test(url.pathname) || /^\/api\/ai\/poster\/[0-9]+$/.test(url.pathname));
            if (!ok) return;
        } catch {
            return;
        }
        img.dataset.cacheTried = '1';

        const save = () => {
            try {
                if (!img.naturalWidth || !img.naturalHeight) return;
                const width = 180;
                const height = Math.round(width * 1.5);
                const canvas = document.createElement('canvas');
                canvas.width = width;
                canvas.height = height;
                const ctx = canvas.getContext('2d');
                if (!ctx) return;
                ctx.drawImage(img, 0, 0, width, height);
                const src = canvas.toDataURL('image/jpeg', 0.74);
                if (!src || src.length > 60000) return;
                const store = readCacheStore(LS_POSTER_CACHE);
                store.items[key] = { src, ts: Date.now() };
                pruneCache(store, MAX_CACHED_POSTERS);
                writeCacheStore(LS_POSTER_CACHE, store);
            } catch { /* rasm keshlanmasa ham ko'rinadi */ }
        };

        if (img.complete && img.naturalWidth) save();
        else img.addEventListener('load', save, { once: true });
    }

    async function loadCacheVersion() {
        try {
            const res = await fetch('/api/ai/cache/version', {
                cache: 'no-store',
                headers: authHeaders(),
            });
            const data = await res.json();
            if (!data || !data.ok || !data.version) return;
            const oldVersion = state.cacheVersion;
            state.cacheVersion = String(data.version);
            try { localStorage.setItem(LS_CACHE_VERSION, state.cacheVersion); } catch { /* ignore */ }
            const seconds = Math.max(300, Number(data.check_after_seconds) || 900);
            state.cacheNextCheck = Date.now() + seconds * 1000;
            if (oldVersion && oldVersion !== state.cacheVersion) {
                try {
                    localStorage.removeItem(LS_POSTER_CACHE);
                    localStorage.removeItem(LS_DETAIL_CACHE);
                } catch { /* ignore */ }
                renderAll();
            }
        } catch {
            state.cacheNextCheck = Date.now() + CACHE_CHECK_MS;
        }
    }

    function scheduleCacheCheck() {
        window.setInterval(() => {
            if (document.hidden) return;
            loadCacheVersion();
        }, CACHE_CHECK_MS);
        document.addEventListener('visibilitychange', () => {
            if (!document.hidden && Date.now() >= state.cacheNextCheck) loadCacheVersion();
        });
    }

    function greetingName(user) {
        if (!user) return "do'stim";
        const email = String(user.email || '').trim();
        if (email) {
            const local = email.split('@')[0].replace(/[._+\-]+/g, ' ').replace(/\d+/g, ' ').trim();
            const first = local.split(/\s+/).filter(Boolean)[0];
            if (first) return first.charAt(0).toUpperCase() + first.slice(1);
        }
        if (user.name) {
            const first = String(user.name).trim().split(/\s+/)[0];
            if (first) return first;
        }
        return "do'stim";
    }

    function displayInitial(user) {
        const name = (user && (user.name || user.email)) || '';
        return String(name).trim().charAt(0).toUpperCase() || 'AI';
    }

    // ── Mavzu ──
    function applyTheme(theme) {
        state.theme = theme === 'light' ? 'light' : 'dark';
        document.documentElement.dataset.theme = state.theme;
        localStorage.setItem(LS_THEME, state.theme);
        const meta = document.querySelector('meta[name="theme-color"]');
        if (meta) meta.content = state.theme === 'light' ? '#edf4ef' : '#0f1424';
        const sun = $('themeSunBtn');
        const moon = $('themeMoonBtn');
        if (sun) sun.setAttribute('aria-pressed', String(state.theme === 'light'));
        if (moon) moon.setAttribute('aria-pressed', String(state.theme === 'dark'));
    }

    function initTheme() {
        const saved = localStorage.getItem(LS_THEME);
        if (saved) {
            applyTheme(saved);
            return;
        }
        const prefersLight = window.matchMedia && window.matchMedia('(prefers-color-scheme: light)').matches;
        applyTheme(prefersLight ? 'light' : 'dark');
    }

    // ── Foydalanuvchi ──
    function applyUser(user) {
        const img = $('userAvatarImg');
        const fallback = document.querySelector('.avatar-fallback');
        const greetName = $('greetName');
        if (greetName) greetName.textContent = greetingName(user);
        if (fallback) fallback.textContent = displayInitial(user);

        if (user && typeof user.picture === 'string' && /^https:\/\//.test(user.picture) && img) {
            img.src = user.picture;
            img.hidden = false;
            img.onerror = () => { img.hidden = true; if (fallback) fallback.hidden = false; };
            if (fallback) fallback.hidden = true;
        }
    }

    function initUser() {
        const user = loadJSON('az_user', null);
        applyUser(user);

        const hour = new Date().getHours();
        const prefix = hour < 6 ? 'Xayrli tun' : hour < 12 ? 'Xayrli tong' : hour < 18 ? 'Xayrli kun' : 'Xayrli kech';
        $('greetingPrefix').textContent = prefix;

        // Google OAuth sessiyasi bo'lsa, email nomini serverdan aniqlashtiramiz.
        const token = localStorage.getItem('az_token') || '';
        if (token && (!user || !user.email)) {
            fetch('/api/auth/me', { headers: authHeaders() })
                .then((res) => res.json())
                .then((data) => {
                    if (!data || !data.ok || !data.user) return;
                    try { localStorage.setItem('az_user', JSON.stringify(data.user)); } catch { /* ignore */ }
                    applyUser(data.user);
                })
                .catch(() => { /* mehmon sifatida davom etadi */ });
        }
    }

    // ── Suhbatlar ──
    function loadSessions() {
        const stored = loadJSON(LS_SESSIONS, []);
        state.sessions = Array.isArray(stored)
            ? stored.filter((s) => s && typeof s.id === 'string')
            : [];
    }

    function saveSessions() {
        localStorage.setItem(LS_SESSIONS, JSON.stringify(state.sessions.slice(0, MAX_SESSIONS)));
    }

    function loadMessages(id) {
        if (!id) return [];
        const stored = loadJSON(LS_MSG_PREFIX + id, []);
        return Array.isArray(stored) ? stored.filter((m) => m && typeof m.text === 'string') : [];
    }

    function saveMessages() {
        if (!state.activeId) return;
        localStorage.setItem(LS_MSG_PREFIX + state.activeId, JSON.stringify(state.messages));
    }

    function sessionById(id) {
        return state.sessions.find((s) => s.id === id) || null;
    }

    function touchSession() {
        if (!state.activeId) return;
        const session = sessionById(state.activeId);
        if (!session) return;
        session.count = state.messages.length;
        session.updated_at = new Date().toISOString();
        if (session.title === 'Yangi suhbat') {
            const firstUser = state.messages.find((m) => m.role === 'user');
            if (firstUser) session.title = firstUser.text.replace(/\s+/g, ' ').slice(0, 46);
        }
        state.sessions = [session, ...state.sessions.filter((s) => s.id !== session.id)];
        saveSessions();
        renderHistory();
        syncSession(session);
    }

    function ensureSession() {
        let session = state.activeId ? sessionById(state.activeId) : null;
        if (session) return session;

        const id = state.activeId || newId();
        session = {
            id,
            title: 'Yangi suhbat',
            created_at: new Date().toISOString(),
            updated_at: new Date().toISOString(),
            count: 0,
        };
        state.activeId = id;
        state.sessions.unshift(session);
        localStorage.setItem(LS_ACTIVE, id);
        saveSessions();
        renderHistory();
        return session;
    }

    function syncSession(session) {
        fetch('/api/ai/sessions', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json', ...authHeaders() },
            body: JSON.stringify({
                device_id: DEVICE_ID,
                session_id: session.id,
                title: session.title,
                message_count: session.count || 0,
            }),
        }).catch(() => { });
    }

    function syncDeleteSession(id) {
        fetch(`/api/ai/sessions/${encodeURIComponent(id)}?device_id=${encodeURIComponent(DEVICE_ID)}`, {
            method: 'DELETE',
            headers: authHeaders(),
        }).catch(() => { });
    }

    function groupSessions() {
        const groups = new Map();
        const now = new Date();
        const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();

        for (const session of state.sessions) {
            const ts = Date.parse(session.updated_at || session.created_at || '') || 0;
            const days = ts ? Math.floor((startOfToday - new Date(ts).setHours(0, 0, 0, 0)) / 86400000) : 99;
            let label;
            if (days <= 0) label = 'Bugun';
            else if (days === 1) label = 'Kecha';
            else if (days <= 5) label = "So'nggi 5 kun";
            else if (days <= 7) label = "So'nggi 7 kun";
            else label = 'Avvalroq';
            if (!groups.has(label)) groups.set(label, []);
            groups.get(label).push(session);
        }
        return groups;
    }

    function renderHistory() {
        historyList.innerHTML = '';
        const groups = groupSessions();

        if (!state.sessions.length) {
            const empty = document.createElement('div');
            empty.className = 'history-empty';
            empty.innerHTML = `
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                    <path d="M21 12a8.5 8.5 0 0 1-12.3 7.6L3 21l1.4-5.7A8.5 8.5 0 1 1 21 12Z"/>
                    <path d="M8 12h8"/>
                </svg>
                <span>Hozircha suhbatlar yo'q.<br>Birinchi savolingizni yozing!</span>`;
            historyList.appendChild(empty);
            return;
        }

        for (const [label, sessions] of groups) {
            const group = document.createElement('div');
            group.className = 'history-group';
            const title = document.createElement('h3');
            title.textContent = label;
            group.appendChild(title);

            for (const session of sessions) {
                const item = document.createElement('div');
                item.className = 'history-item' + (session.id === state.activeId ? ' is-active' : '');
                item.dataset.id = session.id;
                item.setAttribute('role', 'button');
                item.tabIndex = 0;

                const icon = document.createElement('span');
                icon.className = 'history-item-ico';
                icon.innerHTML = `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 12a8.5 8.5 0 0 1-12.3 7.6L3 21l1.4-5.7A8.5 8.5 0 1 1 21 12Z"/></svg>`;

                const labelEl = document.createElement('span');
                labelEl.className = 'history-item-title';
                labelEl.textContent = session.title || 'Suhbat';

                const del = document.createElement('button');
                del.type = 'button';
                del.className = 'history-item-del';
                del.setAttribute('aria-label', 'Suhbatni o\'chirish');
                del.innerHTML = `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg>`;

                item.append(icon, labelEl, del);
                group.appendChild(item);
            }
            historyList.appendChild(group);
        }
    }

    function switchSession(id) {
        if (state.waiting) {
            toast('Javob kutilmoqda. Iltimos, biroz kuting.');
            return;
        }
        ovozToxta();
        state.activeId = id;
        localStorage.setItem(LS_ACTIVE, id);
        state.messages = loadMessages(id);
        renderAll();
        renderHistory();
        closeHistoryDrawer();
    }

    function newChat() {
        if (state.waiting) {
            toast('Javob kutilmoqda. Iltimos, biroz kuting.');
            return;
        }
        ovozToxta();
        // Bo'sh suhbat tarixga yozilmaydi.
        state.activeId = null;
        state.messages = [];
        setAdminMode(false);
        localStorage.removeItem(LS_ACTIVE);
        renderAll();
        renderHistory();
        closeHistoryDrawer();
        input.focus();
    }

    function deleteSession(id) {
        state.sessions = state.sessions.filter((s) => s.id !== id);
        localStorage.removeItem(LS_MSG_PREFIX + id);
        saveSessions();
        syncDeleteSession(id);

        if (state.activeId === id) {
            state.activeId = null;
            state.messages = [];
            localStorage.removeItem(LS_ACTIVE);
            renderAll();
        }
        renderHistory();
        toast("Suhbat o'chirildi.");
    }

    function deleteAllSessions() {
        if (!state.sessions.length) {
            toast("Tarix allaqachon bo'sh.");
            return;
        }
        if (!window.confirm('Barcha suhbatlar tarixini o\'chirishni tasdiqlaysizmi?')) return;
        const ids = state.sessions.map((s) => s.id);
        for (const id of ids) {
            localStorage.removeItem(LS_MSG_PREFIX + id);
            syncDeleteSession(id);
        }
        state.sessions = [];
        state.activeId = null;
        state.messages = [];
        localStorage.removeItem(LS_ACTIVE);
        saveSessions();
        renderAll();
        renderHistory();
        toast("Barcha suhbatlar o'chirildi.");
    }

    function clearCurrentChat() {
        if (!state.activeId) {
            state.messages = [];
            renderAll();
            return;
        }
        deleteSession(state.activeId);
    }

    // ── Render ──
    function renderAll() {
        chatMessages.innerHTML = '';
        welcome.classList.toggle('is-hidden', state.messages.length > 0);
        state.messages.forEach((msg, index) => {
            chatMessages.appendChild(buildMessageRow(msg, index));
        });
        scrollToBottom(false);
        updateComposerState();
        sahnaOlchami();
    }

    function buildMessageRow(msg, index) {
        const row = document.createElement('div');
        row.className = 'msg-row ' + (msg.role === 'user' ? 'user' : 'bot');
        row.dataset.index = String(index);

        const avatar = document.createElement('div');
        avatar.className = 'msg-avatar';
        if (msg.role === 'user') {
            avatar.textContent = userInitial();
        } else {
            const img = document.createElement('img');
            const kim = PERSONAJ[msg.kim] || PERSONAJ.oddiy;
            img.src = kim.rasm;
            img.alt = kim.nom;
            avatar.appendChild(img);
        }

        const content = document.createElement('div');
        content.className = 'msg-content';

        const bubble = document.createElement('div');
        bubble.className = 'msg-bubble';

        let text = msg.text;
        if (msg.role === 'bot') {
            const parsed = parseCards(text);
            text = parsed.text;
            bubble.innerHTML = formatMarkdown(text);
            if (parsed.cards.length) {
                row.classList.add('has-cards');
                bubble.appendChild(buildCards(parsed.cards));
            }
        } else {
            bubble.textContent = text;
        }

        content.appendChild(bubble);
        content.appendChild(buildActions(msg, index));
        row.append(avatar, content);
        return row;
    }

    function userInitial() {
        return displayInitial(loadJSON('az_user', null));
    }

    function icon(name) {
        const icons = {
            copy: '<path d="M9 9h9v11H7V9h2Z"/><path d="M6 15H4V4h9v2"/>',
            like: '<path d="M7 21H4V10h3M7 10l4-7a2 2 0 0 1 2 2v4h4.5a2.5 2.5 0 0 1 2.4 3.2l-1.5 6A2.5 2.5 0 0 1 16 21H7"/>',
            dislike: '<path d="M17 3h3v11h-3M17 14l-4 7a2 2 0 0 1-2-2v-4H6.5a2.5 2.5 0 0 1-2.4-3.2l1.5-6A2.5 2.5 0 0 1 8 3h9"/>',
            speak: '<path d="M4 9v6h4l5 4V5L8 9H4Z"/><path d="M16.5 8.5a5 5 0 0 1 0 7M19 6a8.5 8.5 0 0 1 0 12"/>',
            download: '<path d="M12 3v12"/><path d="m7 10 5 5 5-5"/><path d="M4 21h16"/>',
            regen: '<path d="M20 11a8 8 0 1 0-2.3 6"/><path d="M20 5v6h-6"/>',
        };
        return `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${icons[name] || ''}</svg>`;
    }

    function buildActions(msg, index) {
        const actions = document.createElement('div');
        actions.className = 'msg-actions';

        const defs = [{ action: 'copy', label: 'Nusxa olish', ico: 'copy' }];
        if (msg.role === 'bot') {
            defs.push(
                { action: 'like', label: 'Yoqdi', ico: 'like' },
                { action: 'dislike', label: 'Yoqmadi', ico: 'dislike' },
                { action: 'speak', label: "Ovozli o'qish", ico: 'speak' },
                { action: 'download', label: 'Yuklab olish', ico: 'download' },
                { action: 'regen', label: 'Qayta yaratish', ico: 'regen' },
            );
        }

        for (const def of defs) {
            const btn = document.createElement('button');
            btn.type = 'button';
            btn.dataset.action = def.action;
            btn.dataset.index = String(index);
            btn.title = def.label;
            btn.setAttribute('aria-label', def.label);
            btn.innerHTML = icon(def.ico);
            if (msg.feedback === def.action) btn.classList.add('is-on');
            actions.appendChild(btn);
        }
        return actions;
    }

    function parseCards(text) {
        const cards = [];
        let clean = String(text || '');

        clean = clean.replace(/\[ANIME_CARD:([^\]]*)\]/g, (_, body) => {
            const [id, title, cover, year, episodes, type] = body.split('|');
            if (/^[0-9]+$/.test(id || '')) {
                cards.push({ kind: 'local', id, title, cover, year, episodes, type });
            }
            return '';
        });

        clean = clean.replace(/\[ANILIST_CARD:([^\]]*)\]/g, (_, body) => {
            const [id, title, cover, url, year, episodes, score, format, status] = body.split('|');
            if (id) cards.push({ kind: 'anilist', id, title, cover, url, year, episodes, score, format, status });
            return '';
        });

        return { text: clean.replace(/\n{3,}/g, '\n\n').trim(), cards };
    }

    function safeImageUrl(raw) {
        if (!raw) return '';
        try {
            const url = new URL(raw, window.location.origin);
            if (url.protocol === 'data:' && /^data:image\/(jpeg|png|webp);base64,/i.test(raw)) return raw;
            if (url.origin === window.location.origin && /^\/(poster|api\/ai\/poster)\/[0-9]+$/.test(url.pathname)) {
                return url.href;
            }
            if (url.protocol === 'https:' && /(^|\.)anilist\.co$/i.test(url.hostname)) return url.href;
        } catch { /* ignore */ }
        return '';
    }

    function safeExternalUrl(raw) {
        if (!raw) return '';
        try {
            const url = new URL(raw);
            if (url.protocol === 'https:') return url.href;
        } catch { /* ignore */ }
        return '';
    }

    function cardPosterUrl(card) {
        if (card.kind === 'anilist') {
            const version = state.cacheVersion ? `?v=${encodeURIComponent(state.cacheVersion)}` : '';
            return `/api/ai/poster/${encodeURIComponent(card.id)}${version}`;
        }
        const safe = safeImageUrl(card.cover);
        return safe || `/poster/${encodeURIComponent(card.id)}`;
    }

    function statusLabel(value) {
        const raw = String(value || '').toUpperCase();
        if (!raw) return '';
        if (raw.includes('RELEASING') || raw.includes('ONGOING') || raw.includes('DAVOM')) return 'Davom etmoqda';
        if (raw.includes('FINISHED') || raw.includes('TUGALLANGAN')) return 'Tugallangan';
        if (raw.includes('NOT_YET') || raw.includes('CHIQMOQDA')) return 'Chiqmoqda';
        if (raw.includes('CANCELLED') || raw.includes('BEKOR')) return 'Bekor qilingan';
        if (raw.includes('HIATUS') || raw.includes("TO'XTATILGAN")) return "To'xtatilgan";
        return raw;
    }

    function formatLabel(value) {
        const raw = String(value || '').toUpperCase();
        const map = {
            TV: 'TV', TV_SHORT: 'TV qisqa', MOVIE: 'Film', SPECIAL: 'Special',
            OVA: 'OVA', ONA: 'ONA', MUSIC: 'Musiqa',
        };
        return map[raw] || (raw ? raw.replace(/_/g, ' ') : '');
    }

    function episodeText(value) {
        const match = String(value || '').match(/[0-9]+/);
        return match ? `${match[0]} qism` : '';
    }

    function scoreText(value) {
        const num = Number(value);
        if (!Number.isFinite(num) || num <= 0) return '';
        return `${Math.round(num)}/100`;
    }

    function makeBadge(text, cls = '') {
        if (!text) return null;
        const span = document.createElement('span');
        span.className = 'ai-badge' + (cls ? ' ' + cls : '');
        if (cls === 'is-score') {
            span.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 2.5l2.9 6.1 6.6.9-4.8 4.7 1.2 6.6-5.9-3.2-5.9 3.2 1.2-6.6L2.5 9.5l6.6-.9L12 2.5z"/></svg>';
            span.appendChild(document.createTextNode(text));
        } else {
            span.textContent = text;
        }
        return span;
    }

    function buildCards(cards) {
        const wrap = document.createElement('div');
        wrap.className = 'ai-cards';

        for (const card of cards.slice(0, 5)) {
            const el = document.createElement('button');
            el.type = 'button';
            el.className = 'ai-card';
            el.setAttribute('aria-label', `${card.title || 'Anime'} haqida batafsil ma'lumot`);
            el.setAttribute('aria-haspopup', 'dialog');

            const poster = document.createElement('div');
            poster.className = 'ai-card-poster';

            const img = document.createElement('img');
            img.alt = card.title || 'Anime';
            img.loading = 'lazy';
            const cached = getCachedPoster(card);
            if (cached) {
                img.src = cached;
            } else {
                img.src = cardPosterUrl(card);
                img.onerror = () => {
                    const fallback = safeImageUrl(card.cover);
                    if (fallback && fallback !== img.src) img.src = fallback;
                    else img.src = '../Ai/Ai.png';
                };
                rememberPoster(card, img);
            }
            poster.appendChild(img);

            const info = document.createElement('div');
            info.className = 'ai-card-info';

            const title = document.createElement('div');
            title.className = 'ai-card-title';
            title.textContent = card.title || 'Anime';

            const badges = document.createElement('div');
            badges.className = 'ai-card-badges';
            const status = makeBadge(
                statusLabel(card.kind === 'anilist' ? card.status : card.type),
                'is-status',
            );
            const score = makeBadge(scoreText(card.score), 'is-score');
            const episodes = makeBadge(episodeText(card.episodes), 'is-ep');
            const format = makeBadge(formatLabel(card.format), 'is-type');
            [status, score, episodes, format].forEach((badge) => { if (badge) badges.appendChild(badge); });
            if (!badges.childElementCount) {
                const fallback = makeBadge(card.kind === 'local' ? 'ANIME UZ' : 'AniList', 'is-type');
                if (fallback) badges.appendChild(fallback);
            }

            info.append(title, badges);
            el.append(poster, info);
            el.addEventListener('click', () => openAnimeModal(card));
            wrap.appendChild(el);
        }
        return wrap;
    }

    // ——— To'liq ma'lumot oynasi ———
    function element(tag, className, text) {
        const el = document.createElement(tag);
        if (className) el.className = className;
        if (text !== undefined) el.textContent = text;
        return el;
    }

    function detailCacheKey(card) {
        return 'detail:' + card.kind + ':' + String(card.id);
    }

    async function fetchAnimeDetail(card) {
        const store = readCacheStore(LS_DETAIL_CACHE);
        const key = detailCacheKey(card);
        const hit = store.items[key];
        if (hit && hit.ts && Date.now() - hit.ts < DETAIL_CACHE_TTL && hit.data) return hit.data;

        const url = card.kind === 'local'
            ? `/api/animes/${encodeURIComponent(card.id)}`
            : `/api/anilist/detail?id=${encodeURIComponent(card.id)}`;
        const res = await fetch(url, { headers: authHeaders() });
        const data = await res.json();
        if (!data || !data.ok) throw new Error((data && data.error) || 'Ma\'lumot topilmadi');

        const payload = card.kind === 'local'
            ? { kind: 'local', anime: data.anime }
            : { kind: 'anilist', anime: data.result };

        store.items[key] = { ts: Date.now(), data: payload };
        pruneCache(store, MAX_CACHED_DETAILS);
        writeCacheStore(LS_DETAIL_CACHE, store);
        return payload;
    }

    function openAnimeModal(card) {
        const modal = $('animeModal');
        const content = $('animeModalContent');
        if (!modal || !content) return;
        state.modalCard = card;
        state.lastFocused = document.activeElement;

        content.replaceChildren();
        const loading = element('div', 'anime-detail-loading');
        loading.append(element('span', 'spinner'), element('p', '', 'AniList ma\'lumotlari yuklanmoqda...'));
        content.appendChild(loading);

        modal.hidden = false;
        document.body.classList.add('modal-open');
        $('animeModalClose').focus();

        fetchAnimeDetail(card)
            .then((payload) => {
                if (state.modalCard !== card) return;
                renderAnimeDetail(content, payload, card);
            })
            .catch((err) => {
                if (state.modalCard !== card) return;
                content.replaceChildren();
                const box = element('div', 'anime-detail-error');
                box.append(
                    element('p', '', err && err.message ? err.message : 'Ma\'lumotni yuklab bo\'lmadi.'),
                    element('p', '', 'Internet aloqasini tekshirib, kartani qayta bosing.'),
                );
                content.appendChild(box);
            });
    }

    function closeAnimeModal() {
        const modal = $('animeModal');
        if (!modal || modal.hidden) return;
        modal.hidden = true;
        state.modalCard = null;
        document.body.classList.remove('modal-open');
        const content = $('animeModalContent');
        if (content) content.replaceChildren();
        if (state.lastFocused && typeof state.lastFocused.focus === 'function') {
            state.lastFocused.focus();
        }
    }

    function modalPoster(payload, card) {
        const anime = payload.anime || {};
        const wrap = element('div', 'anime-detail-poster');
        const img = document.createElement('img');
        img.alt = anime.nom || anime.title || card.title || 'Anime';
        const cached = getCachedPoster(card);
        if (cached) {
            img.src = cached;
        } else {
            const raw = payload.kind === 'anilist'
                ? (anime.poster_url || `/api/ai/poster/${card.id}`)
                : (anime.rams_url || `/poster/${card.id}`);
            img.src = safeImageUrl(raw) || cardPosterUrl(card);
            rememberPoster({ kind: payload.kind, id: card.id }, img);
        }
        wrap.appendChild(img);
        return wrap;
    }

    function appendBadges(container, specs) {
        const wrap = element('div', 'anime-detail-badges');
        for (const spec of specs) {
            const badge = makeBadge(spec.text, spec.cls || '');
            if (badge) wrap.appendChild(badge);
        }
        if (wrap.childElementCount) container.appendChild(wrap);
    }

    function appendChips(section, title, values) {
        if (!values || !values.length) return;
        const block = element('div', 'anime-detail-section');
        block.appendChild(element('h3', '', title));
        const list = element('div', 'anime-chip-list');
        values.forEach((value) => {
            if (value) list.appendChild(element('span', 'anime-chip', value));
        });
        if (list.childElementCount) block.appendChild(list);
        if (block.childElementCount > 1) section.appendChild(block);
    }

    function renderAnimeDetail(content, payload, card) {
        content.replaceChildren();
        const anime = payload.anime || {};
        const isAniList = payload.kind === 'anilist';

        const hero = element('div', 'anime-detail-hero');
        const bannerUrl = safeImageUrl(anime.banner);
        if (bannerUrl) {
            const banner = document.createElement('img');
            banner.className = 'anime-detail-banner';
            banner.src = bannerUrl;
            banner.alt = '';
            hero.appendChild(banner);
        }

        const head = element('div', 'anime-detail-head');
        head.appendChild(modalPoster(payload, card));

        const headings = element('div', 'anime-detail-headings');
        const title = element('h2', 'anime-detail-title', anime.nom || anime.title || card.title || 'Anime');
        title.id = 'animeModalTitle';
        headings.appendChild(title);
        const mainTitle = String(anime.nom || anime.title || card.title || '').trim().toLowerCase();
        const subTitle = [...new Set(
            (isAniList ? [anime.title_romaji, anime.title_native] : [anime.nom_en, anime.fandub])
                .filter((value) => value && String(value).trim().toLowerCase() !== mainTitle),
        )].join(' • ');
        if (subTitle) headings.appendChild(element('p', 'anime-detail-sub', subTitle));
        head.appendChild(headings);
        hero.appendChild(head);
        content.appendChild(hero);

        const body = element('div', 'anime-detail-body');
        appendBadges(body, [
            { text: statusLabel(anime.status || (isAniList ? '' : anime.aniType)), cls: 'is-status' },
            { text: scoreText(anime.score), cls: 'is-score' },
            { text: episodeText(anime.episodes || anime.qismi || anime.ep_count), cls: 'is-ep' },
            { text: formatLabel(anime.format), cls: 'is-type' },
            { text: anime.year || anime.yili ? `${anime.year || anime.yili}-yil` : '', cls: 'is-type' },
            { text: anime.season ? String(anime.season).toLowerCase() : '', cls: 'is-type' },
        ]);

        const description = anime.description || anime.tavsif || '';
        if (description) body.appendChild(element('p', 'anime-detail-description', description));

        if (isAniList) {
            appendChips(body, 'Janrlar', anime.genres || []);
            appendChips(body, 'Studiyalar', anime.studios || []);
            appendChips(body, 'Teglar', (anime.tags || []).map((tag) => tag.name));

            if (anime.relations && anime.relations.length) {
                const section = element('div', 'anime-detail-section');
                section.appendChild(element('h3', '', 'Bog\'liq animelar'));
                const grid = element('div', 'anime-relations');
                anime.relations.slice(0, 8).forEach((rel) => {
                    const row = element('div', 'anime-relation');
                    const relCover = safeImageUrl(rel.cover);
                    if (relCover) {
                        const img = document.createElement('img');
                        img.src = relCover;
                        img.alt = rel.title || '';
                        img.loading = 'lazy';
                        row.appendChild(img);
                    }
                    const info = element('div');
                    info.appendChild(element('strong', '', rel.title || 'Anime'));
                    info.appendChild(element('span', '', formatLabel(rel.format) || rel.relation_type || ''));
                    row.appendChild(info);
                    grid.appendChild(row);
                });
                section.appendChild(grid);
                body.appendChild(section);
            }

            if (anime.characters && anime.characters.length) {
                const section = element('div', 'anime-detail-section');
                section.appendChild(element('h3', '', 'Qahramonlar'));
                const grid = element('div', 'anime-cast');
                anime.characters.slice(0, 8).forEach((person) => {
                    const row = element('div', 'anime-cast-item');
                    const photo = safeImageUrl(person.image);
                    if (photo) {
                        const img = document.createElement('img');
                        img.src = photo;
                        img.alt = person.name || '';
                        img.loading = 'lazy';
                        row.appendChild(img);
                    }
                    const info = element('div');
                    info.appendChild(element('strong', '', person.name || 'Nomsiz'));
                    info.appendChild(element('span', '', person.role === 'MAIN' ? 'Asosiy' : 'Ikkinchi darajali'));
                    row.appendChild(info);
                    grid.appendChild(row);
                });
                section.appendChild(grid);
                body.appendChild(section);
            }

            const links = (anime.links || [])
                .map((link) => ({ url: safeExternalUrl(link.url), label: link.site || 'Havola' }))
                .filter((link) => link.url);
            const site = safeExternalUrl(anime.site_url);
            if (site) links.unshift({ url: site, label: 'AniList sahifasi' });

            if (links.length) {
                const section = element('div', 'anime-detail-section');
                section.appendChild(element('h3', '', 'Havolalar'));
                const list = element('div', 'anime-detail-links');
                links.slice(0, 8).forEach((link) => {
                    const a = element('a', 'anime-detail-link', link.label);
                    a.href = link.url;
                    a.target = '_blank';
                    a.rel = 'noopener noreferrer';
                    list.appendChild(a);
                });
                section.appendChild(list);
                body.appendChild(section);
            }
        } else {
            appendChips(body, 'Janrlar', String(anime.janri || '').split(/[,/]/).map((s) => s.trim()).filter(Boolean));
            appendChips(body, 'Ma\'lumotlar', [
                anime.davlat ? `Davlat: ${anime.davlat}` : '',
                anime.yosh_toifa ? `Yosh: ${anime.yosh_toifa}` : '',
                anime.qismi ? `Qismlar: ${anime.qismi}` : '',
            ]);
        }

        content.appendChild(body);
    }
    function showTyping() {
        removeTyping();
        const row = document.createElement('div');
        row.className = 'msg-row bot';
        row.id = 'typingIndicator';
        row.innerHTML = `
            <div class="msg-avatar"><img src="${PERSONAJ[personaj].rasm}" alt="${PERSONAJ[personaj].nom}"></div>
            <div class="msg-content">
                <div class="msg-bubble"><div class="typing-dots"><span></span><span></span><span></span></div></div>
            </div>`;
        chatMessages.appendChild(row);
        welcome.classList.add('is-hidden');
        scrollToBottom();
    }

    function removeTyping() {
        const el = $('typingIndicator');
        if (el) el.remove();
    }

    // ── Xabar amallari ──
    function addMessage(role, text) {
        const msg = { role, text, ts: Date.now() };
        if (role === 'bot' && personaj !== 'oddiy') msg.kim = personaj;
        state.messages.push(msg);
        ensureSession();
        saveMessages();
        touchSession();
        renderAll();
        return state.messages.length - 1;
    }

    function updateMessageFeedback(index, value) {
        const msg = state.messages[index];
        if (!msg) return;
        msg.feedback = msg.feedback === value ? null : value;
        saveMessages();
        renderAll();
    }

    function copyText(text) {
        const clean = plainText(text);
        if (navigator.clipboard && window.isSecureContext) {
            navigator.clipboard.writeText(clean).then(
                () => toast('Nusxa olindi.', 'success'),
                () => toast('Nusxa olish imkoni bo\'lmadi.', 'error'),
            );
            return;
        }
        const area = document.createElement('textarea');
        area.value = clean;
        area.style.position = 'fixed';
        area.style.opacity = '0';
        document.body.appendChild(area);
        area.select();
        try {
            document.execCommand('copy');
            toast('Nusxa olindi.', 'success');
        } catch {
            toast('Nusxa olish imkoni bo\'lmadi.', 'error');
        }
        area.remove();
    }

    function downloadMessage(msg, index) {
        const blob = new Blob([plainText(msg.text)], { type: 'text/plain;charset=utf-8' });
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        const session = sessionById(state.activeId);
        a.href = url;
        a.download = `animeuz-ai-${(session && session.title ? session.title : 'suhbat').slice(0, 30)}-${index + 1}.txt`;
        document.body.appendChild(a);
        a.click();
        a.remove();
        URL.revokeObjectURL(url);
        toast('Fayl yuklab olindi.', 'success');
    }

    function speakMessage(msg, btn) {
        const oldingi = state.speakingBtn;
        ovozToxta();
        if (oldingi === btn) return;
        audioTayyor();
        state.speakingBtn = btn;
        btn.classList.add('is-on');
        const men = ovozNavbat;
        const kim = msg.kim || (personaj === 'oddiy' ? '' : personaj);
        (kim ? ovozBer(msg.text, kim, men) : Promise.resolve(false)).then((bor) => {
            if (!bor && men === ovozNavbat) brauzerOvozi(msg.text);
        });
    }

    function brauzerOvozi(text) {   // Gemini ovozi bo'lmasa: brauzerning o'zi o'qiydi, spektri olinmaydi, lab taxminiy qimirlaydi
        if (!('speechSynthesis' in window)) {
            ovozToxta();
            toast('Brauzeringiz ovozli o\'qishni qo\'llamaydi.', 'error');
            return;
        }
        const men = ovozNavbat;
        const utterance = new SpeechSynthesisUtterance(plainText(text));
        utterance.lang = 'uz-UZ';
        utterance.rate = 1;
        qizTayyor()?.gapir(600);
        utterance.onend = utterance.onerror = () => { if (men === ovozNavbat) ovozToxta(); };
        window.speechSynthesis.speak(utterance);
    }

    function regenerate() {
        if (state.waiting) return;
        const lastUserIndex = findLastUserIndex();
        if (lastUserIndex < 0) {
            toast('Qayta yaratish uchun savol topilmadi.');
            return;
        }
        // Oxirgi bot javobini olib tashlaymiz.
        while (state.messages.length && state.messages[state.messages.length - 1].role === 'bot') {
            state.messages.pop();
        }
        saveMessages();
        renderAll();
        requestReply(state.messages[lastUserIndex].text);
    }

    function findLastUserIndex() {
        for (let i = state.messages.length - 1; i >= 0; i -= 1) {
            if (state.messages[i].role === 'user') return i;
        }
        return -1;
    }

    chatMessages.addEventListener('click', (event) => {
        const btn = event.target.closest('.msg-actions button');
        if (!btn) return;
        const index = Number(btn.dataset.index);
        const msg = state.messages[index];
        if (!msg) return;

        switch (btn.dataset.action) {
            case 'copy':
                copyText(msg.text);
                break;
            case 'like':
            case 'dislike':
                updateMessageFeedback(index, btn.dataset.action);
                break;
            case 'speak':
                speakMessage(msg, btn);
                break;
            case 'download':
                downloadMessage(msg, index);
                break;
            case 'regen':
                regenerate();
                break;
            default:
                break;
        }
    });

    // ── Kvota ──
    function formatReset(iso) {
        if (!iso) return '';
        const date = new Date(iso);
        if (Number.isNaN(date.getTime())) return '';
        return date.toLocaleString('uz-UZ', {
            day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit',
        });
    }

    function updateQuotaUI(quota) {
        if (!quota) return;
        if (typeof quota.limit === 'number') state.quota.limit = quota.limit;
        if (typeof quota.used === 'number') state.quota.used = quota.used;
        if (typeof quota.remaining === 'number') state.quota.remaining = quota.remaining;
        if (quota.reset_at) state.quota.reset_at = quota.reset_at;

        const { remaining, limit, reset_at } = state.quota;
        quotaText.textContent = `${remaining}/${limit}`;
        quotaBadge.classList.toggle('is-low', remaining > 0 && remaining <= 2);
        quotaBadge.classList.toggle('is-empty', remaining <= 0);

        if (remaining <= 0) {
            composer.classList.add('is-locked');
            quotaNote.hidden = false;
            quotaNote.textContent = reset_at
                ? `Kunlik limit tugadi. Yangilanish: ${formatReset(reset_at)} (Toshkent).`
                : 'Kunlik limit tugadi. Ertaga yangilanadi.';
        } else {
            composer.classList.remove('is-locked');
            quotaNote.hidden = true;
            quotaNote.textContent = '';
        }
        updateComposerState();
    }

    async function loadQuota() {
        try {
            const res = await fetch(`/api/ai/quota?device_id=${encodeURIComponent(DEVICE_ID)}`, {
                headers: authHeaders(),
            });
            const data = await res.json();
            if (data && data.ok) updateQuotaUI(data);
        } catch { /* quota keyin yangilanadi */ }
    }

    async function loadRemoteSessions() {
        try {
            const res = await fetch(`/api/ai/sessions?device_id=${encodeURIComponent(DEVICE_ID)}`, {
                headers: authHeaders(),
            });
            const data = await res.json();
            if (!data || !data.ok || !Array.isArray(data.sessions)) return;

            let changed = false;
            for (const remote of data.sessions) {
                if (!remote || !/^[A-Za-z0-9_-]{6,64}$/.test(remote.session_id || '')) continue;
                if (sessionById(remote.session_id)) continue;
                if (loadMessages(remote.session_id).length) continue;

                state.sessions.push({
                    id: remote.session_id,
                    title: remote.title || 'Suhbat',
                    created_at: remote.created_at || remote.updated_at || new Date().toISOString(),
                    updated_at: remote.updated_at || new Date().toISOString(),
                    count: Number(remote.message_count) || 0,
                    remote: true,
                });
                changed = true;
            }

            if (changed) {
                state.sessions.sort((a, b) => String(b.updated_at).localeCompare(String(a.updated_at)));
                saveSessions();
                renderHistory();
            }
        } catch { /* server metadata mavjud emas */ }
    }

    function updateComposerState() {
        const disabled = state.waiting || state.quota.remaining <= 0;
        sendBtn.disabled = disabled;
        input.disabled = state.quota.remaining <= 0 && !state.waiting;
        adminInput.disabled = state.waiting;
    }

    function setAdminMode(enabled) {
        state.adminPassword = !!enabled;
        input.hidden = state.adminPassword;
        adminInput.hidden = !state.adminPassword;
        if (state.adminPassword) {
            adminInput.value = '';
            adminInput.focus();
        } else {
            input.focus();
        }
    }

    // ── So'rov yuborish ──
    function buildPrompt(text) {
        const prefixes = [];
        if (state.options.reasoning) prefixes.push('Avval qisqacha fikr yuritib, keyin batafsil javob ber.');
        if (state.options.research) prefixes.push('Mavzuni chuqur tahlil qil, ishonchli ma\'lumotlarga asoslanib batafsil yoz.');
        const prefix = prefixes.length ? prefixes.join(' ') + '\n\n' : '';
        return (prefix + text).slice(0, MAX_INPUT);
    }

    async function submit(text) {
        const source = state.adminPassword ? adminInput.value : input.value;
        const raw = String(text ?? source).trim();
        if (!raw || state.waiting) return false;
        if (personaj !== 'oddiy' && ovozYoniq) audioTayyor();
        if (state.quota.remaining <= 0 && !state.adminPassword) {
            toast(`Kunlik ${state.quota.limit} ta urinish tugadi. Ertaga yangilanadi.`, 'error');
            return false;
        }

        const display = state.adminPassword ? '••••••' : raw;
        const apiMessage = state.adminPassword ? raw : buildPrompt(raw);

        addMessage('user', display);
        if (state.adminPassword) {
            adminInput.value = '';
            adminInput.focus();
        } else {
            input.value = '';
            autosize();
            if (!gap) input.focus();
        }

        return requestReply(apiMessage, display);
    }

    async function requestReply(apiMessage, displayMessage = '') {
        if (state.waiting) return false;
        let boldi = false;
        state.waiting = true;
        updateComposerState();
        showTyping();
        ovozToxta();
        qizTayyor()?.oyla(true);
        // Oxirgi savolning o'zi alohida ketadi; xato xabarlari va yashirilgan parol tarixga kirmaydi
        const tarix = state.messages.slice(0, -1).filter((m) => m.text && !m.text.startsWith('⚠️') && !m.text.startsWith('•••'))
            .slice(-6).map((m) => ({ role: m.role, text: m.text.slice(0, 500) }));

        try {
            const res = await fetch('/api/ai/chat', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json', ...authHeaders() },
                body: JSON.stringify({
                    message: apiMessage,
                    admin_password_mode: state.adminPassword,
                    device_id: DEVICE_ID,
                    personaj: personaj === 'oddiy' ? '' : personaj,
                    tarix: state.adminPassword ? [] : tarix,
                    ovozli: !!gap,
                }),
            });

            let data = {};
            try {
                data = await res.json();
            } catch { /* bo'sh javob */ }

            if (typeof data.remaining === 'number') {
                updateQuotaUI({
                    limit: data.limit,
                    used: data.used,
                    remaining: data.remaining,
                    reset_at: data.reset_at,
                });
            }

            if (!!data.admin_password_required !== state.adminPassword) {
                setAdminMode(!!data.admin_password_required);
            }

            if (res.ok && data.ok) {
                boldi = true;
                addMessage('bot', data.reply || 'Javob bo\'sh keldi.');
                qizJavobi(data.reply || '', false, /\[(ANIME|ANILIST)_CARD:/.test(data.reply || ''));
                if (data.admin_ok) {
                    if (data.admin_token) localStorage.setItem('az_admin_token', data.admin_token);
                    setTimeout(() => { window.location.href = data.admin_url || '/admin'; }, 500);
                }
            } else {
                const errorText = data.error || 'Serverga ulanib bo\'lmadi.';
                addMessage('bot', `⚠️ ${errorText}`);
                qizJavobi('', true);
                if (res.status === 429) {
                    toast('Kunlik limit tugadi.', 'error');
                    loadQuota();
                }
            }
        } catch (err) {
            console.error('AI so\'rov xatosi:', err);
            addMessage('bot', '⚠️ Tarmoq xatosi. Iltimos, keyinroq qayta urinib ko\'ring.');
            qizJavobi('', true);
        } finally {
            removeTyping();
            qiz?.oyla(false);
            state.waiting = false;
            updateComposerState();
            scrollToBottom();
        }
        return boldi;
    }

    // ── Composer ──
    function autosize() {
        input.style.height = 'auto';
        input.style.height = Math.min(input.scrollHeight, 168) + 'px';
    }

    function setOption(name, btn) {
        state.options[name] = !state.options[name];
        btn.setAttribute('aria-pressed', String(state.options[name]));
        $('qoshimchaBtn').classList.toggle('bor', state.options.reasoning || state.options.research);
    }

    function appendToInput(text) {
        input.value = input.value ? input.value.replace(/\s+$/, '') + ' ' + text : text;
        if (input.value.length > MAX_INPUT) input.value = input.value.slice(0, MAX_INPUT);
        autosize();
        input.focus();
    }

    function initSpeech() {   // yozish maydoniga ovoz bilan matn kiritish
        const micBtn = $('micBtn');
        let tinglov = null;
        micBtn.addEventListener('click', async () => {
            if (tinglov) { tinglov.tugat(); return; }
            audioTayyor();
            ovozToxta();
            tinglov = { tugat() {}, bekor() {} };   // modul yuklanguncha ikkinchi bosish yangi tinglashni ochmaydi
            micBtn.classList.add('is-recording');
            micBtn.setAttribute('aria-pressed', 'true');
            toast('Gapiring...');
            try {
                const { tingla } = await tinglagich;
                tinglov = tingla({ audio });
                const matn = await tinglov.natija;
                if (matn) appendToInput(matn); else toast('Eshitmadim. Qayta urinib ko\'ring.');
            } catch (err) {
                toast(tinglashXatosi(err), 'error');
            } finally {
                tinglov = null;
                micBtn.classList.remove('is-recording');
                micBtn.setAttribute('aria-pressed', 'false');
            }
        });
        $('gapBtn').addEventListener('click', () => { tinglov?.bekor(); gapBosildi(); });
        $('gapYop').addEventListener('click', () => gapTugat());
        document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && gap && $('animeModal').hidden) gapTugat(); });
        document.addEventListener('visibilitychange', () => {   // sahifadan chiqilsa mikrofon o'chadi
            if (!document.hidden) return;
            tinglov?.bekor();
            if (gap?.tinglov) { gap.jim = 9; gap.tinglov.bekor(); }
        });
    }

    // ── UI hodisalari ──
    composer.addEventListener('submit', (event) => {
        event.preventDefault();
        submit();
    });

    input.addEventListener('input', autosize);
    input.addEventListener('keydown', (event) => {
        if (event.key === 'Enter' && !event.shiftKey && !event.isComposing) {
            event.preventDefault();
            submit();
        }
    });
    adminInput.addEventListener('keydown', (event) => {
        if (event.key === 'Enter' && !event.isComposing) {
            event.preventDefault();
            submit();
        }
    });

    $('qoshimchaBtn').addEventListener('click', (event) => {
        const ochiq = $('qoshimcha').hidden;
        $('qoshimcha').hidden = !ochiq;
        event.currentTarget.setAttribute('aria-expanded', String(ochiq));
    });
    $('reasoningBtn').addEventListener('click', (event) => setOption('reasoning', event.currentTarget));
    $('researchBtn').addEventListener('click', (event) => setOption('research', event.currentTarget));

    $('attachBtn').addEventListener('click', () => $('fileInput').click());
    $('fileInput').addEventListener('change', (event) => {
        const file = event.target.files?.[0];
        event.target.value = '';
        if (!file) return;
        if (file.size > 200 * 1024) {
            toast('Fayl juda katta (maks. 200 KB).', 'error');
            return;
        }
        const reader = new FileReader();
        reader.onload = () => {
            const content = String(reader.result || '').slice(0, 20000);
            appendToInput(`\n\n[Fayl: ${file.name}]\n${content}\n`);
            toast('Fayl matni qo\'shildi.', 'success');
        };
        reader.onerror = () => toast('Faylni o\'qib bo\'lmadi.', 'error');
        reader.readAsText(file);
    });

    $('linkBtn').addEventListener('click', () => {
        const url = window.prompt('Havolani kiriting (https://...):');
        if (!url) return;
        try {
            const parsed = new URL(url.trim());
            if (!['http:', 'https:'].includes(parsed.protocol)) throw new Error('bad');
            appendToInput(parsed.href);
        } catch {
            toast('Havola noto\'g\'ri.', 'error');
        }
    });

    $('quickPrompts').addEventListener('click', (event) => {
        const btn = event.target.closest('button');
        if (btn) submit(btn.dataset.prompt);
    });

    // Theme
    $('themeSunBtn').addEventListener('click', () => applyTheme('light'));
    $('themeMoonBtn').addEventListener('click', () => applyTheme('dark'));
    $('railThemeBtn').addEventListener('click', () => applyTheme(state.theme === 'dark' ? 'light' : 'dark'));

    // History
    const isMobile = () => window.matchMedia('(max-width: 1040px)').matches;
    function openHistoryDrawer() {
        if (!isMobile()) {
            historyList.scrollTop = 0;
            return;
        }
        historyPanel.classList.add('is-open');
        historyBackdrop.hidden = false;
        historyBackdrop.classList.add('is-open');
    }
    function closeHistoryDrawer() {
        historyPanel.classList.remove('is-open');
        historyBackdrop.classList.remove('is-open');
        historyBackdrop.hidden = true;
    }

    $('historyToggleBtn').addEventListener('click', openHistoryDrawer);
    $('railHistoryBtn').addEventListener('click', openHistoryDrawer);
    $('historyClose').addEventListener('click', closeHistoryDrawer);
    historyBackdrop.addEventListener('click', closeHistoryDrawer);

    $('newChatBtn').addEventListener('click', newChat);
    $('railNewChatBtn').addEventListener('click', newChat);

    historyList.addEventListener('click', (event) => {
        const del = event.target.closest('.history-item-del');
        if (del) {
            const item = del.closest('.history-item');
            if (item) deleteSession(item.dataset.id);
            return;
        }
        const item = event.target.closest('.history-item');
        if (item) switchSession(item.dataset.id);
    });

    historyList.addEventListener('keydown', (event) => {
        if (event.target.closest('.history-item-del')) return;
        const item = event.target.closest('.history-item');
        if (!item) return;
        if (event.key === 'Enter' || event.key === ' ') {
            event.preventDefault();
            switchSession(item.dataset.id);
        }
    });

    // Chat menyusi
    $('chatMenuBtn').addEventListener('click', (event) => {
        event.stopPropagation();
        const isHidden = chatMenu.hidden;
        chatMenu.hidden = !isHidden;
        $('chatMenuBtn').setAttribute('aria-expanded', String(isHidden));
    });

    chatMenu.addEventListener('click', (event) => {
        const btn = event.target.closest('button');
        if (!btn) return;
        chatMenu.hidden = true;
        $('chatMenuBtn').setAttribute('aria-expanded', 'false');
        if (btn.dataset.action === 'clear') clearCurrentChat();
        if (btn.dataset.action === 'delete-all') deleteAllSessions();
    });

    document.addEventListener('click', (event) => {
        if (!event.target.closest('.chat-menu-wrap')) {
            chatMenu.hidden = true;
            $('chatMenuBtn').setAttribute('aria-expanded', 'false');
        }
    });

    $('notifyBtn').addEventListener('click', () => toast('Hozircha yangi bildirishnomalar yo\'q.'));

    const animeModal = $('animeModal');
    if (animeModal) {
        animeModal.addEventListener('click', (event) => {
            if (event.target.closest('[data-modal-close]')) closeAnimeModal();
        });
        $('animeModalClose').addEventListener('click', closeAnimeModal);
    }
    document.addEventListener('keydown', (event) => {
        if (event.key === 'Escape' && animeModal && !animeModal.hidden) closeAnimeModal();
    });

    $('userAvatar').addEventListener('click', () => {
        const user = loadJSON('az_user', null);
        if (user) {
            window.location.href = '/admin';
        } else {
            toast('Profil uchun saytga kiring.');
        }
    });

    $('logoutBtn').addEventListener('click', async () => {
        try {
            await fetch('/api/auth/logout', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json', ...authHeaders() },
            });
        } catch { /* ignore */ }
        localStorage.removeItem('az_token');
        localStorage.removeItem('az_user');
        localStorage.removeItem('az_admin_token');
        toast('Hisobdan chiqdingiz.');
        setTimeout(() => window.location.reload(), 500);
    });

    window.addEventListener('resize', () => {
        if (!isMobile()) closeHistoryDrawer();
    });

    // ── Boshlash ──
    function init() {
        initTheme();
        initUser();
        loadSessions();

        const savedActive = localStorage.getItem(LS_ACTIVE);
        if (savedActive && sessionById(savedActive)) {
            state.activeId = savedActive;
            state.messages = loadMessages(savedActive);
        } else if (state.sessions.length) {
            state.activeId = state.sessions[0].id;
            state.messages = loadMessages(state.activeId);
            localStorage.setItem(LS_ACTIVE, state.activeId);
        } else {
            state.activeId = null;
            state.messages = [];
        }

        renderAll();
        const saqlangan = localStorage.getItem(LS_PERSONAJ);
        personajTanla(saqlangan || (navigator.connection && navigator.connection.saveData ? 'oddiy' : 'maktab'));
        $('suhbatdosh').addEventListener('click', (e) => {
            const b = e.target.closest('button');
            if (b && b.dataset.personaj !== personaj) personajTanla(b.dataset.personaj);
        });
        $('ovozBtn').addEventListener('click', () => {
            ovozYoniq = !ovozYoniq;
            localStorage.setItem(LS_OVOZ, ovozYoniq ? 'on' : 'off');
            if (ovozYoniq) audioTayyor(); else ovozToxta();
            ovozTugmasi();
        });
        input.addEventListener('input', () => qizTayyor()?.qara(-0.5, -0.6));   // yozayotganda yozuvga qaraydi
        renderHistory();
        loadQuota();
        loadRemoteSessions();
        loadCacheVersion();
        scheduleCacheCheck();
        autosize();
        initSpeech();
        input.focus();
    }

    init();
})();
