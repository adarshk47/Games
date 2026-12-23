import { L, h, put, icon, say, lang, setLang, dropOn, kindOf, handoff, btn } from './core.js';
import photo from './tools-photo.js';
import pdf from './tools-pdf.js';
import daily from './tools-daily.js';

const TOOLS = [...photo, ...pdf, ...daily], byId = Object.fromEntries(TOOLS.map(t => [t.id, t]));
const CATS = [['photo', L('Photo', 'फ़ोटो', 'Photo')], ['pdf', L('PDF', 'PDF', 'PDF')], ['calc', L('Calculators', 'कैलकुलेटर', 'Calculators')], ['daily', L('Everyday', 'रोज़मर्रा', 'Rozmarra')]];
// What people use most on sites like iLovePDF and Pi7 (checked December 2026).
const POPULAR = ['reduce-photo-size', 'photo-to-pdf', 'compress-pdf', 'merge-pdf', 'pdf-to-word', 'pdf-to-photo', 'passport-photo', 'resize-photo'];
const app = document.getElementById('app');

const tile = t => h('a.tile.' + t.cat, { href: '#/' + t.id }, icon(t.icon), h('span', {}, h('b', {}, t.name), h('small', {}, t.desc)));

// ---------- home ----------
let chosen = [];
const search = h('input', { type: 'search', id: 'q', placeholder: L('Search: photo, PDF, EMI, QR…', 'खोजें: फ़ोटो, PDF, EMI, QR…', 'Khojo: photo, PDF, EMI, QR…'), 'aria-label': L('Search tools', 'टूल खोजें', 'Tool khojo'), autocomplete: 'off' });
const input = h('input', { type: 'file', multiple: true });
const tray = h('label.tray', {}, input, icon('upload'), h('b', {}, L('Choose a photo or PDF', 'फ़ोटो या PDF चुनें', 'Photo ya PDF chuniye')), h('small', {}, L('We will show what you can do with it', 'हम बताएँगे कि उससे क्या हो सकता है', 'Hum batayenge ki usse kya ho sakta hai')));
const fits = h('div.fits', { hidden: true, tabindex: '-1' }), sections = h('div'), install = h('div.install');
const home = h('div.home', {},
  h('section.hero', {}, h('div', {}, h('h1', {}, L('60 tools. No internet needed.', '60 टूल। इंटरनेट की ज़रूरत नहीं।', '60 tools. Internet ki zaroorat nahi.')), h('p', {}, L('Free, and your files never leave your phone.', 'मुफ़्त, और आपकी फ़ाइलें फ़ोन से बाहर नहीं जातीं।', 'Free, aur aapki files phone se bahar nahi jaati.')), install), tray),
  fits, h('div.find', {}, icon('search'), search), sections,
  h('footer', {}, h('a', { href: 'https://mitrojan.in/' }, L('More from Mitrojan', 'मित्रोजन पर और भी', 'Mitrojan par aur bhi')), h('span', {}, '© 2026 Mitrojan · Ideal World')));
const group = (id, name, list) => h('section.group', { 'aria-labelledby': 'g-' + id }, h('h2', { id: 'g-' + id }, name), h('div.tiles', {}, list.map(tile)));
function list() {
  const q = search.value.trim().toLowerCase().split(/\s+/).filter(Boolean);
  if (!q.length) return sections.replaceChildren(group('popular', L('Most used', 'सबसे ज़्यादा इस्तेमाल', 'Sabse zyada use'), POPULAR.map(i => byId[i])), ...CATS.map(([c, n]) => group(c, n, TOOLS.filter(t => t.cat === c))));
  const hit = TOOLS.filter(t => { const s = [...t.name.l, ...t.desc.l, t.keys, t.id].join(' ').toLowerCase(); return q.every(w => s.includes(w)); });
  hit.sort((a, b) => q.some(w => b.name.l.join(' ').toLowerCase().includes(w)) - q.some(w => a.name.l.join(' ').toLowerCase().includes(w)));
  sections.replaceChildren(hit.length ? group('found', L('Tools found', 'मिले हुए टूल', 'Mile hue tools'), hit) : h('p.none', {}, L('No tool found. Try a simpler word, like "photo" or "PDF".', 'कोई टूल नहीं मिला। आसान शब्द लिखें, जैसे "फ़ोटो" या "PDF"।', 'Koi tool nahi mila. Aasaan shabd likhiye, jaise "photo" ya "PDF".')));
}
search.addEventListener('input', list);
function take(files) {
  chosen = files;
  const kinds = [...new Set(files.map(kindOf))], one = kinds.length === 1 ? kinds[0] : null;
  const ok = one === 'image' || one === 'pdf' ? TOOLS.filter(t => t.kind === one || (one === 'image' && t.id === 'merge-pdf' && files.length > 1)) : TOOLS.filter(t => t.kind === one || t.id === 'make-zip' || (t.id === 'merge-pdf' && kinds.every(k => k === 'pdf' || k === 'image')));
  const rank = t => { const i = POPULAR.indexOf(t.id); return i < 0 ? 99 : i; };
  ok.sort((a, b) => rank(a) - rank(b));
  fits.hidden = false;
  fits.replaceChildren(h('div.fits-head', {}, h('h2', {}, files.length === 1 ? files[0].name : L(files.length + ' files chosen', files.length + ' फ़ाइलें चुनी गईं', files.length + ' files chuni gayi')), btn(L('Clear', 'हटाएँ', 'Hatao'), () => { fits.hidden = true; chosen = []; })), h('p', {}, L('What do you want to do?', 'क्या करना है?', 'Kya karna hai?')),
    h('div.tiles', {}, ok.map(t => { const a = tile(t); a.addEventListener('click', () => { handoff.files = chosen; }); return a; })));
  fits.scrollIntoView({ behavior: 'smooth', block: 'start' }); fits.focus({ preventScroll: true });
}
input.addEventListener('change', () => { if (input.files.length) take([...input.files]); input.value = ''; });
dropOn(tray, take);

// ---------- pages ----------
let leave = null, homeY = 0, onHome = false;
function route() {
  const id = location.hash.replace(/^#\/?/, ''), t = byId[id];
  if (onHome) homeY = lastY;
  if (leave) { try { leave(); } catch {} leave = null; }
  onHome = !t;
  if (!t) { app.replaceChildren(home); setLang(lang()); title(); scrollTo(0, homeY); return; }
  const body = h('div.body'), h1 = h('h1', { tabindex: '-1' }, t.name);
  const near = TOOLS.filter(x => x.cat === t.cat && x !== t), at = TOOLS.filter(x => x.cat === t.cat).indexOf(t), more = [...near.slice(at), ...near].slice(0, 4);
  app.replaceChildren(h('article.tool.' + t.cat, {}, h('a.back', { href: '#/' }, icon('arrow-left'), L('All tools', 'सारे टूल', 'Saare tools')), h('div.head', {}, icon(t.icon), h('div', {}, h1, h('p', {}, t.desc))), body), h('section.group', {}, h('h2', {}, L('More like this', 'ऐसे और टूल', 'Aise aur tools')), h('div.tiles', {}, more.map(tile))));
  leave = t.run(body) || null;
  handoffDone();
  title(t); scrollTo(0, 0); h1.focus({ preventScroll: true });
}
const handoffDone = () => setTimeout(() => { handoff.files = []; }, 0);
const title = t => { document.title = (t || (t = byId[location.hash.replace(/^#\/?/, '')])) ? say(t.name) + ' · Daily Tools' : 'Daily Tools – photo, PDF and everyday tools that work offline · Mitrojan'; };
let lastY = 0;
addEventListener('scroll', () => { if (onHome && home.isConnected) lastY = scrollY; }, { passive: true });
addEventListener('hashchange', route);
// A file dropped outside a box should not open in the browser and lose the page.
['dragover', 'drop'].forEach(t => addEventListener(t, e => e.preventDefault()));

// ---------- language (shared with the other Mitrojan pages) ----------
const btns = document.querySelectorAll('.langs button');
const choose = c => { setLang(c); btns.forEach(b => b.setAttribute('aria-pressed', String(b.dataset.lang === lang()))); title(); };
btns.forEach(b => b.addEventListener('click', () => choose(b.dataset.lang)));
let first = new URLSearchParams(location.search).get('lang');
if (!first) try { first = localStorage.getItem('mitrojan.lang'); } catch {}

// ---------- install and offline ----------
const standalone = () => matchMedia('(display-mode: standalone)').matches || navigator.standalone;
let ask = null;
const help = h('dialog.help', {});
document.body.append(help);
help.addEventListener('click', e => { if (e.target === help) help.close(); });
function how() {
  const ios = /iphone|ipad|ipod/i.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  const steps = ios ? [L('Open this page in Safari.', 'यह पेज Safari में खोलें।', 'Yeh page Safari mein kholiye.'), L('Tap the Share button.', 'शेयर बटन दबाएँ।', 'Share button dabaiye.'), L('Choose "Add to Home Screen".', '"Add to Home Screen" चुनें।', '"Add to Home Screen" chuniye.')]
    : [L('Open this page in Chrome.', 'यह पेज Chrome में खोलें।', 'Yeh page Chrome mein kholiye.'), L('Tap the menu (⋮) at the top.', 'ऊपर मेन्यू (⋮) दबाएँ।', 'Upar menu (⋮) dabaiye.'), L('Choose "Install app" or "Add to Home screen".', '"Install app" या "Add to Home screen" चुनें।', '"Install app" ya "Add to Home screen" chuniye.')];
  help.replaceChildren(h('h2', {}, L('Install on your phone', 'फ़ोन में इंस्टॉल करें', 'Phone mein install karo')), h('ol', {}, steps.map(s => h('li', {}, s))), btn(L('OK', 'ठीक है', 'Theek hai'), () => help.close(), 'go'));
  help.showModal();
}
const ready = h('span.ready', { hidden: true }, icon('check'), L('Ready to use offline', 'बिना इंटरनेट के लिए तैयार', 'Bina internet ke liye taiyaar'));
const getBtn = btn(L('Install on phone', 'फ़ोन में इंस्टॉल करें', 'Phone mein install karo'), async () => { if (!ask) return how(); ask.prompt(); const r = await ask.userChoice; ask = null; if (r.outcome === 'accepted') getBtn.hidden = true; }, 'sun', 'smartphone');
getBtn.hidden = !!standalone();
install.append(getBtn, ready);
addEventListener('beforeinstallprompt', e => { e.preventDefault(); ask = e; });
addEventListener('appinstalled', () => { getBtn.hidden = true; });

if ('serviceWorker' in navigator) {
  const had = !!navigator.serviceWorker.controller; let asked = false;
  navigator.serviceWorker.register('sw.js').then(reg => {
    navigator.serviceWorker.ready.then(() => { ready.hidden = false; });
    const offer = w => { if (!had && !navigator.serviceWorker.controller) return; const bar = h('div.update', { role: 'status' }, h('span', {}, L('A new version is ready.', 'नया वर्ज़न तैयार है।', 'Naya version taiyaar hai.')), btn(L('Update', 'अपडेट करें', 'Update karo'), () => { asked = true; w.postMessage('go'); }, 'sun')); document.body.append(bar); };
    if (reg.waiting) offer(reg.waiting);
    reg.addEventListener('updatefound', () => { const w = reg.installing; w && w.addEventListener('statechange', () => { if (w.state === 'installed' && navigator.serviceWorker.controller) offer(w); }); });
  }).catch(() => {});
  navigator.serviceWorker.addEventListener('controllerchange', () => { if (asked) location.reload(); });
}

list();
route();
choose(first || 'en');
