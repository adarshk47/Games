// Made by tools_build.py. Do not edit.
const CACHE = 'dailytools-934140cc9c14';
const FILES = [
 "./",
 "app.css",
 "app.js",
 "core.js",
 "icons.js",
 "icons/icon-192.png",
 "icons/icon-512.png",
 "icons/icon.svg",
 "icons/maskable-512.png",
 "lib/fonts/anek-devanagari-devanagari-wght-normal.woff2",
 "lib/fonts/anek-devanagari-latin-wdth-normal.woff2",
 "lib/jsQR.js",
 "lib/jszip.min.js",
 "lib/pdf-lib.min.js",
 "lib/pdf.min.mjs",
 "lib/pdf.worker.min.mjs",
 "lib/qrcode.js",
 "lib/standard_fonts/FoxitDingbats.pfb",
 "lib/standard_fonts/FoxitFixed.pfb",
 "lib/standard_fonts/FoxitFixedBold.pfb",
 "lib/standard_fonts/FoxitFixedBoldItalic.pfb",
 "lib/standard_fonts/FoxitFixedItalic.pfb",
 "lib/standard_fonts/FoxitSerif.pfb",
 "lib/standard_fonts/FoxitSerifBold.pfb",
 "lib/standard_fonts/FoxitSerifBoldItalic.pfb",
 "lib/standard_fonts/FoxitSerifItalic.pfb",
 "lib/standard_fonts/FoxitSymbol.pfb",
 "lib/standard_fonts/LiberationSans-Bold.ttf",
 "lib/standard_fonts/LiberationSans-BoldItalic.ttf",
 "lib/standard_fonts/LiberationSans-Italic.ttf",
 "lib/standard_fonts/LiberationSans-Regular.ttf",
 "manifest.webmanifest",
 "pdfkit.js",
 "tools-daily.js",
 "tools-pdf.js",
 "tools-photo.js"
];
self.addEventListener('install', e => e.waitUntil(caches.open(CACHE).then(c => c.addAll(FILES.map(f => new Request(f, { cache: 'reload' }))))));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(k => Promise.all(k.filter(n => n.startsWith('dailytools-') && n !== CACHE).map(n => caches.delete(n)))).then(() => self.clients.claim())));
self.addEventListener('message', e => { if (e.data === 'go') self.skipWaiting(); });
self.addEventListener('fetch', e => {
  const r = e.request;
  if (r.method !== 'GET' || new URL(r.url).origin !== location.origin) return;
  e.respondWith(caches.open(CACHE).then(c => c.match(r.mode === 'navigate' ? './' : r, { ignoreSearch: true })).then(hit => hit || fetch(r)));
});
