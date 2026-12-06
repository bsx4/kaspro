// Service worker Kas Proyek: membuat aplikasi bisa diinstal dan tampilannya tetap
// terbuka saat sinyal hilang sebentar. Data (Supabase) TIDAK disimpan di sini.
// Naikkan angka versi ini setiap kali mengubah index.html agar HP mengambil versi baru.
const VERSI = 'kas-proyek-v2';
const FILE = [
  './', './index.html', './config.js', './manifest.webmanifest',
  './lib/supabase.js', './lib/xlsx.full.min.js',
  './icons/icon-192.png', './icons/icon-512.png', './icons/apple-touch-icon.png', './icons/favicon-64.png'
];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(VERSI).then(c => c.addAll(FILE)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', e => {
  e.waitUntil(
    caches.keys()
      .then(keys => Promise.all(keys.filter(k => k !== VERSI).map(k => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', e => {
  const req = e.request;
  const url = new URL(req.url);
  // Hanya file aplikasi sendiri. Permintaan ke Supabase dan situs lain dibiarkan langsung.
  if (req.method !== 'GET' || url.origin !== self.location.origin) return;

  const halaman = req.mode === 'navigate' || /\/(index\.html|config\.js)?$/.test(url.pathname) || url.pathname.endsWith('config.js');
  if (halaman) {
    // Utamakan jaringan supaya perubahan langsung terasa; pakai simpanan kalau offline.
    e.respondWith(
      fetch(req).then(res => {
        const salin = res.clone();
        caches.open(VERSI).then(c => c.put(req, salin));
        return res;
      }).catch(() => caches.match(req).then(r => r || caches.match('./index.html')))
    );
    return;
  }
  // Pustaka & ikon: pakai simpanan dulu (cepat), ambil dari jaringan kalau belum ada.
  e.respondWith(caches.match(req).then(r => r || fetch(req).then(res => {
    if (res.ok) { const salin = res.clone(); caches.open(VERSI).then(c => c.put(req, salin)); }
    return res;
  })));
});
