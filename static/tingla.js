// Odam gapini o'zbekcha matnga aylantiradi. Avval brauzerning o'z tanishi (bepul, tez), u bo'lmasa yozib olib serverga yuboradi.
// tingla({audio, qisman, daraja}) -> {natija: Promise<matn>, tugat(), bekor()}. Jimlikda matn bo'sh. Xatoda err.kod: ruxsat | mikrofon | sozlanmagan | tarmoq
const Tanish = window.SpeechRecognition || window.webkitSpeechRecognition
let brauzerda = !!Tanish   // o'zbekchani bilmasa yoki xizmati ishlamasa, bir marta bilinadi va server yo'liga o'tiladi
const xato = kod => Object.assign(new Error(kod), { kod })

function brauzerTinglasin(o, boshqaruv) {
  return new Promise((ok, yoq) => {
    const t = new Tanish(); let matn = '', kod = '', soat = 0, tirik = false
    t.lang = 'uz-UZ'; t.interimResults = true; t.maxAlternatives = 1
    t.onresult = e => { matn = [...e.results].map(r => r[0].transcript).join(' ').replace(/\s+/g, ' ').trim(); o.qisman?.(matn) }
    t.onaudiostart = () => { tirik = true }
    // ruxsat bor, lekin tanish ovoz qabul qila boshlamadi: xizmat ishlamayapti
    navigator.permissions?.query({ name: 'microphone' }).then(r => { if (r.state === 'granted') setTimeout(() => { if (!tirik && !matn) { kod = 'network'; t.onerror = null; t.abort(); t.onend() } }, 4000) }).catch(() => {})
    t.onspeechstart = () => o.daraja?.(.6); t.onspeechend = () => o.daraja?.(0)
    t.onerror = e => { kod = e.error }
    t.onend = () => {
      clearTimeout(soat); o.daraja?.(0)
      if (boshqaruv.bekor) return ok('')
      if (matn || !kod || kod === 'no-speech' || kod === 'aborted') return ok(matn)
      yoq(xato(kod === 'not-allowed' ? 'ruxsat' : kod === 'audio-capture' ? 'mikrofon' : 'almashtir'))
    }
    boshqaruv.tugat = () => t.stop(); boshqaruv.uz = () => t.abort()
    soat = setTimeout(() => { t.abort(); setTimeout(() => t.onend(), 800) }, 25000)   // ba'zi ilova ichidagi brauzerlar tugaganini aytmaydi
    try { t.start() } catch { clearTimeout(soat); yoq(xato('almashtir')) }
  })
}

// Gap boshlanishi va tugashini ovoz balandligidan biladi. Shovqin sathi o'zi moslashadi. true: yozishni to'xtatish kerak
export function gapChegarasi({ jim = 1300, kutish = 7000, eng = 20000 } = {}) {
  let shovqin = .01, boshi = 0, oxiri = 0, ketma = 0
  return {
    qadam(kuch, ms) {
      const gap = kuch > Math.max(.012, shovqin * 2.6)
      if (gap) { oxiri = ms; if (++ketma >= 3 && !boshi) boshi = ms } else { ketma = 0; shovqin += (kuch - shovqin) * .08 }
      return boshi ? ms - oxiri > jim || ms > eng : ms > kutish
    },
    get gapirdi() { return !!boshi },
  }
}

export function wavQil(n, hz = 16000) {   // Float32 -> 16 bitli mono WAV
  const b = new DataView(new ArrayBuffer(44 + n.length * 2)), yoz = (i, s) => [...s].forEach((h, k) => b.setUint8(i + k, h.charCodeAt(0)))
  yoz(0, 'RIFF'); b.setUint32(4, 36 + n.length * 2, true); yoz(8, 'WAVEfmt '); b.setUint32(16, 16, true); b.setUint16(20, 1, true); b.setUint16(22, 1, true)
  b.setUint32(24, hz, true); b.setUint32(28, hz * 2, true); b.setUint16(32, 2, true); b.setUint16(34, 16, true); yoz(36, 'data'); b.setUint32(40, n.length * 2, true)
  for (let i = 0; i < n.length; i++) b.setInt16(44 + i * 2, Math.max(-1, Math.min(1, n[i])) * 32767, true)
  return b.buffer
}

async function serverTinglasin(o, boshqaruv) {
  if (!navigator.mediaDevices?.getUserMedia || !window.MediaRecorder || !o.audio) throw xato('mikrofon')
  let oqim
  try { oqim = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true } }) }
  catch (e) { throw xato(e.name === 'NotAllowedError' ? 'ruxsat' : 'mikrofon') }
  const manba = o.audio.createMediaStreamSource(oqim), tahlil = o.audio.createAnalyser(), nuqta = new Float32Array(tahlil.fftSize = 1024)
  let soat = 0
  try {
    if (boshqaruv.bekor) return ''
    manba.connect(tahlil)
    const yozuv = new MediaRecorder(oqim), bolak = [], chegara = gapChegarasi(), boshi = performance.now()
    yozuv.ondataavailable = e => bolak.push(e.data)
    const tugadi = new Promise(r => { yozuv.onstop = r })
    const toxta = () => { if (yozuv.state !== 'inactive') yozuv.stop() }
    let qolda = false
    boshqaruv.tugat = () => { qolda = true; toxta() }; boshqaruv.uz = toxta
    yozuv.start()
    soat = setInterval(() => {
      tahlil.getFloatTimeDomainData(nuqta); let q = 0; for (const v of nuqta) q += v * v
      const kuch = Math.sqrt(q / nuqta.length); o.daraja?.(Math.min(1, kuch * 9))
      if (chegara.qadam(kuch, performance.now() - boshi)) toxta()
    }, 50)
    await tugadi
    clearInterval(soat); oqim.getTracks().forEach(t => t.stop()); o.daraja?.(0)   // mikrofon darhol o'chadi
    if (boshqaruv.bekor || (!chegara.gapirdi && !qolda)) return ''
    o.qisman?.('...')
    const xom = await o.audio.decodeAudioData(await new Blob(bolak, { type: yozuv.mimeType }).arrayBuffer())
    const past = new OfflineAudioContext(1, Math.ceil(xom.duration * 16000), 16000), s = past.createBufferSource()
    s.buffer = xom; s.connect(past.destination); s.start()
    const wav = wavQil((await past.startRendering()).getChannelData(0))
    const r = await fetch('/api/ai/eshit', { method: 'POST', headers: { 'Content-Type': 'audio/wav' }, body: wav })
    if (r.status === 501) throw xato('sozlanmagan')
    if (!r.ok) throw xato('tarmoq')
    return boshqaruv.bekor ? '' : (await r.json()).matn || ''
  } catch (e) { throw e.kod ? e : xato('tarmoq') }
  finally { clearInterval(soat); manba.disconnect(); oqim.getTracks().forEach(t => t.stop()); o.daraja?.(0) }
}

export function tingla(o = {}) {
  const b = { bekor: false, tugat() {}, uz() {} }
  const natija = (async () => {
    if (brauzerda) {
      try { return await brauzerTinglasin(o, b) } catch (e) { if (e.kod !== 'almashtir') throw e; brauzerda = false }
    }
    return b.bekor ? '' : serverTinglasin(o, b)
  })()
  return { natija, tugat: () => b.tugat(), bekor: () => { b.bekor = true; b.uz() } }
}
