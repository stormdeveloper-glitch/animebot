// node tests/qor_fizika.mjs: qor zarrachalari haqiqiy uyumdek tutadimi
import assert from 'node:assert'; import '../static/qor.js'
const W = 900, F = new QorFizika(W, 900); let s = 7; const r = () => (s = s * 16807 % 2147483647) / 2147483647
for (let i = 0; i < 420; i++) F.qosh(r() * W, 5 + r() * 40)
for (let i = 0; i < 240; i++) F.qadam(1 / 60, [], null)
const n0 = F.n; assert(n0 > 400, 'qor yo\'qolmasin'); let tez = 0; for (let i = 0; i < F.n; i++) tez = Math.max(tez, Math.hypot(F.vx[i], F.vy[i])); console.log('tinchlangan eng tez', tez.toFixed(1)); assert(tez < 25)
const y = F.y.slice(0, F.n); assert(Math.min(...y) >= 2.9, 'yerga botmasin'); console.log('eng baland', Math.max(...y).toFixed(1)); assert(Math.max(...y) < 45)
// buldozer: ortida qor kam qoladi, oldida uyum asta siljiydi
const d = { x: -20, oldin: -20, h: 50, yon: 1 }, ol = []; const t0 = performance.now(); let q = 0
while (d.x < 600) { d.oldin = d.x; d.x += 50 / 60; F.qadam(1 / 60, [], d); q++; if (q % 180 === 0) { let old = 0, ort = 0, eng = 0, uz = 0; for (let i = 0; i < F.n; i++) { const u = F.x[i] - d.x; if (u > 0 && u < 160) { old++; eng = Math.max(eng, F.y[i]) } if (u < -5) ort++; if (u > 0 && F.y[i] > 14) uz = Math.max(uz, u) } ol.push([d.x | 0, old, ort, eng | 0, uz | 0]) } }
console.log('x, oldida, ortida, uyum balandligi, uyum uzunligi', ol.join(' | '), 'qadam ms', ((performance.now() - t0) / q).toFixed(2))
const [a, , , ] = ol, z = ol.at(-1); assert(z[1] > a[1] * 1.3, 'uyum o\'sishi kerak'); assert(z[3] < 110, 'uyum devor bo\'lib qolmasin'); assert(z[3] > 25, 'uyum balandlashsin'); assert(z[2] < n0 * .25, 'ortida kam qolsin')
// to'p yutgan qoriga teng o'sadi va buzilganda qaytaradi
const n1 = F.n, t = { x: 750, y: 10, r: 10 }; for (let i = 0; i < 120; i++) { t.x += 1; t.y = t.r; F.yut(t, 25); F.qadam(1 / 60, [t], null) }
const yutdi = n1 - F.n; assert(yutdi > 5 && t.r > 10); F.soch(t, 150, 1); assert(Math.abs(F.n - n1) < 14, 'qor saqlansin'); console.log('yutdi', yutdi, 'radius', t.r.toFixed(1)); console.log('OK')
