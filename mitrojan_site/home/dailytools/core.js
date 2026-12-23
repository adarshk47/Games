// Daily Tools – shared parts: 3-language text, form fields, file picker, results, crop stage.
// Every tool runs inside the browser. No file is ever uploaded.
// Text is L('English', 'हिन्दी', 'Hinglish'); it changes in place, so open work is kept.
export const L = (...a) => ({ l: a });
const LANGS = ['en', 'hi', 'hinglish'];
let li = 0;
export const lang = () => LANGS[li];
export const say = v => (v && v.l ? v.l[li] ?? v.l[0] : String(v ?? ''));
export function put(node, v) {
  if (v && v.l) { node._l = v; node.dataset.l = ''; } else { delete node._l; delete node.dataset.l; }
  node.textContent = say(v);
  return node;
}
export function putAttr(node, name, v) {
  if (v && v.l) { (node._la ||= {})[name] = v; node.dataset.la = ''; }
  node.setAttribute(name, say(v));
}
export function setLang(code) {
  li = Math.max(0, LANGS.indexOf(code));
  document.documentElement.lang = ['en', 'hi', 'hi-Latn'][li];
  document.querySelectorAll('[data-l]').forEach(n => { if (n._l) n.textContent = say(n._l); });
  document.querySelectorAll('[data-la]').forEach(n => { for (const k in n._la) n.setAttribute(k, say(n._la[k])); });
  try { localStorage.setItem('mitrojan.lang', code); } catch {}
  document.dispatchEvent(new CustomEvent('dt:lang'));
}

export function h(tag, props, ...kids) {
  const [name, ...cls] = tag.split('.');
  const e = document.createElement(name || 'div');
  if (cls.length) e.className = cls.join(' ');
  for (const [k, v] of Object.entries(props || {})) {
    if (v == null || v === false) continue;
    if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
    else if (v.l) putAttr(e, k, v);
    else if (k in e && typeof v !== 'string') e[k] = v;
    else e.setAttribute(k, v === true ? '' : v);
  }
  kids = kids.flat().filter(k => k != null && k !== false);
  if (kids.length === 1 && kids[0].l) put(e, kids[0]);
  else e.append(...kids.map(k => (k.l ? put(document.createElement('span'), k) : k)));
  return e;
}
export const icon = name => {
  const s = h('span.i', { 'aria-hidden': 'true' });
  s.innerHTML = '<svg viewBox="0 0 24 24">' + (window.DT_ICONS[name] || '') + '</svg>';
  return s;
};

export class Oops extends Error { constructor(v) { super(say(v)); this.v = v; } }

const loaded = {};
export const lib = src => (loaded[src] ||= new Promise((ok, no) => {
  const s = document.createElement('script');
  s.src = src; s.onload = ok;
  s.onerror = () => { delete loaded[src]; s.remove(); no(new Oops(L('A part of the app could not load. Connect to the internet once and try again.', 'ऐप का एक हिस्सा लोड नहीं हुआ। एक बार इंटरनेट चालू करके फिर कोशिश करें।', 'App ka ek hissa load nahi hua. Ek baar internet on karke phir try kariye.'))); };
  document.head.append(s);
}));

// ---------- numbers ----------
export const fmt = (n, d = 2) => Number.isFinite(n) ? n.toLocaleString('en-IN', { maximumFractionDigits: d }) : '–';
export const rs = n => Number.isFinite(n) ? '₹' + n.toLocaleString('en-IN', { maximumFractionDigits: 2, minimumFractionDigits: Number.isInteger(Math.round(n * 100) / 100) ? 0 : 2 }) : '–';
export const kb = b => b < 1024 * 1024 ? fmt(b / 1024, b < 102400 ? 1 : 0) + ' KB' : fmt(b / 1048576, 2) + ' MB';

// ---------- fields: each has .el and .v ----------
let uid = 0;
const wrap = (label, input, extra) => {
  input.id = 'f' + (++uid);
  return h('div.field', {}, h('label', { for: input.id }, label), extra ? h('div.with', {}, input, extra) : input);
};
export function num(label, def, o = {}) {
  const i = h('input', { type: 'number', inputmode: 'decimal', step: 'any', min: o.min, max: o.max, placeholder: o.ph });
  if (def != null) i.value = def;
  return { el: wrap(label, i, o.unit && h('span.unit', {}, o.unit)), input: i, get v() { return i.value.trim() === '' ? NaN : Number(i.value); }, set v(x) { i.value = x; } };
}
export function text(label, def = '', o = {}) {
  const i = h(o.rows ? 'textarea' : 'input', { rows: o.rows, type: o.rows ? null : (o.type || 'text'), placeholder: o.ph, inputmode: o.mode, maxlength: o.max, autocomplete: 'off', spellcheck: o.rows ? null : 'false' });
  i.value = def;
  return { el: wrap(label, i), input: i, get v() { return i.value; }, set v(x) { i.value = x; } };
}
export function pick(label, opts, def) {
  const i = h('select', {}, opts.map(([v, t]) => h('option', { value: String(v) }, t)));
  if (def != null) i.value = def;
  return { el: wrap(label, i), input: i, get v() { return i.value; }, set v(x) { i.value = x; } };
}
export function range(label, min, max, def, unit = '') {
  const o = h('output', {}, def + unit);
  const i = h('input', { type: 'range', min: String(min), max: String(max), value: String(def) });
  const el = wrap(label, i, o);
  i.addEventListener('input', () => { o.textContent = i.value + unit; });
  return { el, input: i, get v() { return Number(i.value); }, set v(x) { i.value = x; o.textContent = x + unit; } };
}
export function tick(label, def = false) {
  const i = h('input', { type: 'checkbox' });
  i.checked = def;
  return { el: h('label.tick', {}, i, h('span', {}, label)), input: i, get v() { return i.checked; } };
}
export function date(label, def) {
  const i = h('input', { type: 'date', min: '1900-01-01', max: '2199-12-31' });
  if (def) i.value = def;
  return { el: wrap(label, i), input: i, get v() { return i.value ? new Date(i.value + 'T00:00') : null; } };
}
export const row = (...f) => h('div.row', {}, f.map(x => x.el || x));
export const btn = (label, onclick, cls = '', ic) => h('button.btn' + (cls && '.' + cls), { type: 'button', onclick }, ic && icon(ic), label);
export const note = v => h('p.note', {}, v);
export const today = () => { const d = new Date(); return new Date(d - d.getTimezoneOffset() * 6e4).toISOString().slice(0, 10); };

// ---------- file picker ----------
const KIND = {
  image: { accept: 'image/*', ok: f => f.type.startsWith('image/') || /\.(jpe?g|png|webp|gif|bmp|heic|heif|avif|svg)$/i.test(f.name), ask: [L('Choose a photo', 'फ़ोटो चुनें', 'Photo chuniye'), L('Choose photos', 'फ़ोटो चुनें', 'Photos chuniye')], bad: L('Please choose a photo.', 'कृपया फ़ोटो चुनें।', 'Please photo chuniye.') },
  pdf: { accept: 'application/pdf,.pdf', ok: f => f.type === 'application/pdf' || /\.pdf$/i.test(f.name), ask: [L('Choose a PDF', 'PDF चुनें', 'PDF chuniye'), L('Choose PDFs', 'PDF चुनें', 'PDF files chuniye')], bad: L('Please choose a PDF file.', 'कृपया PDF फ़ाइल चुनें।', 'Please PDF file chuniye.') },
  docx: { accept: '.docx', ok: f => /\.docx$/i.test(f.name), ask: [L('Choose a Word file (.docx)', 'Word फ़ाइल चुनें (.docx)', 'Word file chuniye (.docx)')], bad: L('Please choose a .docx file. Old .doc files do not work here.', 'कृपया .docx फ़ाइल चुनें। पुरानी .doc फ़ाइल यहाँ नहीं चलती।', 'Please .docx file chuniye. Purani .doc file yahan nahi chalti.') },
  zip: { accept: '.zip,application/zip', ok: f => /\.zip$/i.test(f.name), ask: [L('Choose a ZIP file', 'ZIP फ़ाइल चुनें', 'ZIP file chuniye')], bad: L('Please choose a .zip file.', 'कृपया .zip फ़ाइल चुनें।', 'Please .zip file chuniye.') },
  any: { accept: '', ok: () => true, ask: [L('Choose a file', 'फ़ाइल चुनें', 'File chuniye'), L('Choose files', 'फ़ाइलें चुनें', 'Files chuniye')] }
};
export const kindOf = f => KIND.image.ok(f) ? 'image' : KIND.pdf.ok(f) ? 'pdf' : KIND.docx.ok(f) ? 'docx' : KIND.zip.ok(f) ? 'zip' : 'any';
export const handoff = { files: [] };  // files chosen on the home screen, given to the next tool
export function picker(kind, { multi = false, sort = false, onpick } = {}) {
  const K = KIND[kind], files = [];
  const input = h('input', { type: 'file', accept: K.accept || null, multiple: multi });
  const err = h('p.err', { role: 'alert', hidden: true });
  const list = h('ul.files');
  const zone = h('label.drop', {}, input, icon('upload'), h('b', {}, K.ask[multi ? 1 : 0] || K.ask[0]), h('small', {}, L('Stays on your phone. Nothing is uploaded.', 'फ़ाइल आपके फ़ोन में ही रहती है। कहीं अपलोड नहीं होती।', 'File aapke phone mein hi rehti hai. Kahin upload nahi hoti.')));
  const el = h('div.picker', {}, zone, err, list);
  const changed = () => { draw(); Promise.resolve(onpick && onpick(files)).catch(e => { err.hidden = false; put(err, wording(e)); }); };
  function draw() {
    zone.classList.toggle('small', files.length > 0);
    list.replaceChildren(...files.map((f, i) => h('li', {}, h('span.fname', {}, f.name), h('small', {}, kb(f.size)),
      sort && files.length > 1 && h('button.mini', { type: 'button', disabled: i === 0, 'aria-label': L('Move up', 'ऊपर करें', 'Upar karo'), onclick: () => { files.splice(i - 1, 0, files.splice(i, 1)[0]); changed(); } }, icon('chevron-up')),
      sort && files.length > 1 && h('button.mini', { type: 'button', disabled: i === files.length - 1, 'aria-label': L('Move down', 'नीचे करें', 'Neeche karo'), onclick: () => { files.splice(i + 1, 0, files.splice(i, 1)[0]); changed(); } }, icon('chevron-down')),
      h('button.mini', { type: 'button', 'aria-label': L('Remove', 'हटाएँ', 'Hatao'), onclick: () => { files.splice(i, 1); changed(); } }, icon('x')))));
  }
  function add(chosen) {
    const good = [...chosen].filter(K.ok);
    err.hidden = good.length === chosen.length;
    if (!err.hidden) put(err, K.bad);
    if (!good.length) return;
    if (multi) files.push(...good); else files.splice(0, files.length, good[0]);
    changed();
  }
  input.addEventListener('change', () => { add([...input.files]); input.value = ''; });
  dropOn(zone, add);
  if (handoff.files.length) { const f = handoff.files; handoff.files = []; queueMicrotask(() => add(f)); }
  return { el, files, add, need() { if (!files.length) throw new Oops(K.bad || K.ask[0]); return files; }, get one() { return this.need()[0]; } };
}
export function dropOn(zone, add) {
  ['dragover', 'dragenter'].forEach(t => zone.addEventListener(t, e => { e.preventDefault(); zone.classList.add('over'); }));
  ['dragleave', 'drop'].forEach(t => zone.addEventListener(t, () => zone.classList.remove('over')));
  zone.addEventListener('drop', e => { e.preventDefault(); if (e.dataTransfer.files.length) add([...e.dataTransfer.files]); });
}

// ---------- action button with busy state and plain error text ----------
export function wording(e) {
  if (e instanceof Oops) return e.v;
  console.error(e);
  return L('This did not work with that file. It may be damaged or too large. Try another file.', 'इस फ़ाइल के साथ यह नहीं हो पाया। फ़ाइल खराब या बहुत बड़ी हो सकती है। दूसरी फ़ाइल आज़माएँ।', 'Is file ke saath yeh nahi ho paaya. File kharab ya bahut badi ho sakti hai. Dusri file try kariye.');
}
export function action(label, fn) {
  const err = h('p.err', { role: 'alert', hidden: true });
  const b = h('button.btn.go', { type: 'button' }, label);
  const busy = v => put(b, v || L('Working…', 'काम चल रहा है…', 'Kaam chal raha hai…'));
  b.addEventListener('click', async () => {
    err.hidden = true; b.disabled = true; busy();
    await new Promise(r => setTimeout(r, 30));
    try { await fn(busy); } catch (e) { err.hidden = false; put(err, wording(e)); }
    b.disabled = false; put(b, label);
  });
  return h('div.action', {}, b, err);
}

// ---------- results ----------
export function save(blob, name) {
  const a = h('a', { href: URL.createObjectURL(blob), download: name });
  document.body.append(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 60000);
}
export async function copy(t, b) {
  let ok = true;
  try { await navigator.clipboard.writeText(t); } catch {
    const x = h('textarea', {}); x.value = t; document.body.append(x); x.select(); ok = document.execCommand('copy'); x.remove();
  }
  toast(ok ? L('Copied', 'कॉपी हो गया', 'Copy ho gaya') : L('Could not copy. Select the text and copy it.', 'कॉपी नहीं हुआ। टेक्स्ट चुनकर कॉपी करें।', 'Copy nahi hua. Text select karke copy kariye.'));
}
let toastT;
export function toast(v) {
  const t = document.getElementById('toast');
  put(t, v); t.classList.add('on'); clearTimeout(toastT);
  toastT = setTimeout(() => t.classList.remove('on'), 2600);
}
export function output() {
  const el = h('div.out', { 'aria-live': 'polite' });
  let urls = [];
  const out = {
    el,
    clear() { urls.forEach(URL.revokeObjectURL); urls = []; el.replaceChildren(); },
    add(...n) { el.append(...n); },
    // items: [{blob, name, was?, info?}]
    files(items, zipName = 'files.zip') {
      out.clear();
      if (items.length > 1) el.append(btn(L('Download all (ZIP)', 'सब डाउनलोड करें (ZIP)', 'Sab download karo (ZIP)'), async () => save(await zip(items), zipName), 'go', 'download'));
      for (const it of items) {
        const pic = it.blob.type.startsWith('image/');
        const u = URL.createObjectURL(it.blob); urls.push(u);
        const file = new File([it.blob], it.name, { type: it.blob.type });
        const share = navigator.canShare && navigator.canShare({ files: [file] });
        el.append(h('div.result', {},
          pic ? h('img', { src: u, alt: '' }) : h('span.doc', {}, icon('file-text')),
          h('div.meta', {}, h('b.fname', {}, it.name),
            h('span.size', {}, it.was ? kb(it.was) + ' → ' : '', h('strong', {}, kb(it.blob.size))),
            it.info && h('small', {}, it.info)),
          h('div.acts', {}, btn(L('Download', 'डाउनलोड', 'Download'), () => save(it.blob, it.name), items.length > 1 ? '' : 'go', 'download'),
            share && btn(L('Share', 'शेयर', 'Share'), () => navigator.share({ files: [file] }).catch(() => {}), '', 'share-2'))));
      }
      el.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
    },
    text(t, name) {
      out.clear();
      const a = h('textarea', { rows: 10, readOnly: true, 'aria-label': L('Result', 'नतीजा', 'Nateeja') }); a.value = t;
      el.append(a, h('div.acts', {}, btn(L('Copy', 'कॉपी', 'Copy'), () => copy(t), 'go', 'copy'), name && btn(L('Download', 'डाउनलोड', 'Download'), () => save(new Blob([t], { type: 'text/plain;charset=utf-8' }), name), '', 'download')));
    }
  };
  return out;
}
export async function zip(items) {
  await lib('lib/jszip.min.js');
  const z = new JSZip(), used = {};
  for (const it of items) {
    let n = it.name;
    if (used[n]) n = n.replace(/(\.[^.]*)?$/, m => ' (' + used[it.name] + ')' + m);
    used[it.name] = (used[it.name] || 0) + 1;
    z.file(n, it.blob);
  }
  return z.generateAsync({ type: 'blob', compression: 'DEFLATE' });
}
export const base = f => f.name.replace(/\.[^.]+$/, '') || 'file';

// Calculator: fields on top, results change as you type. calc() returns [[label, value, big?], …] or null.
export function calculator(fields, calc, extra) {
  const res = h('dl.answers', { 'aria-live': 'polite' });
  const run = () => {
    const r = calc();
    res.hidden = !r;
    res.replaceChildren(...(r || []).map(([k, v, big]) => h('div' + (big ? '.big' : ''), {}, h('dt', {}, k), h('dd', {}, v))));
  };
  const el = h('div.calc', {}, ...fields.map(f => f.el || f), res, extra);
  el.addEventListener('input', run); el.addEventListener('change', run);
  run();
  el.run = run;
  return el;
}

// ---------- images ----------
const MAX_PX = 16e6;  // older phones cannot draw more than this
export async function toCanvas(file, maxPx = MAX_PX) {
  const u = URL.createObjectURL(file), img = new Image();
  try {
    img.src = u;
    try { await img.decode(); } catch {
      throw new Oops(L('This phone or browser cannot open "' + file.name + '". Save it as JPG first.', '"' + file.name + '" इस फ़ोन या ब्राउज़र में नहीं खुलती। पहले इसे JPG में सेव करें।', '"' + file.name + '" is phone ya browser mein nahi khulti. Pehle ise JPG mein save kariye.'));
    }
    const W = img.naturalWidth || 1000, H = img.naturalHeight || 1000, k = Math.min(1, Math.sqrt(maxPx / (W * H)));
    return paint(Math.max(1, Math.round(W * k)), Math.max(1, Math.round(H * k)), (c, w, hh) => c.drawImage(img, 0, 0, w, hh));
  } finally { URL.revokeObjectURL(u); }
}
export function paint(w, hh, draw, bg) {
  const c = document.createElement('canvas');
  c.width = w; c.height = hh;
  const x = c.getContext('2d', { willReadFrequently: false });
  if (!x) throw new Oops(L('This size is too large for your phone.', 'यह साइज़ आपके फ़ोन के लिए बहुत बड़ा है।', 'Yeh size aapke phone ke liye bahut bada hai.'));
  x.imageSmoothingQuality = 'high';
  if (bg) { x.fillStyle = bg; x.fillRect(0, 0, w, hh); }
  draw && draw(x, w, hh);
  return c;
}
export function resized(src, w, hh, bg) {
  w = Math.max(1, Math.round(w)); hh = Math.max(1, Math.round(hh));
  if (w * hh > 4e7 || w > 16000 || hh > 16000) throw new Oops(L('This size is too large. Choose a smaller one.', 'यह साइज़ बहुत बड़ा है। छोटा चुनें।', 'Yeh size bahut bada hai. Chhota chuniye.'));
  let c = src;  // halve step by step: sharper than one big jump
  while (c.width / 2 > w && c.height / 2 > hh) { const s = c; c = paint(Math.round(s.width / 2), Math.round(s.height / 2), (x, a, b) => x.drawImage(s, 0, 0, a, b)); }
  return paint(w, hh, x => x.drawImage(c, 0, 0, w, hh), bg);
}
export const flat = c => paint(c.width, c.height, x => x.drawImage(c, 0, 0), '#fff');
export async function encode(c, type = 'image/jpeg', q = 0.92, dpi) {
  if (type === 'image/jpeg') c = flat(c);
  let b = await new Promise(r => c.toBlob(r, type, q));
  if (!b) throw new Oops(L('This size is too large for your phone.', 'यह साइज़ आपके फ़ोन के लिए बहुत बड़ा है।', 'Yeh size aapke phone ke liye bahut bada hai.'));
  if (b.type !== type) throw new Oops(L('This browser cannot save that format. Choose JPG or PNG.', 'यह ब्राउज़र इस फ़ॉर्मैट में सेव नहीं कर सकता। JPG या PNG चुनें।', 'Yeh browser is format mein save nahi kar sakta. JPG ya PNG chuniye.'));
  if (dpi && type === 'image/jpeg') {
    const a = new Uint8Array(await b.arrayBuffer());
    if (a[2] === 0xff && a[3] === 0xe0) { a[13] = 1; a[14] = a[16] = dpi >> 8; a[15] = a[17] = dpi & 255; b = new Blob([a], { type }); }
  }
  return b;
}
export const typeOf = f => /png|gif|svg/.test(f.type) ? ['image/png', '.png'] : f.type === 'image/webp' ? ['image/webp', '.webp'] : ['image/jpeg', '.jpg'];

// ---------- stage: a picture with boxes to drag (crop, hide, place a signature) ----------
export function stage(canvas, { ratio = null, box, fill } = {}) {
  const el = h('div.stage', {}, canvas), boxes = [];
  canvas.removeAttribute('style');
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const api = {
    el, boxes,
    setRatio(r) { ratio = r; boxes.forEach(b => { fit(b); show(b); }); },
    add(init) {
      const b = Object.assign({ x: 0.25, y: 0.25, w: 0.5, h: 0.5 }, init);
      const node = h('div.box' + (fill ? '.' + fill : ''), { tabindex: '0', role: 'group', 'aria-label': L('Selection. Arrow keys move it, Shift and arrow keys change its size.', 'चयन। तीर वाली कुंजी से खिसकाएँ, Shift के साथ साइज़ बदलें।', 'Selection. Arrow keys se khiskao, Shift ke saath size badlo.') },
        ['nw', 'ne', 'sw', 'se'].map(m => h('i.' + m, { 'data-m': m })));
      b.node = node; boxes.push(b); el.append(node);
      node.addEventListener('pointerdown', e => grab(e, b, e.target.dataset.m || 'm'));
      node.addEventListener('keydown', e => {
        const d = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key];
        if (!d) return;
        e.preventDefault();
        if (e.shiftKey) size(b, 'se', { ...b }, d[0] * 0.02 || (ratio ? d[1] * 0.02 : 0), d[1] * 0.02);
        else { b.x = clamp(b.x + d[0] * 0.01, 0, 1 - b.w); b.y = clamp(b.y + d[1] * 0.01, 0, 1 - b.h); }
        show(b);
      });
      fit(b); show(b);
      return b;
    },
    drop() { const b = boxes.pop(); if (b) b.node.remove(); },
    px(b = boxes[0]) { const W = canvas.width, H = canvas.height; return [Math.round(b.x * W), Math.round(b.y * H), Math.max(1, Math.round(b.w * W)), Math.max(1, Math.round(b.h * H))]; }
  };
  const rh = w => w * canvas.width / (canvas.height * ratio);   // height fraction for a width fraction
  function fit(b) {
    if (!ratio) return;
    let w = b.w, hh = rh(w);
    if (hh > 1) { w /= hh; hh = 1; }
    b.x = clamp(b.x + (b.w - w) / 2, 0, 1 - w); b.y = clamp(b.y + (b.h - hh) / 2, 0, 1 - hh); b.w = w; b.h = hh;
  }
  function show(b) { Object.assign(b.node.style, { left: b.x * 100 + '%', top: b.y * 100 + '%', width: b.w * 100 + '%', height: b.h * 100 + '%' }); }
  function size(b, m, s, dx, dy) {
    const west = m.includes('w'), north = m.includes('n');
    const ax = west ? s.x + s.w : s.x, ay = north ? s.y + s.h : s.y;
    let w = clamp(west ? s.w - dx : s.w + dx, 0.03, west ? ax : 1 - ax);
    let hh = clamp(north ? s.h - dy : s.h + dy, 0.02, north ? ay : 1 - ay);
    if (ratio) { const room = north ? ay : 1 - ay; hh = rh(w); if (hh > room) { w *= room / hh; hh = room; } }
    b.w = w; b.h = hh; b.x = west ? ax - w : ax; b.y = north ? ay - hh : ay;
  }
  function grab(e, b, m) {
    e.preventDefault(); b.node.focus({ preventScroll: true });
    const r = canvas.getBoundingClientRect(), s = { x: b.x, y: b.y, w: b.w, h: b.h }, x0 = e.clientX, y0 = e.clientY;
    b.node.setPointerCapture(e.pointerId);
    const move = v => {
      const dx = (v.clientX - x0) / r.width, dy = (v.clientY - y0) / r.height;
      if (m === 'm') { b.x = clamp(s.x + dx, 0, 1 - s.w); b.y = clamp(s.y + dy, 0, 1 - s.h); } else size(b, m, s, dx, dy);
      show(b);
    };
    const end = () => { b.node.removeEventListener('pointermove', move); b.node.removeEventListener('pointerup', end); b.node.removeEventListener('pointercancel', end); };
    b.node.addEventListener('pointermove', move); b.node.addEventListener('pointerup', end); b.node.addEventListener('pointercancel', end);
  }
  if (box) api.add(box);
  return api;
}

// ---------- drawing pad (signature) ----------
export function pad() {
  const c = document.createElement('canvas'); c.width = 1200; c.height = 480; c.className = 'pad';
  putAttr(c, 'aria-label', L('Draw your signature here', 'यहाँ अपने हस्ताक्षर करें', 'Yahan apne signature kariye'));
  const x = c.getContext('2d'); let last = null, used = false;
  const p = { el: c, color: '#10205c', width: 7, clear() { x.clearRect(0, 0, c.width, c.height); used = false; }, get used() { return used; }, trimmed: () => trim(c) };
  const at = e => { const r = c.getBoundingClientRect(); return [(e.clientX - r.left) * c.width / r.width, (e.clientY - r.top) * c.height / r.height]; };
  const line = (a, b) => { x.strokeStyle = p.color; x.lineWidth = p.width; x.lineCap = x.lineJoin = 'round'; x.beginPath(); x.moveTo(...a); x.lineTo(...b); x.stroke(); used = true; };
  c.addEventListener('pointerdown', e => { e.preventDefault(); c.setPointerCapture(e.pointerId); last = at(e); line(last, [last[0] + 0.1, last[1]]); });
  c.addEventListener('pointermove', e => { if (!last) return; for (const v of (e.getCoalescedEvents?.().length ? e.getCoalescedEvents() : [e])) { const n = at(v); line(last, n); last = n; } });
  ['pointerup', 'pointercancel'].forEach(t => c.addEventListener(t, () => { last = null; }));
  return p;
}
// Cut away the empty border around whatever is drawn.
export function trim(c, gap = 12) {
  const W = c.width, H = c.height, d = c.getContext('2d').getImageData(0, 0, W, H).data;
  let a = W, b = H, e = -1, f = -1;
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (d[(y * W + x) * 4 + 3] > 20) { if (x < a) a = x; if (x > e) e = x; if (y < b) b = y; if (y > f) f = y; }
  if (e < 0) throw new Oops(L('Nothing was found to save.', 'सेव करने के लिए कुछ नहीं मिला।', 'Save karne ke liye kuch nahi mila.'));
  a = Math.max(0, a - gap); b = Math.max(0, b - gap); e = Math.min(W, e + gap + 1); f = Math.min(H, f + gap + 1);
  return paint(e - a, f - b, x => x.drawImage(c, -a, -b));
}
