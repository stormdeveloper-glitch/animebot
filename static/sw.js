// Faqat internet yo'q holati uchun: sahifa ochilmasa, saqlab qo'yilgan /offline ko'rsatiladi. Boshqa hech narsa keshlanmaydi.
const KESH = 'offline-3', FAYL = ['/offline', '/static/xato/offline.webp', '/static/qor.js?v=4'];
self.addEventListener('install', e => { self.skipWaiting(); e.waitUntil(caches.open(KESH).then(c => c.addAll(FAYL))); });
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(k => Promise.all(k.filter(n => n.startsWith('offline-') && n !== KESH).map(n => caches.delete(n))))));
self.addEventListener('fetch', e => {
  if (e.request.mode === 'navigate') e.respondWith(fetch(e.request).catch(() => caches.match('/offline')));
  else { const u = new URL(e.request.url), yol = u.pathname + u.search; if (FAYL.includes(yol)) e.respondWith(fetch(e.request).catch(() => caches.match(yol))); }
});
