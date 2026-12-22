/* Yangi yil bezagi: chiroqlar shodasi, bezatilgan archalar, qor yog'adi, pastda to'planadi, Yumina qorbobo yasab buzadi, buldozer qorni kuraydi.
   Qorning har donasi alohida jism (PBD): og'irlik, to'qnashuv, ishqalanish. Buldozer oldidagi uyum shu hisobdan chiqadi. Kutubxonasiz. */
(function (dunyo) {
  const R = 3, YUZA = 2 * Math.sqrt(3) * R * R;   // dona radiusi va uyumda egallaydigan yuzasi (px, px²)
  const qis = (v, a, b) => v < a ? a : v > b ? b : v;

  // ── Fizika. y yuqoriga, yer y = 0 ──
  class Fizika {
    constructor(W, sigim) {
      this.W = W; this.sigim = sigim; this.n = 0; const F = () => new Float32Array(sigim);
      this.x = F(); this.y = F(); this.ox = F(); this.oy = F(); this.vx = F(); this.vy = F();
      this.C = 6; this.L = 60; this.ust = Math.ceil((W + 2 * this.L) / this.C) + 2; this.qat = 48;
      this.bosh = new Int32Array(this.ust * this.qat); this.keyin = new Int32Array(sigim); this.yuza = new Float32Array(this.ust);
    }
    qosh(x, y, vx = 0, vy = 0) { if (this.n >= this.sigim) return false; const i = this.n++; this.x[i] = x; this.y[i] = Math.max(y, R); this.vx[i] = vx; this.vy[i] = vy; return true; }
    ol(i) { const j = --this.n; for (const a of [this.x, this.y, this.ox, this.oy, this.vx, this.vy]) a[i] = a[j]; }
    ustun(x) { return qis(((x + this.L) / this.C) | 0, 0, this.ust - 1); }
    balandlik(x) { const k = this.ustun(x), Y = this.yuza; return (Y[Math.max(k - 1, 0)] + Y[k] + Y[Math.min(k + 1, this.ust - 1)]) / 3; }
    ortacha() { return this.n * YUZA / this.W; }
    // toplar: [{x,y,r}] qor to'plari; kurak: {x, oldin, h, yon} buldozer pichog'i (yon: 1 o'ngga, -1 chapga)
    qadam(dt, toplar, kurak) {
      const { x, y, ox, oy, vx, vy, C, L, ust, qat, bosh, keyin } = this, D = 2 * R, tez = 420;
      for (let i = 0; i < this.n; i++) {
        vy[i] -= 900 * dt; ox[i] = x[i]; oy[i] = y[i];
        x[i] += qis(vx[i], -tez, tez) * dt; y[i] += qis(vy[i], -tez, tez) * dt;
      }
      bosh.fill(-1);
      for (let i = 0; i < this.n; i++) { const k = this.ustun(x[i]) + ust * qis((y[i] / C) | 0, 0, qat - 1); keyin[i] = bosh[k]; bosh[k] = i; }
      for (let it = 0; it < 4; it++) {
        for (let r = 0; r < qat; r++) for (let c = 0; c < ust; c++) {
          for (let i = bosh[c + ust * r]; i >= 0; i = keyin[i]) {
            for (let q = 0; q < 5; q++) {   // o'zi, o'ng, yuqoridagi uchta: har juftlik bir marta
              const cc = c + (q === 0 ? 0 : q === 1 ? 1 : q - 3), rr = r + (q > 1 ? 1 : 0); if (cc < 0 || cc >= ust || rr >= qat) continue;
              for (let j = q ? bosh[cc + ust * rr] : keyin[i]; j >= 0; j = keyin[j]) {
                let dx = x[j] - x[i], dy = y[j] - y[i], d2 = dx * dx + dy * dy; if (d2 >= D * D) continue;
                if (d2 < 1e-6) { dx = .01 * ((i & 1) * 2 - 1); dy = .01; d2 = 2e-4; }
                const d = Math.sqrt(d2), p = D - d, nx = dx / d, ny = dy / d, s = qis(.5 + dy / (6 * R), .15, .85);   // ustdagisi ko'proq siljiydi: uyum cho'kmaydi
                x[i] -= nx * p * (1 - s); y[i] -= ny * p * (1 - s); x[j] += nx * p * s; y[j] += ny * p * s;
                const tx = -ny, ty = nx, sir = ((x[j] - ox[j]) - (x[i] - ox[i])) * tx + ((y[j] - oy[j]) - (y[i] - oy[i])) * ty, a = Math.abs(sir), f = a < .3 * p ? sir : sir * Math.min(.22 * p / a, 1);
                x[i] += tx * f * .5; y[i] += ty * f * .5; x[j] -= tx * f * .5; y[j] -= ty * f * .5;
              }
            }
          }
        }
        for (let i = 0; i < this.n; i++) {
          for (const t of toplar) { if (t.yurar) continue; const dx = x[i] - t.x, dy = y[i] - t.y, m = t.r + R * .6, d2 = dx * dx + dy * dy; if (d2 < m * m && d2 > .01) { const d = Math.sqrt(d2); x[i] = t.x + dx / d * m; y[i] = t.y + dy / d * m; } }
          if (kurak && y[i] < kurak.h) {   // pichoq: faqat oldidagi donalarni suradi, ortiga to'kilgani qoladi
            const egik = 7 * (1 - Math.sin(Math.PI * qis(y[i] / kurak.h, 0, 1))) , u = (x[i] - kurak.x) * kurak.yon, o = (ox[i] - kurak.oldin) * kurak.yon;
            if (u < R + egik && o > -R * 2) x[i] = kurak.x + kurak.yon * (R + egik);
          }
          if (y[i] < R) { const p = R - y[i]; y[i] = R; const s = x[i] - ox[i], a = Math.abs(s); x[i] -= a < .45 * p ? s : s * Math.min(.3 * p / a, 1); }
        }
      }
      this.yuza.fill(0);
      for (let i = this.n - 1; i >= 0; i--) {
        const dx = x[i] - ox[i], dy = y[i] - oy[i];
        if (dx * dx + dy * dy < .0025) { x[i] = ox[i]; y[i] = oy[i]; vx[i] = vy[i] = 0; } else { vx[i] = dx / dt * .985; vy[i] = dy / dt; }
        if (x[i] < -L || x[i] > this.W + L) { this.ol(i); continue; }
        if (Math.abs(vy[i]) < 60) { const k = this.ustun(x[i]); if (y[i] + R > this.yuza[k]) this.yuza[k] = y[i] + R; }
      }
    }
    // to'p ostidagi donalarni o'ziga yopishtiradi: to'p yuzasi yutgan qoriga teng o'sadi
    yut(t, eng) { for (let i = this.n - 1; i >= 0 && t.r < eng; i--) { const dx = this.x[i] - t.x, dy = this.y[i] - t.y, m = t.r + R * 1.5; if (dx * dx + dy * dy < m * m) { t.r = Math.min(eng, Math.sqrt(t.r * t.r + YUZA / Math.PI)); this.ol(i); } } }
    // to'p parchalanadi: yuzasicha qor donasiga aylanadi
    soch(t, kuch, yon) { const n = Math.round(Math.PI * t.r * t.r / YUZA); for (let i = 0; i < n; i++) { const a = i * 2.4, d = t.r * Math.sqrt((i + .5) / n); this.qosh(t.x + Math.cos(a) * d, t.y + Math.sin(a) * d, yon * kuch * (.35 + Math.random()) + Math.cos(a) * 60, kuch * (.2 + Math.random() * .9) + Math.sin(a) * 60); } }
  }
  dunyo.QorFizika = Fizika; if (typeof document === 'undefined') return;

  // ── Mavsum va o'chirish tugmasi ──
  const bugun = new Date(), kun = (bugun.getMonth() + 1) * 100 + bugun.getDate(); if (kun < 1215 && kun > 114) return;   // 15-dekabr – 14-yanvar
  const yengil = document.currentScript?.dataset.sahna === 'yengil';   // AI, hujjat va xato sahifalari: faqat chiroqlar va matn ortidagi siyrak qor
  const ildiz = document.documentElement, kam = matchMedia('(prefers-reduced-motion: reduce)'), tinch = () => kam.matches || ildiz.classList.contains('calm');
  let yoniq = localStorage.getItem('az_qor') ? localStorage.getItem('az_qor') === 'on' : !(navigator.connection && navigator.connection.saveData);
  const usl = document.createElement('style'); usl.textContent = `
    .qor-kanvas { position: fixed; pointer-events: none; z-index: 20; left: var(--rail, 0px); bottom: 0; width: calc(100% - var(--rail, 0px)); }
    html.qorli .main { padding-bottom: 64px; }   /* qor oxirgi havolalarni yopmasin */
    #qorChiroq { position: absolute; left: 0; top: 100%; width: 100%; height: 96px; pointer-events: none; }
    html.qorli #page-animes { padding-top: 34px; } html.qorli .page-header { margin-top: 24px; }
    html.qorli .cf::before { content: ''; position: absolute; z-index: 1; inset: 0 0 auto; height: 17px; border-radius: 10px 10px 0 0; pointer-events: none; background: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 200 17' preserveAspectRatio='none'%3E%3Cpath fill='%239fb0dc' d='M0 0h200v9c-5 5-13 6-20 3s-13-3-20 0-15 5-22 1-13-4-21-1-14 5-21 2-13-5-20-2-14 5-21 2-13-4-20-1-13 4-20 1-9-3-15-4z'/%3E%3Cpath fill='%23f3f7ff' d='M0 0h200v7c-5 5-13 6-20 3s-13-3-20 0-15 5-22 1-13-4-21-1-14 5-21 2-13-5-20-2-14 5-21 2-13-4-20-1-13 4-20 1-9-3-15-4z'/%3E%3C/svg%3E") 0 0 / 100% 100% no-repeat; }
    html.qorli .cf-badges { z-index: 2; top: 13px; }
    html.qorli .sidebar-head { position: relative; } html.qorli .sidebar-head::after { content: ''; position: absolute; left: 35px; top: 0; width: 34px; height: 29px; rotate: 16deg; pointer-events: none; background: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 34 29'%3E%3Cpath fill='%23d9485a' d='M4 21Q7 5 18 4q9 0 13 12l-4 2q-2-4-4-4 2 4 2 8z'/%3E%3Crect x='1' y='19' width='27' height='8' rx='4' fill='%23fff'/%3E%3Ccircle cx='30' cy='18' r='4' fill='%23fff'/%3E%3C/svg%3E") 0 0 / contain no-repeat; }
    #qorOsmon { height: 100%; } #qorYer { height: 230px; }
    #qorTugma { position: fixed; z-index: 25; right: 18px; bottom: 76px; width: 48px; height: 48px; display: grid; place-items: center; border: 1px solid var(--line, #2c3550); border-radius: 50%; background: var(--sheet, #1a2140); color: #dfe8ff; cursor: pointer; }
    #qorTugma:hover { background: var(--sariq, #ffc98f); color: #141226; } #qorTugma:focus-visible { outline: 3px solid #8fd3d6; outline-offset: 2px; } #qorTugma[aria-pressed=false] { color: #7d86a6; }
    #qorTugma svg { width: 24px; height: 24px; fill: none; stroke: currentColor; stroke-width: 1.8; stroke-linecap: round; }
    @media (max-width: 820px) { .qor-kanvas { bottom: calc(58px + env(safe-area-inset-bottom)); } #qorTugma { right: 10px; bottom: calc(126px + env(safe-area-inset-bottom)); width: 46px; height: 46px; } }
    .qor-yengil #qorOsmon { left: 0; bottom: 0; width: 100%; z-index: -1; } .qor-yengil #qorYer { display: none; } .qor-yengil #qorTugma { bottom: calc(18px + env(safe-area-inset-bottom)); }
    .qor-yengil body > #qorChiroq { position: fixed; top: 0; z-index: 3; } .qor-yengil[data-kod] #qorOsmon { z-index: 2; }
    .qor-yengil body, .qor-yengil .chat-panel { isolation: isolate; } .qor-yengil .chat-panel #qorOsmon { position: absolute; height: 100%; }   /* qor fon ustida, matn ortida */
    .qor-yengil .hujjat-parda #qorChiroq { transition: opacity .35s; } .qor-past .hujjat-parda #qorChiroq { opacity: 0; }   /* o'qiyotganda chiroqlar chekinadi */
    .qor-yengil .topbar { position: relative; z-index: 6; } .qor-yengil .top-actions #qorTugma { position: static; width: 42px; height: 42px; border-radius: 12px; } html[data-theme=light] #qorTugma { background: #fff; color: #2c5877; }
    @media print { .qor-kanvas, #qorTugma { display: none; } }`;
  document.head.append(usl); ildiz.classList.toggle('qor-yengil', yengil);
  const kanvas = id => { const c = document.createElement('canvas'); c.id = id; c.className = 'qor-kanvas'; c.setAttribute('aria-hidden', 'true'); document.body.append(c); return c; };
  const osmon = kanvas('qorOsmon'), yer = kanvas('qorYer'), go = osmon.getContext('2d'), g = yer.getContext('2d');
  if (yengil) document.querySelector('.chat-panel')?.append(osmon);
  const tugma = document.createElement('button'); tugma.id = 'qorTugma'; tugma.type = 'button'; tugma.setAttribute('aria-label', 'Yangi yil bezagi'); tugma.title = 'Yangi yil bezagi';
  tugma.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 2v20M3.3 7l17.4 10M20.7 7 3.3 17M9.5 3.5 12 6l2.5-2.5M9.5 20.5 12 18l2.5 2.5M3 10.4l3.4-.9L5.5 6M21 13.6l-3.4.9.9 3.5M21 10.4l-3.4-.9.9-3.5M3 13.6l3.400.9-.9 3.5"/></svg>'; (yengil && document.querySelector('.top-actions') || document.body).append(tugma);

  // ── Chiroqlar shodasi: arqon (Verlet), har chiroq unga osilgan mayatnik. Sahifa surilsa tortilib qoladi ──
  const RANG = ['#ffc98f', '#f08a7d', '#8fd3d6', '#ffe38a'], nurlar = RANG.map(r => { const c = document.createElement('canvas'); c.width = c.height = 64; const q = c.getContext('2d'), k = q.createRadialGradient(32, 32, 0, 32, 32, 32); k.addColorStop(0, r + 'cc'); k.addColorStop(.3, r + '55'); k.addColorStop(1, r + '00'); q.fillStyle = k; q.fillRect(0, 0, 64, 64); return c; });
  const yonish = (i, t) => tinch() ? 1 : .35 + .65 * Math.pow(.5 + .5 * Math.sin(t * 2.1 + i * 2.4), 1.5);   // sekin so'nib yonadi, miltillab ko'zni charchatmaydi
  const panel = document.querySelector('.topbar, .hujjat-parda') || (yengil && document.body), chiroq = document.createElement('canvas'); chiroq.id = 'qorChiroq'; chiroq.setAttribute('aria-hidden', 'true'); if (panel) panel.append(chiroq);
  const gc = chiroq.getContext('2d'); let CW = 0, tugun = [], osma = [], tarang = 0, oldSc = scrollY;
  function ilish() {
    const w = chiroq.clientWidth; if (!w || w === CW) return; CW = w; const d = Math.min(devicePixelRatio || 1, 2); chiroq.width = w * d; chiroq.height = 96 * d; gc.setTransform(d, 0, 0, d, 0, 0);
    const qism = Math.max(2, Math.round(w / 230)), n = 10, q = w / qism / n; tugun = []; osma = [];
    for (let i = 0; i <= qism * n; i++) { const x = i * q; tugun.push({ x, y: 2, ox: x, oy: 2, mix: i % n === 0, q }); if (i % 2 === 1) osma.push({ i, x, y: 14, ox: x, oy: 14, r: osma.length % 4 }); }
    for (let i = 0; i < 200; i++) arqon(1 / 60);
  }
  function arqon(dt) {
    const nishon = scrollY > 90 || yengil && panel.matches('.topbar') ? 1 : 0; tarang += (nishon - tarang) * Math.min(1, dt * 3.5); const cho = 1.055 - .052 * tarang, g_ = 900 * dt * dt;
    for (const t of tugun) if (!t.mix) { const vx = (t.x - t.ox) * .985, vy = (t.y - t.oy) * .985; t.ox = t.x; t.oy = t.y; t.x += vx; t.y += vy + g_; }
    for (const o of osma) { const vx = (o.x - o.ox) * .982, vy = (o.y - o.oy) * .982; o.ox = o.x; o.oy = o.y; o.x += vx; o.y += vy + g_; }
    for (let k = 0; k < 14; k++) {
      for (let i = 1; i < tugun.length; i++) { const a = tugun[i - 1], b = tugun[i], dx = b.x - a.x, dy = b.y - a.y, l = Math.hypot(dx, dy) || 1, f = (l - b.q * cho) / l / ((a.mix ? 0 : 1) + (b.mix ? 0 : 1) || 1); if (!a.mix) { a.x += dx * f; a.y += dy * f; } if (!b.mix) { b.x -= dx * f; b.y -= dy * f; } }
    }
    for (const o of osma) { const a = tugun[o.i], L = 11 - 3 * tarang, dx = o.x - a.x, dy = o.y - a.y, l = Math.hypot(dx, dy) || 1; o.x = a.x + dx / l * L; o.y = a.y + dy / l * L; }
  }
  const turt = (x, y, kx, ky, r) => { for (const o of osma) { const d = Math.hypot(o.x - x, o.y - y); if (d < r) { const k = 1 - d / r, t = tugun[o.i]; o.ox -= kx * k; o.oy -= ky * k; if (!t.mix) { t.ox -= kx * k * .4; t.oy -= ky * k * .4; } } } };
  function chiroqChiz(t) {
    gc.clearRect(0, 0, CW, 96); gc.strokeStyle = '#3d5a55'; gc.lineWidth = 2; gc.lineJoin = 'round'; gc.beginPath(); tugun.forEach((p, i) => i ? gc.lineTo(p.x, p.y) : gc.moveTo(p.x, p.y)); gc.stroke();
    osma.forEach((o, i) => {
      const a = tugun[o.i], y = yonish(i, t), u = Math.atan2(o.x - a.x, o.y - a.y), s = 1 - .2 * tarang; gc.globalCompositeOperation = 'lighter'; gc.globalAlpha = y * .9; const R_ = 25 * s; gc.drawImage(nurlar[o.r], o.x - R_, o.y - R_, 2 * R_, 2 * R_); gc.globalCompositeOperation = 'source-over'; gc.globalAlpha = 1;
      gc.save(); gc.translate(a.x, a.y); gc.rotate(-u); gc.scale(s, s); gc.fillStyle = '#2c4541'; gc.fillRect(-2.5, 0, 5, 5.5); gc.fillStyle = RANG[o.r]; gc.globalAlpha = .55 + .45 * y; gc.beginPath(); gc.moveTo(-3, 5); gc.bezierCurveTo(-7, 11, -4, 17, 0, 19); gc.bezierCurveTo(4, 17, 7, 11, 3, 5); gc.fill(); gc.globalAlpha = .75; gc.fillStyle = '#fff'; gc.beginPath(); gc.ellipse(-1.7, 10, 1.1, 2.7, .2, 0, 7); gc.fill(); gc.restore();
    });
  }
  addEventListener('pointermove', e => { if (!yoniq || tinch() || !CW) return; const q = chiroq.getBoundingClientRect(), y = e.clientY - q.top; if (y > -20 && y < 90) turt(e.clientX - q.left, y, qis(e.movementX, -14, 14) * .16, qis(e.movementY, -14, 14) * .1, 55); }, { passive: true });
  addEventListener('scroll', () => { ildiz.classList.toggle('qor-past', scrollY > 90); const d = qis(scrollY - oldSc, -60, 60); oldSc = scrollY; if (yoniq && !tinch()) for (const o of osma) { o.oy += d * .03; o.ox += d * .02 * Math.sin(o.i * 1.7); } }, { passive: true });

  // ── Archa: bir marta chiziladi, ustidagi chiroqlar jonli. Asl o'lcham 150 x 200, tubi (75, 196) ──
  const archaRasm = (() => {
    const c = document.createElement('canvas'), k = 2; c.width = 150 * k; c.height = 200 * k; const q = c.getContext('2d'); q.scale(k, k); q.translate(75, 196); q.lineJoin = 'round';
    q.fillStyle = '#5d3b2e'; q.fillRect(-8, -26, 16, 28); q.fillStyle = '#7a5040'; q.fillRect(-8, -26, 5, 28);
    const Q = [[64, -20, -78], [54, -52, -106], [43, -84, -132], [31, -114, -156], [19, -140, -180]];   // [yarim eni, tubi, uchi]
    for (const [w, b, t] of Q) {
      const n = 6, etak = (dy) => { for (let i = 0; i < n; i++) { const x0 = w - 2 * w * i / n, x1 = w - 2 * w * (i + 1) / n, e = v => 7 * (1 - (v / w) ** 2); q.quadraticCurveTo((x0 + x1) / 2 + 2, b + 9 + e((x0 + x1) / 2) + dy, x1, b + e(x1) + dy); } };
      const l = q.createLinearGradient(-w, t, w, b); l.addColorStop(0, '#4aa283'); l.addColorStop(.45, '#26705f'); l.addColorStop(1, '#123f45'); q.fillStyle = l; q.beginPath(); q.moveTo(0, t); q.quadraticCurveTo(w * .38, b - 16, w, b); etak(0); q.quadraticCurveTo(-w * .38, b - 16, 0, t); q.fill();
      q.save(); q.clip(); q.fillStyle = '#0d323b66'; q.beginPath(); q.moveTo(0, t); q.quadraticCurveTo(w * .1, b - 12, w * .15, b + 14); q.lineTo(w + 8, b + 14); q.lineTo(w, b); q.quadraticCurveTo(w * .38, b - 16, 0, t); q.fill(); q.restore();
      q.fillStyle = '#c3d1f1'; for (const s of [-1, 1]) { q.beginPath(); q.moveTo(s * w, b + 1); q.quadraticCurveTo(s * w * .62, b - 13, s * w * .34, b - 24); q.quadraticCurveTo(s * w * .5, b - 5, s * w * .62, b - 3); q.quadraticCurveTo(s * w * .75, b + 6, s * w, b + 1); q.fill(); }
      q.fillStyle = '#f7faff'; for (const s of [-1, 1]) { q.beginPath(); q.moveTo(s * w, b); q.quadraticCurveTo(s * w * .62, b - 14, s * w * .32, b - 26); q.quadraticCurveTo(s * w * .5, b - 8, s * w * .64, b - 6); q.quadraticCurveTo(s * w * .78, b + 3, s * w, b); q.fill(); }
    }
    q.lineCap = 'round'; for (const [y, w] of [[-30, 50], [-62, 41], [-93, 31], [-121, 21]]) { q.strokeStyle = '#c98f3c'; q.lineWidth = 3; q.beginPath(); q.moveTo(-w, y - 7); q.quadraticCurveTo(-w * .1, y + 13, w, y - 9); q.stroke(); q.strokeStyle = '#ffe38a'; q.lineWidth = 1.4; q.stroke(); }
    [[-34, -14, 0], [8, -12, 1], [40, -20, 2], [-20, -42, 3], [27, -46, 0], [-31, -66, 2], [6, -70, 1], [-13, -98, 0], [18, -96, 3], [2, -126, 2]].forEach(([x, y, r]) => { const z = 5.6, l = q.createRadialGradient(x - 2, y - 2, .5, x, y, z); l.addColorStop(0, '#fff'); l.addColorStop(.35, RANG[r]); l.addColorStop(1, ['#c97f3a', '#a8443f', '#3f8f98', '#c79a34'][r]); q.fillStyle = '#d9b25e'; q.fillRect(x - 1.5, y - z - 2, 3, 3); q.fillStyle = l; q.beginPath(); q.arc(x, y, z, 0, 7); q.fill(); });
    q.translate(0, -181); q.fillStyle = '#ffd76a'; q.strokeStyle = '#e09a2f'; q.lineWidth = 1.5; q.beginPath(); for (let i = 0; i < 10; i++) { const a = i * Math.PI / 5 - Math.PI / 2, r = i % 2 ? 5 : 11.5; q.lineTo(Math.cos(a) * r, Math.sin(a) * r); } q.closePath(); q.fill(); q.stroke(); return c;
  })();
  const ARCHIROQ = [[-46, -29], [-22, -23], [2, -21], [26, -25], [46, -35], [-36, -60], [-10, -54], [16, -55], [36, -66], [-26, -91], [0, -85], [24, -96], [-16, -121], [6, -117], [17, -126]];
  const sovga = (x, w, h, r, t) => { g.fillStyle = r; g.fillRect(x, -h, w, h); g.fillStyle = '#0f142426'; g.fillRect(x + w * .72, -h, w * .28, h); g.fillStyle = r; g.fillRect(x - 2, -h - 5, w + 4, 6); g.fillStyle = t; g.fillRect(x + w / 2 - 2.5, -h - 5, 5, h + 5); g.beginPath(); g.ellipse(x + w / 2 - 5, -h - 9, 5.5, 3.3, .5, 0, 7); g.ellipse(x + w / 2 + 5, -h - 9, 5.5, 3.3, -.5, 0, 7); g.fill(); };
  function archa(x, o, yer_, j) {
    g.save(); g.translate(x, BY - yer_); g.scale(o, o); g.drawImage(archaRasm, -75, -196, 150, 200);
    sovga(38, 24, 20, '#f08a7d', '#fff3d6'); sovga(-68, 27, 25, '#4f7fb0', '#ffe38a'); sovga(-44, 19, 15, '#8fd3d6', '#d9485a');
    g.globalCompositeOperation = 'lighter'; ARCHIROQ.forEach(([a, b], i) => { const y = yonish(i + j * 5, soat), r = 12; g.globalAlpha = y; g.drawImage(nurlar[i % 4], a - r, b - r, 2 * r, 2 * r); }); g.globalAlpha = .55 + .35 * yonish(j, soat * .6); g.drawImage(nurlar[3], -34, -215, 68, 68); g.globalCompositeOperation = 'source-over';
    g.globalAlpha = 1; ARCHIROQ.forEach(([a, b], i) => { g.fillStyle = yonish(i + j * 5, soat) > .6 ? '#fffaf0' : RANG[i % 4]; g.beginPath(); g.arc(a, b, 1.9, 0, 7); g.fill(); }); g.restore();
  }

  // ── Sahna holati ──
  const BY = 230, KL = { yur: [0, 10], dumala: [1, 10], qoy: [2, 12], sakra: [3, 12], tep: [4, 10], otish: [5, 14], salom: [6, 8], turish: [7, 10] };
  let W = 0, OH = 0, m = 1, F, parcha = [], toplar = [], bezak = null, uchar = [], doz = null, hikoya, kut = null, soat = 0, rasm = null, bola;
  const Y = { x: -60, yon: 1, kl: 'yur', t: 0, fps: 9, sak: 0, y: 0 };
  function dona(d) { const c = document.createElement('canvas'); c.width = c.height = 24; const q = c.getContext('2d'), k = q.createRadialGradient(12, 12, 3, 12, 12, 12); k.addColorStop(0, d); k.addColorStop(.62, d); k.addColorStop(1, d + '00'); q.fillStyle = k; q.fillRect(0, 0, 24, 24); return c; }
  const tun = g.createLinearGradient(0, 40, 0, BY); tun.addColorStop(0, '#0f142400'); tun.addColorStop(1, '#0f142480');   // posterlar ustida sahna ajralib tursin
  const OQ = dona('#f3f7ff'), SOYA = dona('#9fb0dc');
  function olcham() {
    const w = osmon.clientWidth, h = osmon.clientHeight; if (!w || (w === W && h === OH)) return; const yangi = w !== W; W = w; OH = h; m = W < 700 ? .86 : 1;
    const d = Math.min(devicePixelRatio || 1, 2); yer.width = W * d; yer.height = BY * d; g.setTransform(d, 0, 0, d, 0, 0); osmon.width = W; osmon.height = OH;
    const n = qis(W * OH / (yengil ? 22000 : 13000), 18, 110) | 0; parcha = Array.from({ length: n }, () => zarra(Math.random() * OH)); if (yangi) boshla();
  }
  const zarra = y => { const z = .4 + Math.random() * .6; return { x: Math.random() * W, y, z, f: Math.random() * 7, v: 34 + 62 * z }; };
  function boshla() {
    if (yengil) return;
    F = new Fizika(W, qis(W * 1.05, 380, 1500) | 0); toplar = []; bezak = doz = null; uchar = []; Y.x = -60 * m; Y.yon = 1; Y.sak = 0;
    const n = W * .42 | 0; for (let i = 0; i < n; i++) F.qosh(Math.random() * (W + 60) - 30, 4 + Math.random() * 26); for (let i = 0; i < 90; i++) F.qadam(1 / 60, [], null);
    hikoya = qissa(); kut = null;
  }

  // ── Hikoya: har "yield" bajarilguncha har qadamda chaqiriladi ──
  const kl = (nom, fps) => { if (Y.kl !== nom || !['yur', 'dumala', 'turish', 'salom'].includes(nom)) Y.t = 0; Y.kl = nom; Y.fps = fps; };
  const vaqt = s => { let t = 0; return dt => (t += dt) >= s; };
  const yurish = (x, tez = 1) => { kl('yur', 9 * tez); return dt => { const q = x - Y.x, s = 98 * m * tez * dt; if (Math.abs(q) <= s) { Y.x = x; return true; } Y.yon = Math.sign(q); Y.x += Y.yon * s; }; };
  const oyna = (nom, fps, har) => { kl(nom, fps); const n = KL[nom][1]; return () => { const p = Y.t / n; if (har) har(p); return p >= 1; }; };
  const sakrash = () => oyna('sakra', 13, p => { Y.sak = p > .28 && p < .64 ? Math.sin((p - .28) / .36 * Math.PI) * 34 * m : 0; });
  function* dumalat(eng, X) {   // kaftida kichik to'p, keyin qorda dumalab o'sadi; X: to'pning oxirgi joyi
    Y.yon = X > Y.x ? 1 : -1; const t = { x: Y.x + Y.yon * 26 * m, y: 5, r: 4, a: 0, yurar: true }; toplar.push(t); kl('qoy', 0); let v = 0;
    yield dt => { v += dt; Y.t = 1 + Math.sin(v * 9); t.r = Math.min(10 * m, t.r + 7 * dt); t.y = t.r; return v > 1; };
    kl('dumala', 7);
    yield dt => {
      const s = Math.min(66 * m * dt, Math.abs(X - t.x)); t.x += Y.yon * s; F.yut(t, eng); t.a += Y.yon * s / t.r; t.y = t.r * .97; Y.x = t.x - Y.yon * (t.r + 21 * m);
      if (Math.abs(X - t.x) > 1) return false; t.r = Math.min(eng, t.r + 14 * dt); return t.r >= eng;   // qor yetmasa, joyida pishitib to'ldiradi
    };
    return t;
  }
  function* yasa() {
    const r1 = 25 * m, r2 = 18.5 * m, r3 = 13 * m, X = W * (W < 700 ? .68 : .42 + Math.random() * .25) | 0, narida = Math.min(W * .5, 330) | 0;
    yield yurish(Math.max(24, X - narida)); const a = yield* dumalat(r1, X); a.yurar = false; yield vaqt(.3);
    for (const [r, ost] of [[r2, r1], [r3, r2]]) {
      yield yurish(Math.max(24, X - narida * .85)); const t = yield* dumalat(r, X - r1 - r - 3); const x0 = t.x, y0 = t.y, y1 = r === r2 ? r1 * 1.94 + r2 * .82 : r1 * 1.94 + r2 * 1.7 + r3 * .8;
      yield oyna('qoy', 11, p => { const q = qis((p - .2) / .38, 0, 1), s = q * q * (3 - 2 * q); t.x = x0 + (X - x0) * s; t.y = y0 + (y1 - y0) * s + Math.sin(s * Math.PI) * 20 * m; t.a *= .9; }); t.x = X; t.y = y1; t.yurar = false; t.a = 0;
    }
    yield yurish(X - r1 - 24 * m); Y.yon = 1; bezak = { x: X, o: 0 }; yield oyna('qoy', 11, p => { if (p > .5) bezak.o = Math.min(1, (p - .5) * 3); }); bezak.o = 1;
  }
  const buz = yon => {
    for (const t of toplar) F.soch(t, 190, yon);
    if (bezak) uchar.push({ x: bezak.x, y: toplar[2] ? toplar[2].y + 14 * m : 60, vx: yon * 95, vy: 250, a: 0, va: yon * 7, tur: 'shlyapa', um: 5 }, { x: bezak.x + 8, y: 80 * m, vx: yon * 150, vy: 150, a: 0, va: yon * 11, tur: 'sabzi', um: 5 });
    toplar = []; bezak = null;
  };
  function* otish() {   // atrofidagi haqiqiy donalarni hovuchlab otadi
    yield oyna('otish', 12, p => { if (p > .52 && !Y.otdi) { Y.otdi = true; let n = 0; for (let i = 0; i < F.n && n < 46; i++) if (Math.abs(F.x[i] - Y.x - Y.yon * 16) < 34 * m) { n++; F.x[i] = Y.x + Y.yon * (10 + Math.random() * 16); F.y[i] = 80 * m + Math.random() * 26; F.vx[i] = Y.yon * 40 + (Math.random() - .5) * 200; F.vy[i] = 190 + Math.random() * 200; } } }); Y.otdi = false;
  }
  function* oyin() { yield yurish(W * (.15 + Math.random() * .7), 1.25); yield* otish(); yield sakrash(); if (Math.random() < .5) yield* otish(); yield sakrash(); }
  function* qissa() {
    yield yurish(Math.min(W * .3, 260)); kl('salom', 10); Y.yon = 1; yield vaqt(2.2);
    for (; ;) {
      yield* yasa(); yield sakrash(); yield sakrash(); kl('turish', 6); yield vaqt(2.5); kl('salom', 10); yield vaqt(1.8);
      const X = bezak.x; yield yurish(X - 118 * m); Y.yon = 1; yield* otish();
      yield yurish(X - 44 * m, 1.5); let tegdi = false; yield oyna('tep', 12, p => { if (p > .5 && !tegdi) { tegdi = true; buz(1); } }); yield sakrash(); yield sakrash(); yield* oyin();
      if (F.ortacha() > 7) { doz = yangiDoz(); kl('salom', 10); Y.yon = 1; yield vaqt(2.5); while (doz) { yield* oyin(); if (doz) { kl('salom', 10); yield vaqt(2); } } }
      kl('turish', 6); yield () => F.ortacha() > 5;   // yangi qor yog'ishini kutadi
    }
  }
  const yangiDoz = () => { const yon = Math.random() < .5 ? 1 : -1; return { yon, x: yon > 0 ? -40 : W + 40, oldin: 0, h: 60 * m, t: 0 }; };

  function qadam(dt) {
    soat += dt; Y.t += Y.fps * dt; if (!kut) kut = hikoya.next().value; if (kut && kut(dt)) kut = null;
    let k = null; if (doz) {
      doz.oldin = doz.x; const uyum = F.balandlik(doz.x + doz.yon * 14); doz.x += doz.yon * (54 - Math.min(uyum, 60) * .3) * m * dt; doz.t += dt; k = doz;   // uyum og'irlashsa sekinlashadi
      if ((doz.yon > 0 && doz.x > W + 150 * m) || (doz.yon < 0 && doz.x < -150 * m)) doz = null;
    }
    F.qadam(dt, toplar, k);
    const yy = F.balandlik(Y.x) * .55; Y.y += (yy - Y.y) * Math.min(1, dt * 8);
    for (const u of uchar) { u.um -= dt; u.vy -= 700 * dt; u.x += u.vx * dt; u.y += u.vy * dt; const t = F.balandlik(u.x) + 4; if (u.y < t) { u.y = t; u.vy = Math.abs(u.vy) > 60 ? -u.vy * .35 : 0; u.vx *= .7; u.va *= .5; } u.a += u.va * dt; } uchar = uchar.filter(u => u.um > 0);
  }

  // ── Chizish ──
  const doira = (x, y, r) => { g.beginPath(); g.arc(x, y, r, 0, 7); };
  function top(t) {
    const y = BY - t.y, k = g.createRadialGradient(t.x - t.r * .35, y - t.r * .4, t.r * .2, t.x, y, t.r); k.addColorStop(0, '#fff'); k.addColorStop(.7, '#e6edfd'); k.addColorStop(1, '#b3c1e6'); g.fillStyle = k; doira(t.x, y, t.r); g.fill();
    if (t.r < 6) return; g.strokeStyle = '#a9b8de88'; g.lineWidth = 1.5; for (let i = 0; i < 3; i++) { g.beginPath(); g.arc(t.x, y, t.r * (.35 + i * .2), t.a + i * 2, t.a + i * 2 + 1.1); g.stroke(); }
  }
  function shlyapa(o) { g.fillStyle = '#23263c'; g.beginPath(); g.roundRect(-13 * m, -3 * m, 26 * m, 5 * m, 2); g.roundRect(-8.5 * m, -17 * m * o, 17 * m, 16 * m * o, 2.5); g.fill(); g.fillStyle = '#f08a7d'; g.fillRect(-8.5 * m, -6.5 * m, 17 * m, 3.5 * m); }
  function sabzi() { g.fillStyle = '#ff9a4d'; g.beginPath(); g.moveTo(0, -3 * m); g.lineTo(15 * m, .5); g.lineTo(0, 3 * m); g.closePath(); g.fill(); }
  function yuz() {
    if (!bezak || toplar.length < 3) return; const [a, b, c] = toplar, o = bezak.o; g.globalAlpha = o; g.fillStyle = '#23263c';
    for (const s of [-1, 1]) { doira(c.x + s * 4.5 * m + 1, BY - c.y - 3 * m, 1.9 * m); g.fill(); } for (const s of [-6, 2, 9]) { doira(b.x + 1, BY - b.y + (s - 3) * m, 1.7 * m); g.fill(); }
    g.strokeStyle = '#23263c'; g.lineWidth = 1.4; g.beginPath(); g.arc(c.x + 1, BY - c.y + 2 * m, 5 * m, .5, 2.5); g.stroke(); g.strokeStyle = '#7a5448'; g.lineWidth = 2.5 * m; g.lineCap = 'round';
    for (const s of [-1, 1]) { const x = b.x + s * b.r * .85, y = BY - b.y - 3 * m; g.beginPath(); g.moveTo(x, y); g.lineTo(x + s * 20 * m, y - 12 * m); g.moveTo(x + s * 13 * m, y - 8 * m); g.lineTo(x + s * 15 * m, y - 17 * m); g.stroke(); }
    g.fillStyle = '#8e2f45'; g.beginPath(); g.roundRect(c.x - 12 * m, BY - c.y + c.r * .72, 24 * m, 6 * m, 3); g.roundRect(c.x + 4 * m, BY - c.y + c.r * .8, 6 * m, 19 * m, 2); g.fill();
    g.save(); g.translate(c.x + 2 * m, BY - c.y); g.scale(o, 1); sabzi(); g.restore(); g.save(); g.translate(c.x, BY - c.y - c.r * .82); g.rotate(-.12); shlyapa(o); g.restore(); g.globalAlpha = 1;
  }
  function buldozer(d) {   // x = pichoq yuzi; yon -1 bo'lsa ko'zgu
    const t = Math.sin(d.t * 38) * .5; g.save(); g.translate(d.x, BY); g.scale(d.yon * m * 1.2, m * 1.2); g.lineJoin = 'round';
    g.fillStyle = '#2a2d42'; g.beginPath(); g.roundRect(-118, -25, 92, 25, 12.5); g.fill(); g.fillStyle = '#50557a'; for (const [x, r] of [[-105, 8], [-85, 6], [-67, 6], [-39, 8]]) { doira(x, -12.5, r); g.fill(); }
    g.strokeStyle = '#6b7198'; g.lineWidth = 3; g.setLineDash([5, 5]); g.lineDashOffset = d.t * 54; g.beginPath(); g.roundRect(-116.5, -23.5, 89, 22, 11); g.stroke(); g.setLineDash([]);
    g.translate(0, t); g.fillStyle = '#f5a83c'; g.beginPath(); g.roundRect(-112, -46, 88, 23, 5); g.fill(); g.fillStyle = '#ffc46b'; g.beginPath(); g.roundRect(-66, -58, 42, 16, [4, 9, 2, 2]); g.fill();
    g.fillStyle = '#d98a22'; for (let i = 0; i < 4; i++) g.fillRect(-58 + i * 7, -53, 3, 12);
    g.fillStyle = '#f5a83c'; g.beginPath(); g.roundRect(-108, -88, 44, 46, 6); g.fill(); g.fillStyle = '#bfe6f2'; g.beginPath(); g.roundRect(-102, -82, 32, 22, 3); g.fill(); g.fillStyle = '#ffffff99'; g.beginPath(); g.moveTo(-96, -61); g.lineTo(-88, -81); g.lineTo(-82, -81); g.lineTo(-90, -61); g.fill();
    g.fillStyle = Math.sin(d.t * 9) > 0 ? '#ff6b57' : '#a63c30'; g.beginPath(); g.roundRect(-91, -95, 11, 7, 3); g.fill(); g.fillStyle = '#2a2d42'; g.fillRect(-46, -74, 5, 17);
    g.fillStyle = '#cfd6ea'; for (let i = 0; i < 3; i++) { const q = (d.t * .9 + i / 3) % 1; g.globalAlpha = .4 * (1 - q); doira(-44 - q * 22, -78 - q * 26, 3 + q * 7); g.fill(); } g.globalAlpha = 1;
    g.fillStyle = '#fff3c4'; doira(-25, -50, 3.5); g.fill(); g.strokeStyle = '#d98a22'; g.lineWidth = 6; g.beginPath(); g.moveTo(-62, -20); g.lineTo(-9, -17); g.stroke(); g.lineWidth = 3.5; g.strokeStyle = '#9aa2c4'; g.beginPath(); g.moveTo(-34, -40); g.lineTo(-7, -30); g.stroke();
    g.translate(0, -t); g.fillStyle = '#c4cbe2'; g.beginPath(); g.moveTo(7, -50); g.quadraticCurveTo(-8, -25, 7, 0); g.lineTo(0, 0); g.quadraticCurveTo(-16, -25, 0, -50); g.closePath(); g.fill(); g.fillStyle = '#f5a83c'; g.fillRect(-1, -4, 9, 4); g.restore();
  }
  function chiz() {
    g.clearRect(0, 0, W, BY); g.fillStyle = tun; g.fillRect(0, 0, W, BY); if (W < 700) archa(58, .78, 2, 0); else { archa(96, 1.02, 3, 0); archa(W - 178, .84, 3, 1); if (W > 1050) archa(202, .66, 5, 2); }
    toplar.forEach(top); yuz();
    if (rasm) { const [s, n] = KL[Y.kl], k = Y.kl === 'yur' || Y.kl === 'dumala' || Y.kl === 'salom' || Y.kl === 'turish' ? Math.floor(Y.t) % n : Math.min(n - 1, Math.max(0, Math.floor(Y.t))), h = 156 * m, w = h * 256 / 288; g.save(); g.translate(Y.x, BY - Y.y - Y.sak); g.scale(Y.yon, 1); g.drawImage(rasm, k * 256, s * 288, 256, 288, -w / 2, -h * 278 / 288, w, h); g.restore(); }
    if (doz) buldozer(doz);
    for (const u of uchar) { g.save(); g.globalAlpha = Math.min(1, u.um); g.translate(u.x, BY - u.y); g.rotate(-u.a); u.tur === 'sabzi' ? sabzi() : shlyapa(1); g.restore(); }
    const { x, y, n } = F, r = R * 2.1; for (let i = 0; i < n; i++) g.drawImage(SOYA, x[i] - r, BY - y[i] - r + 1.5, 2 * r, 2 * r); for (let i = 0; i < n; i++) g.drawImage(OQ, x[i] - r * .9, BY - y[i] - r * .9 - .8, 1.8 * r, 1.8 * r);
  }
  function yogish(dt) {
    go.clearRect(0, 0, W, OH); go.fillStyle = ildiz.dataset.theme === 'light' ? '#8ea3cf' : '#f3f7ff'; const shamol = Math.sin(soat * .23) * 14;
    for (const p of parcha) {
      p.y += p.v * dt; p.x += (shamol + Math.sin(soat * 1.3 + p.f) * 13) * p.z * dt; const r = .9 + p.z * 1.9;
      if (yengil) { if (p.y > OH + 4) Object.assign(p, zarra(-8)); }
      else if (p.y > OH - F.balandlik(p.x) - 3) { F.qosh(p.x, OH - p.y + 3, 0, -60); F.qosh(p.x + 4, OH - p.y + 8, 0, -60); Object.assign(p, zarra(-8)); }
      go.globalAlpha = .35 + p.z * .55; go.beginPath(); go.arc(p.x, p.y, r, 0, 7); go.fill();
    } go.globalAlpha = 1;
  }

  // ── Yurgizish: bitta kadrda ko'pi bilan ikki fizika qadami; sekin qurilmada dona kamayadi ──
  let id = 0, oxir = 0, jam = 0, ish = 0, son = 0; const oynaOchiq = () => document.getElementById('modalBg')?.classList.contains('open');
  function kadr(t) {
    id = requestAnimationFrame(kadr); const dt = Math.min((t - oxir) / 1000, .1); oxir = t; if (oynaOchiq()) return; const b = performance.now();
    if (yengil) { soat += dt; yogish(dt); ilish(); arqon(Math.min(dt, 1 / 40)); chiroqChiz(soat); return; }
    jam = Math.min(jam + dt, 1 / 30); while (jam >= 1 / 60 - 1e-4) { qadam(1 / 60); jam -= 1 / 60; } yogish(dt); chiz(); ilish(); arqon(Math.min(dt, 1 / 40)); chiroqChiz(soat);
    ish += performance.now() - b; if (++son === 90) { if (ish / son > 9 && F.sigim > 320) { F.sigim = F.sigim * .75 | 0; while (F.n > F.sigim) F.ol(Math.random() * F.n | 0); } dunyo.Qor.ms = ish / son; ish = son = 0; }
  }
  function jim() {   // harakatsiz ko'rinish: tayyor qorbobo, yonida Yumina, bitta kadr
    if (yengil) { yogish(0); CW = 0; ilish(); chiroqChiz(0); return; }
    boshla(); const X = W * .6, a = 25 * m, b = 18.5 * m, c = 13 * m; toplar = [{ x: X, y: a, r: a, a: 0 }, { x: X, y: a * 1.94 + b * .82, r: b, a: 0 }, { x: X, y: a * 1.94 + b * 1.7 + c * .8, r: c, a: 0 }]; bezak = { x: X, o: 1 };
    for (let i = 0; i < 40; i++) F.qadam(1 / 60, toplar, null); Object.assign(Y, { x: X - 74 * m, yon: 1, kl: 'salom', t: 0, sak: 0 }); Y.y = F.balandlik(Y.x) * .55; go.clearRect(0, 0, W, OH); chiz(); CW = 0; ilish(); chiroqChiz(0);
  }
  function yangila() {
    cancelAnimationFrame(id); id = 0; tugma.setAttribute('aria-pressed', yoniq); ildiz.classList.toggle('qorli', yoniq); osmon.style.display = yer.style.display = chiroq.style.display = yoniq ? '' : 'none'; if (!yoniq || document.hidden) return;
    if (!bola && !yengil) { bola = new Image(); bola.onload = () => { rasm = bola; if (tinch()) jim(); }; bola.src = '/static/qor/yumina.webp?v=3'; }
    olcham(); if (tinch()) { jim(); return; } if (toplar.length && !kut) boshla(); oxir = performance.now(); id = requestAnimationFrame(kadr);
  }
  tugma.onclick = () => { yoniq = !yoniq; localStorage.setItem('az_qor', yoniq ? 'on' : 'off'); yangila(); };
  document.addEventListener('visibilitychange', yangila); kam.addEventListener('change', yangila); let sinf = tinch(); new MutationObserver(() => { if (tinch() !== sinf) { sinf = tinch(); yangila(); } }).observe(ildiz, { attributes: true, attributeFilter: ['class'] });
  addEventListener('resize', () => { if (!yoniq) return; olcham(); if (tinch()) jim(); });
  dunyo.Qor = { ms: 0, buldozer() { doz = doz || yangiDoz(); }, holat: () => ({ n: F.n, sigim: F.sigim, ortacha: F.ortacha(), doz: doz && { x: doz.x, yon: doz.yon }, toplar: toplar.map(t => ({ ...t })), bezak: !!bezak, Y: { ...Y }, F }), tez(s) { for (let i = 0; i < s * 60; i++) { qadam(1 / 60); if (i % 6 === 0) F.qosh(Math.random() * W, 120); } chiz(); } };
  document.readyState === 'complete' ? yangila() : addEventListener('load', yangila);
})(globalThis);
