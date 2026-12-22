/* Shom: duberlar bo'limidagi qiz, sahifa o'tishlari, xabarlar va oyna.
   Kutubxonasiz. Fayl yuklanmasa ham sahifa to'liq ishlaydi. */
(function () {
  const root = document.documentElement;
  const reduceMq = matchMedia('(prefers-reduced-motion: reduce)');
  const calm = () => reduceMq.matches || root.classList.contains('calm');

  // ── Tom ustidagi qiz. Ko'z qisadi, sochi shamolda tebranadi, orqasi kursor bilan siljiydi ──
  const VS = 'attribute vec2 a;varying vec2 u;void main(){u=vec2(a.x*.5+.5,.5-a.y*.5);gl_Position=vec4(a,0.,1.);}';
  const FS = `precision highp float;varying vec2 u;uniform sampler2D s;uniform float t;
    void main(){vec2 p=u;
      float l=smoothstep(.2,.02,u.x)*smoothstep(.1,.32,u.y)*smoothstep(.74,.6,u.y), r=smoothstep(.8,1.,u.x)*smoothstep(.12,.42,u.y);
      float q=sin(t*1.25-u.y*7.)*.62+sin(t*2.1-u.y*12.+1.7)*.38;
      p.x+=q*(l*.017+r*.013); p.y+=cos(t*1.1-u.x*5.)*(l+r)*.004;
      p.y+=sin(t*1.5)*.0022*smoothstep(.42,.62,u.y)*smoothstep(1.,.85,u.y);
      gl_FragColor=texture2D(s,p);}`;
  function soch(img) { // WebGL bo'lmasa, rasmning o'zi qoladi
    const cv = document.createElement('canvas'), gl = cv.getContext('webgl2', { premultipliedAlpha: true }); if (!gl) return null;
    const pr = gl.createProgram(), add = (tur, kod) => { const s = gl.createShader(tur); gl.shaderSource(s, kod); gl.compileShader(s); gl.attachShader(pr, s); };
    add(gl.VERTEX_SHADER, VS); add(gl.FRAGMENT_SHADER, FS); gl.linkProgram(pr); if (!gl.getProgramParameter(pr, gl.LINK_STATUS)) return null;
    gl.useProgram(pr); gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0); gl.vertexAttribPointer(gl.getAttribLocation(pr, 'a'), 2, gl.FLOAT, false, 0, 0);
    gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img); gl.generateMipmap(gl.TEXTURE_2D);
    for (const k of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, k, gl.CLAMP_TO_EDGE);
    const vaqt = gl.getUniformLocation(pr, 't'), asl = () => { cv.remove(); img.style.visibility = ''; };
    cv.addEventListener('webglcontextlost', asl); cv.setAttribute('aria-hidden', 'true');
    return t => {
      const d = Math.min(devicePixelRatio || 1, 1.5), w = Math.round(img.clientWidth * d), h = Math.round(img.clientHeight * d); if (!w || !h || gl.isContextLost()) return;
      if (cv.width !== w || cv.height !== h) { cv.width = w; cv.height = h; gl.viewport(0, 0, w, h); }
      gl.uniform1f(vaqt, t / 1000); gl.drawArrays(gl.TRIANGLES, 0, 3);
      if (!cv.isConnected) { img.after(cv); img.style.visibility = 'hidden'; }
    };
  }
  function hero(sec) {
    const qiz = sec.querySelector('.qiz-rasm'), koz = sec.querySelector('.qiz-koz');
    let chiz = null, vis = false, mx = 0, my = 0, x = 0, y = 0, yum = 2600;
    const tayyor = () => { if (!chiz && !calm() && qiz.naturalWidth) chiz = soch(qiz); };
    tayyor(); qiz.addEventListener('load', tayyor);
    const tick = now => {
      if (!vis) return; requestAnimationFrame(tick); if (document.hidden || calm()) return;
      x += (mx - x) * .06; y += (my - y) * .06; sec.style.setProperty('--x', x.toFixed(4)); sec.style.setProperty('--y', y.toFixed(4));
      if (chiz) chiz(now);
      const d = now - yum; koz.style.opacity = d < 0 ? 0 : d < 70 ? d / 70 : d < 150 ? 1 : d < 260 ? 1 - (d - 150) / 110 : 0; if (d > 260) yum = now + (Math.random() < .2 ? 160 : 2400 + Math.random() * 3600);
    };
    sec.addEventListener('pointermove', e => { if (e.pointerType === 'touch') return; mx = e.clientX / innerWidth * 2 - 1; my = e.clientY / innerHeight * 2 - 1; }, { passive: true });
    sec.addEventListener('pointerleave', () => { mx = my = 0; });
    // bo'lim ko'rinmaganda hech narsa chizilmaydi
    new IntersectionObserver(e => { const oldin = vis; vis = e[e.length - 1].isIntersecting; if (vis && !oldin) requestAnimationFrame(tick); }).observe(sec);
    reduceMq.addEventListener('change', tayyor);
    return () => { tayyor(); koz.style.opacity = 0; };
  }

  // Kichik to'lqin: yuklanish, bo'sh va xato holatlari uchun. 'rough' = jimlik (deyarli tekis), 'line' = sokin, 'colour' = jonli
  function mini(cv, mode = 'line') {
    const g = cv.getContext('2d'), W = cv.width, H = cv.height, n = 11, q = W / n, kuch = { rough: .16, line: .5, colour: .92 }[mode] || .5; let f = 0;
    const d = () => {
      g.clearRect(0, 0, W, H);
      for (let i = 0; i < n; i++) {
        const u = 1 - Math.abs(i - 5) / 7, a = Math.abs(Math.sin(f * .16 + i * 1.7) * Math.cos(f * .07 + i * .9)), h = Math.max(q * .6, H * .9 * kuch * u * (.25 + a * .75));
        g.fillStyle = mode === 'rough' ? '#6f78a0' : i === 5 ? '#f08a7d' : mode === 'colour' && i % 3 === 1 ? '#8fd3d6' : '#ffc98f';
        g.beginPath(); g.roundRect ? g.roundRect(i * q + q * .2, (H - h) / 2, q * .6, h, q * .3) : g.rect(i * q + q * .2, (H - h) / 2, q * .6, h); g.fill();
      }
    };
    f = 9; d(); if (calm()) return;
    const t = setInterval(() => { if (!cv.isConnected) return clearInterval(t); f++; if (cv.offsetParent && !calm()) d(); }, 50);
  }

  // ── Bo'lim o'tishlari ──
  function turn(fn, cls = 'varaq') {
    if (!document.startViewTransition || calm() || document.hidden) { fn(); return Promise.resolve(); }
    root.classList.add(cls);
    const t = document.startViewTransition(fn), end = () => root.classList.remove(cls);
    t.finished.then(end, end); t.ready.catch(() => { });
    return t.updateCallbackDone;
  }

  // ── Subtitr: xabarlar (alert o'rniga) ──
  function note(msg) {
    let box = document.getElementById('qaydlar');
    if (!box) { box = document.createElement('div'); box.id = 'qaydlar'; box.setAttribute('role', 'alert'); document.body.append(box); }
    const n = document.createElement('div'); n.className = 'qayd'; n.textContent = msg; box.append(n);
    setTimeout(() => { n.classList.add('ket'); setTimeout(() => n.remove(), 350); }, 5000);
  }

  // ── Oyna: fokus va fon ──
  function dialog() {
    const bg = document.getElementById('modalBg'); if (!bg) return;
    const rest = document.querySelectorAll('.main,.sidebar,.bottom-nav,#aiToggle'); let back = null, was = false;
    new MutationObserver(() => {
      const open = bg.classList.contains('open'); if (open === was) return; was = open;
      if (open) { back = document.activeElement; rest.forEach(e => { e.inert = true; }); bg.querySelector('.mcl').focus({ preventScroll: true }); }
      else { rest.forEach(e => { e.inert = false; }); if (back && back.isConnected) back.focus({ preventScroll: true }); }
    }).observe(bg, { attributes: true, attributeFilter: ['class'] });
  }

  let yangila = null;
  function start() {
    const h = document.querySelector('.dub-bosh'); if (h) yangila = hero(h);
    document.querySelectorAll('canvas[data-mini]').forEach(c => mini(c, c.dataset.mini));
    dialog();
  }
  window.Genga = { turn, note, mini, calm, refresh() { if (yangila) yangila(); } };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
})();
