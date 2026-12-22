// Tinglash: gap boshlanishi va tugashi to'g'ri topiladi, WAV to'g'ri yoziladi. Ishga tushirish: node tests/tingla.mjs
import assert from 'node:assert'
import { readFileSync } from 'node:fs'
globalThis.window = {}
const { gapChegarasi, wavQil } = await import('data:text/javascript;base64,' + readFileSync(new URL('../static/tingla.js', import.meta.url)).toString('base64'))
const yur = kuch => { const c = gapChegarasi(); for (let ms = 0; ; ms += 50) if (c.qadam(kuch(ms), ms)) return [ms, c.gapirdi] }
let [ms, g] = yur(t => (t > 1000 && t < 3000 ? .1 : .003)); assert(g && ms > 4200 && ms < 4400, 'gapdan keyin 1.3 s ' + ms)
;[ms, g] = yur(t => (t > 1000 && t < 4000 && t % 1000 < 600 ? .1 : .003)); assert(g && ms > 4500, "so'zlar orasidagi tin gapni bo'lmaydi " + ms)
;[ms, g] = yur(() => .003); assert(!g && ms > 7000 && ms < 7100, 'jimlik')
;[ms, g] = yur(t => (t === 500 ? .4 : .003)); assert(!g, 'bitta taqillash gap emas')
;[ms, g] = yur(() => .2); assert(g && ms > 20000 && ms < 20100, 'eng uzuni 20 s')
const w = Buffer.from(wavQil(new Float32Array([0, 1, -2])))
assert(w.length === 50 && w.toString('ascii', 0, 4) === 'RIFF' && w.toString('ascii', 8, 12) === 'WAVE' && w.readUInt32LE(24) === 16000 && w.readInt16LE(46) === 32767 && w.readInt16LE(48) === -32767)
assert(44 + 21 * 32000 < 1024 * 1024, 'eng uzun yozuv server chegarasiga sig\'adi')
console.log('OK')
