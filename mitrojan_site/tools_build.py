"""Run after any change in home/dailytools:  python tools_build.py
Writes sw.js, the file that keeps Daily Tools working offline. Its version comes from the
contents of the files, so phones that installed the app get the update."""
import hashlib, json, pathlib
root = pathlib.Path(__file__).parent / 'home' / 'dailytools'
files = sorted(p.relative_to(root).as_posix() for p in root.rglob('*') if p.is_file() and p.name not in ('sw.js',) and not p.name.startswith('LICENSE'))
sha = hashlib.sha256()
for f in files:
    sha.update(f.encode()); sha.update((root / f).read_bytes())
version = sha.hexdigest()[:12]
urls = ['./'] + [f for f in files if f != 'index.html']
(root / 'sw.js').write_text('''// Made by tools_build.py. Do not edit.
const CACHE = 'dailytools-%s';
const FILES = %s;
self.addEventListener('install', e => e.waitUntil(caches.open(CACHE).then(c => c.addAll(FILES.map(f => new Request(f, { cache: 'reload' }))))));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(k => Promise.all(k.filter(n => n.startsWith('dailytools-') && n !== CACHE).map(n => caches.delete(n)))).then(() => self.clients.claim())));
self.addEventListener('message', e => { if (e.data === 'go') self.skipWaiting(); });
self.addEventListener('fetch', e => {
  const r = e.request;
  if (r.method !== 'GET' || new URL(r.url).origin !== location.origin) return;
  e.respondWith(caches.open(CACHE).then(c => c.match(r.mode === 'navigate' ? './' : r, { ignoreSearch: true })).then(hit => hit || fetch(r)));
});
''' % (version, json.dumps(urls, indent=1)), encoding='utf-8', newline='\n')
print(version, len(urls), 'files', round(sum((root / f).stat().st_size for f in files) / 1048576, 1), 'MB')
