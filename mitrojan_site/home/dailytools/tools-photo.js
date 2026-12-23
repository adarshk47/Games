import { L, h, num, text, pick, range, tick, row, btn, note, picker, action, output, Oops, toCanvas, paint, resized, encode, typeOf, base, stage, pad, trim, copy } from './core.js';

const A = L('Save photo', 'फ़ोटो सेव करें', 'Photo save karo');
const px = c => c.width + ' × ' + c.height + ' px';
// Run one job on every chosen photo and list the results.
const each = (p, out, busy, job, zipName) => (async () => {
  const items = [], files = p.need();
  for (let i = 0; i < files.length; i++) {
    if (files.length > 1) busy(i + 1 + ' / ' + files.length);
    items.push(await job(files[i]));
  }
  out.files(items, zipName);
})();
const show = c => { c.className = 'preview'; return c; };

// Largest quality that stays under `max` bytes. Shrinks the picture only when quality alone is not enough.
async function fit(src, max, locked) {
  let c = src;
  const low = locked ? 0.05 : 0.45;
  for (let i = 0; i < 16; i++) {
    let best = await encode(c, 'image/jpeg', 0.95);
    if (best.size <= max) return [best, c];
    best = await encode(c, 'image/jpeg', low);
    if (best.size <= max) {
      let a = low, b = 0.95;
      for (let k = 0; k < 7; k++) { const q = (a + b) / 2, t = await encode(c, 'image/jpeg', q); if (t.size <= max) { best = t; a = q; } else b = q; }
      return [best, c];
    }
    if (locked || Math.min(c.width, c.height) < 24) break;
    const k = Math.max(0.4, Math.min(0.92, Math.sqrt(max / best.size) * 0.98));
    c = resized(src, c.width * k, c.height * k, '#fff');
  }
  throw new Oops(locked
    ? L('This width and height cannot fit in that size. Use fewer pixels or more KB.', 'इतनी चौड़ाई-ऊँचाई इतने KB में नहीं आएगी। पिक्सल कम करें या KB बढ़ाएँ।', 'Itni width-height itne KB mein nahi aayegi. Pixel kam karo ya KB badhao.')
    : L('That size is too small for a photo. Choose more KB.', 'यह साइज़ फ़ोटो के लिए बहुत कम है। KB बढ़ाएँ।', 'Yeh size photo ke liye bahut kam hai. KB badhao.'));
}
// Some forms refuse files that are too small. JPEG comments add size without touching the picture.
async function padTo(blob, min) {
  let need = min - blob.size;
  if (!(need > 0)) return blob;
  const parts = [blob.slice(0, 2)];
  while (need > 0) { const n = Math.max(4, Math.min(65000, need)), s = new Uint8Array(n); s[0] = 0xff; s[1] = 0xfe; s[2] = (n - 2) >> 8; s[3] = (n - 2) & 255; parts.push(s); need -= n; }
  return new Blob([...parts, blob.slice(2)], { type: blob.type });
}

const MM = 300 / 25.4;

export default [
{ id: 'reduce-photo-size', icon: 'image-down', kind: 'image', keys: 'compress kb 20kb 50kb 100kb 200kb form upload photo chhota kam size reduce',
  name: L('Reduce photo size (KB)', 'फ़ोटो का साइज़ घटाएँ (KB)', 'Photo ka size ghatao (KB)'),
  desc: L('Tell it the KB you need: 20, 50, 100 or any number.', 'जितने KB चाहिए बताएँ: 20, 50, 100 या कोई भी।', 'Jitne KB chahiye batao: 20, 50, 100 ya koi bhi.'),
  run(el) {
    const p = picker('image', { multi: true }), out = output();
    const max = num(L('Size must be under', 'साइज़ इससे कम हो', 'Size isse kam ho'), 50, { unit: 'KB', min: 3 });
    const chips = h('div.chips', {}, [10, 20, 50, 100, 200, 500, 1024].map(n => h('button.chip', { type: 'button', onclick: () => { max.v = n; } }, n === 1024 ? '1 MB' : n + ' KB')));
    const min = num(L('At least (optional)', 'कम से कम (ज़रूरी नहीं)', 'Kam se kam (zaroori nahi)'), null, { unit: 'KB', min: 0 });
    const w = num(L('Exact width (optional)', 'तय चौड़ाई (ज़रूरी नहीं)', 'Fixed width (zaroori nahi)'), null, { unit: 'px', min: 1 });
    const hh = num(L('Exact height (optional)', 'तय ऊँचाई (ज़रूरी नहीं)', 'Fixed height (zaroori nahi)'), null, { unit: 'px', min: 1 });
    el.append(p.el, max.el, chips, h('details', {}, h('summary', {}, L('More options for online forms', 'ऑनलाइन फ़ॉर्म के लिए और विकल्प', 'Online form ke liye aur options')), row(w, hh), min.el),
      action(L('Reduce size', 'साइज़ घटाएँ', 'Size ghatao'), busy => {
        if (!(max.v >= 3)) throw new Oops(L('Enter a size of 3 KB or more.', '3 KB या उससे ज़्यादा लिखें।', '3 KB ya usse zyada likhiye.'));
        if (min.v >= max.v) throw new Oops(L('"At least" must be smaller than the maximum.', '"कम से कम" वाली संख्या छोटी होनी चाहिए।', '"Kam se kam" wali sankhya chhoti honi chahiye.'));
        return each(p, out, busy, async f => {
          let c = await toCanvas(f);
          const locked = w.v > 0 || hh.v > 0;
          if (locked) c = resized(c, w.v > 0 ? w.v : c.width * hh.v / c.height, hh.v > 0 ? hh.v : c.height * w.v / c.width, '#fff');
          const limit = max.v * 1000;  // some forms count 1 KB as 1000 bytes
          if (!locked && f.type === 'image/jpeg' && f.size <= limit) return { blob: await padTo(f, min.v * 1024), name: base(f) + '.jpg', was: f.size, info: L('Already under this size', 'पहले से इससे कम है', 'Pehle se isse kam hai') };
          const [b, r] = await fit(c, limit, locked);
          return { blob: await padTo(b, min.v * 1024), name: base(f) + '-small.jpg', was: f.size, info: px(r) };
        }, 'photos-small.zip');
      }), out.el);
  } },

{ id: 'resize-photo', icon: 'scaling', kind: 'image', keys: 'width height pixel cm mm inch dimension bada chhota',
  name: L('Resize photo', 'फ़ोटो की लंबाई-चौड़ाई बदलें', 'Photo resize karo'),
  desc: L('Change width and height in px, cm, inch or %.', 'px, cm, inch या % में चौड़ाई-ऊँचाई बदलें।', 'px, cm, inch ya % mein width-height badlo.'),
  run(el) {
    let src = null;
    const info = h('p.note', {}), out = output();
    const p = picker('image', { onpick: async f => { src = f[0] ? await toCanvas(f[0]) : null; info.textContent = src ? px(src) : ''; sync('w'); } });
    const unit = pick(L('Unit', 'इकाई', 'Unit'), [['px', 'px'], ['cm', 'cm'], ['mm', 'mm'], ['in', 'inch'], ['%', '%']], 'px');
    const dpi = num(L('Print quality (DPI)', 'प्रिंट क्वालिटी (DPI)', 'Print quality (DPI)'), 300, { min: 30 });
    const w = num(L('Width', 'चौड़ाई', 'Width'), 800, { min: 0 }), hh = num(L('Height', 'ऊँचाई', 'Height'), 600, { min: 0 });
    const lock = tick(L('Keep the shape (no stretching)', 'आकार वही रखें (खिंचे नहीं)', 'Shape wahi rakho (khinche nahi)'), true);
    const toPx = (v, side) => ({ px: v, cm: v * dpi.v / 2.54, mm: v * dpi.v / 25.4, in: v * dpi.v, '%': v / 100 * side })[unit.v];
    const sync = from => {
      dpi.el.hidden = !['cm', 'mm', 'in'].includes(unit.v);
      if (!src || !lock.v) return;
      const k = unit.v === '%' ? 1 : src.height / src.width, rnd = x => Math.round(x * 100) / 100;
      if (from === 'w' && w.v > 0) hh.v = unit.v === 'px' ? Math.round(w.v * k) : rnd(w.v * k);
      if (from === 'h' && hh.v > 0) w.v = unit.v === 'px' ? Math.round(hh.v / k) : rnd(hh.v / k);
    };
    w.input.addEventListener('input', () => sync('w')); hh.input.addEventListener('input', () => sync('h'));
    lock.input.addEventListener('change', () => sync('w'));
    unit.input.addEventListener('change', () => { if (unit.v === '%') { w.v = 50; hh.v = 50; } sync('w'); });
    sync();
    el.append(p.el, info, unit.el, row(w, hh), lock.el, dpi.el, action(L('Resize', 'साइज़ बदलें', 'Resize karo'), async () => {
      const f = p.one, a = Math.round(toPx(w.v, src.width)), b = Math.round(toPx(hh.v, src.height));
      if (!(a >= 1 && b >= 1)) throw new Oops(L('Enter the width and height.', 'चौड़ाई और ऊँचाई लिखें।', 'Width aur height likhiye.'));
      const [type, ext] = typeOf(f), c = resized(src, a, b);
      out.files([{ blob: await encode(c, type, 0.92, dpi.el.hidden ? 0 : dpi.v), name: base(f) + '-' + a + 'x' + b + ext, was: f.size, info: px(c) }]);
    }), out.el);
  } },

{ id: 'crop-photo', icon: 'crop', kind: 'image', keys: 'cut trim square kaato instagram dp',
  name: L('Crop photo', 'फ़ोटो क्रॉप करें', 'Photo crop karo'),
  desc: L('Keep only the part you want.', 'सिर्फ़ ज़रूरी हिस्सा रखें।', 'Sirf zaroori hissa rakho.'),
  run(el) {
    let c = null, s = null;
    const area = h('div'), out = output();
    const p = picker('image', { onpick: async f => { out.clear(); area.replaceChildren(); c = f[0] ? await toCanvas(f[0]) : null; if (c) { s = stage(c, { ratio: Number(ratio.v) || null, box: { x: .1, y: .1, w: .8, h: .8 } }); area.append(s.el); } } });
    const ratio = pick(L('Shape', 'आकार', 'Shape'), [[0, L('Free', 'अपनी मर्ज़ी', 'Free')], [1, L('Square 1:1', 'चौकोर 1:1', 'Square 1:1')], [4 / 5, '4:5'], [3 / 4, '3:4'], [4 / 3, '4:3'], [16 / 9, '16:9'], [9 / 16, L('Status 9:16', 'स्टेटस 9:16', 'Status 9:16')]], 0);
    ratio.input.addEventListener('change', () => s && s.setRatio(Number(ratio.v) || null));
    el.append(p.el, ratio.el, area, action(L('Crop', 'क्रॉप करें', 'Crop karo'), async () => {
      const f = p.one, [x, y, w, hh] = s.px(), [type, ext] = typeOf(f), r = paint(w, hh, g => g.drawImage(c, -x, -y));
      out.files([{ blob: await encode(r, type, 0.95), name: base(f) + '-crop' + ext, was: f.size, info: px(r) }]);
    }), out.el);
  } },

{ id: 'rotate-photo', icon: 'rotate-cw', kind: 'image', keys: 'flip mirror ulta seedha ghumao turn',
  name: L('Rotate or flip photo', 'फ़ोटो घुमाएँ या पलटें', 'Photo ghumao ya palto'),
  desc: L('Turn it straight or make a mirror image.', 'सीधी करें या मिरर बनाएँ।', 'Seedhi karo ya mirror banao.'),
  run(el) {
    let c = null;
    const area = h('div'), out = output(), draw = () => area.replaceChildren(...(c ? [show(c)] : []));
    const p = picker('image', { onpick: async f => { out.clear(); c = f[0] ? await toCanvas(f[0]) : null; draw(); } });
    const turn = d => () => { if (!c) return; const s = c; c = paint(s.height, s.width, (x, w, hh) => { x.translate(w / 2, hh / 2); x.rotate(d * Math.PI / 2); x.drawImage(s, -s.width / 2, -s.height / 2); }); draw(); };
    const flip = (a, b) => () => { if (!c) return; const s = c; c = paint(s.width, s.height, (x, w, hh) => { x.translate(a < 0 ? w : 0, b < 0 ? hh : 0); x.scale(a, b); x.drawImage(s, 0, 0); }); draw(); };
    el.append(p.el, h('div.chips', {}, btn(L('Left', 'बाएँ', 'Left'), turn(-1)), btn(L('Right', 'दाएँ', 'Right'), turn(1)), btn(L('Mirror', 'मिरर', 'Mirror'), flip(-1, 1)), btn(L('Upside down', 'उल्टा', 'Ulta'), flip(1, -1))), area,
      action(A, async () => { const f = p.one, [type, ext] = typeOf(f); out.files([{ blob: await encode(c, type, 0.95), name: base(f) + '-rotated' + ext, info: px(c) }]); }), out.el);
  } },

{ id: 'convert-photo', icon: 'repeat', kind: 'image', keys: 'jpg png webp jpeg format change convert badlo',
  name: L('Convert to JPG, PNG, WebP', 'JPG, PNG, WebP में बदलें', 'JPG, PNG, WebP mein badlo'),
  desc: L('Change the photo format, many at once.', 'फ़ोटो का फ़ॉर्मैट बदलें, एक साथ कई।', 'Photo ka format badlo, ek saath kai.'),
  run(el) {
    const p = picker('image', { multi: true }), out = output();
    const to = pick(L('Change to', 'इसमें बदलें', 'Isme badlo'), [['jpeg', 'JPG'], ['png', 'PNG'], ['webp', 'WebP']]);
    const q = range(L('Quality', 'क्वालिटी', 'Quality'), 30, 100, 90, '%');
    to.input.addEventListener('change', () => { q.el.hidden = to.v === 'png'; });
    el.append(p.el, to.el, q.el, action(L('Convert', 'बदलें', 'Badlo'), busy => each(p, out, busy, async f => {
      const c = await toCanvas(f);
      return { blob: await encode(c, 'image/' + to.v, q.v / 100), name: base(f) + '.' + to.v.replace('jpeg', 'jpg'), was: f.size, info: px(c) };
    }, 'photos.zip')), out.el);
  } },

{ id: 'photo-editor', icon: 'sliders-horizontal', kind: 'image', keys: 'edit filter brightness contrast black white colour effect',
  name: L('Photo editor', 'फ़ोटो एडिटर', 'Photo editor'),
  desc: L('Light, contrast, colour and ready filters.', 'रोशनी, कंट्रास्ट, रंग और तैयार फ़िल्टर।', 'Roshni, contrast, rang aur ready filters.'),
  run(el) {
    let src = null, small = null;
    const area = h('div'), out = output();
    const p = picker('image', { onpick: async f => { out.clear(); src = f[0] ? await toCanvas(f[0]) : null; if (src) { const k = Math.min(1, 900 / Math.max(src.width, src.height)); small = resized(src, src.width * k, src.height * k); draw(); } else area.replaceChildren(); } });
    const S = { b: range(L('Light', 'रोशनी', 'Roshni'), -100, 100, 0), c: range(L('Contrast', 'कंट्रास्ट', 'Contrast'), -100, 100, 0), s: range(L('Colour', 'रंग', 'Rang'), -100, 100, 0), w: range(L('Warmth', 'गरमाहट', 'Garmaahat'), -100, 100, 0) };
    const preset = (label, b, c, s, w) => h('button.chip', { type: 'button', onclick: () => { S.b.v = b; S.c.v = c; S.s.v = s; S.w.v = w; draw(); } }, label);
    function apply(from) {
      const c = paint(from.width, from.height, x => x.drawImage(from, 0, 0)), x = c.getContext('2d'), im = x.getImageData(0, 0, c.width, c.height), d = im.data;
      const br = S.b.v * 1.1, ct = S.c.v > 0 ? 1 + S.c.v / 60 : 1 + S.c.v / 125, st = S.s.v > 0 ? 1 + S.s.v / 60 : 1 + S.s.v / 100, wm = S.w.v * 0.45;
      for (let i = 0; i < d.length; i += 4) {
        const r = d[i], g = d[i + 1], b = d[i + 2], y = 0.299 * r + 0.587 * g + 0.114 * b;
        d[i] = ((y + (r - y) * st) - 128) * ct + 128 + br + wm;
        d[i + 1] = ((y + (g - y) * st) - 128) * ct + 128 + br + wm * 0.2;
        d[i + 2] = ((y + (b - y) * st) - 128) * ct + 128 + br - wm;
      }
      x.putImageData(im, 0, 0);
      return c;
    }
    const draw = () => { if (small) area.replaceChildren(show(apply(small))); };
    const tools = h('div', { oninput: draw }, Object.values(S).map(f => f.el));
    el.append(p.el, area, h('div.chips', {}, preset(L('Original', 'असली', 'Original'), 0, 0, 0, 0), preset(L('Bright', 'चमकदार', 'Bright'), 18, 12, 15, 0), preset(L('Vivid', 'गहरे रंग', 'Vivid'), 4, 22, 45, 5), preset(L('Warm', 'गरम', 'Warm'), 5, 5, 10, 45), preset(L('Cool', 'ठंडा', 'Cool'), 2, 8, 0, -45), preset(L('Black & white', 'ब्लैक एंड व्हाइट', 'Black & white'), 0, 15, -100, 0), preset(L('Document', 'दस्तावेज़', 'Document'), 25, 75, -100, 0)), tools,
      action(A, async () => { const f = p.one, [type, ext] = typeOf(f), c = apply(src); out.files([{ blob: await encode(c, type, 0.94), name: base(f) + '-edited' + ext, was: f.size, info: px(c) }]); }), out.el);
  } },

{ id: 'passport-photo', icon: 'id-card', kind: 'image', keys: 'passport visa id photo sheet print 35x45 a4 4x6 stamp size',
  name: L('Passport photo sheet', 'पासपोर्ट फ़ोटो शीट', 'Passport photo sheet'),
  desc: L('Many passport photos on one 4×6 or A4 page to print.', 'एक 4×6 या A4 पेज पर कई पासपोर्ट फ़ोटो, प्रिंट के लिए।', 'Ek 4×6 ya A4 page par kai passport photo, print ke liye.'),
  run(el) {
    let c = null, s = null;
    const area = h('div'), out = output();
    const size = pick(L('Photo size', 'फ़ोटो का साइज़', 'Photo ka size'), [['35x45', L('Passport 3.5 × 4.5 cm', 'पासपोर्ट 3.5 × 4.5 cm', 'Passport 3.5 × 4.5 cm')], ['51x51', '2 × 2 inch (5.1 cm)'], ['25x30', L('Stamp 2.5 × 3 cm', 'स्टैंप 2.5 × 3 cm', 'Stamp 2.5 × 3 cm')], ['25x35', '2.5 × 3.5 cm']]);
    const sheet = pick(L('Paper', 'काग़ज़', 'Kaagaz'), [['152x102', L('4 × 6 inch photo paper', '4 × 6 इंच फ़ोटो पेपर', '4 × 6 inch photo paper')], ['210x297', 'A4'], ['one', L('Just one photo', 'सिर्फ़ एक फ़ोटो', 'Sirf ek photo')]]);
    const wh = () => size.v.split('x').map(Number);
    const ratio = () => wh()[0] / wh()[1];
    const p = picker('image', { onpick: async f => { out.clear(); area.replaceChildren(); c = f[0] ? await toCanvas(f[0]) : null; if (c) { s = stage(c, { ratio: ratio(), box: { x: .15, y: .05, w: .7, h: .9 } }); area.append(s.el); } } });
    size.input.addEventListener('change', () => s && s.setRatio(ratio()));
    el.append(p.el, row(size, sheet), note(L('Drag the box so the face sits in the middle.', 'बॉक्स खिसकाएँ ताकि चेहरा बीच में रहे।', 'Box khiskao taaki chehra beech mein rahe.')), area,
      action(L('Make sheet', 'शीट बनाएँ', 'Sheet banao'), async () => {
        const f = p.one, [x, y, w, hh] = s.px(), [mw, mh] = wh(), W = Math.round(mw * MM), H = Math.round(mh * MM);
        const one = resized(paint(w, hh, g => g.drawImage(c, -x, -y), '#fff'), W, H, '#fff');
        if (sheet.v === 'one') return out.files([{ blob: await encode(one, 'image/jpeg', 0.95, 300), name: base(f) + '-passport.jpg', info: px(one) + ' · 300 DPI' }]);
        const [sw, sh] = sheet.v.split('x').map(v => Math.round(v * MM)), gap = Math.round(2 * MM), edge = Math.round(3 * MM);
        const nx = Math.floor((sw - 2 * edge + gap) / (W + gap)), ny = Math.floor((sh - 2 * edge + gap) / (H + gap));
        const ox = Math.round((sw - nx * W - (nx - 1) * gap) / 2), oy = Math.round((sh - ny * H - (ny - 1) * gap) / 2);
        const page = paint(sw, sh, g => { g.strokeStyle = '#999'; for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const a = ox + i * (W + gap), b = oy + j * (H + gap); g.drawImage(one, a, b); g.strokeRect(a - 0.5, b - 0.5, W + 1, H + 1); } }, '#fff');
        const n = nx * ny;
        out.files([{ blob: await encode(page, 'image/jpeg', 0.95, 300), name: base(f) + '-passport-sheet.jpg', info: L(n + ' photos. Print at 100% size.', n + ' फ़ोटो। 100% साइज़ पर प्रिंट करें।', n + ' photos. 100% size par print kariye.') }]);
      }), out.el);
  } },

{ id: 'photo-watermark', icon: 'stamp', kind: 'image', keys: 'watermark name text write likho copyright logo',
  name: L('Write on photo / watermark', 'फ़ोटो पर लिखें / वॉटरमार्क', 'Photo par likho / watermark'),
  desc: L('Put your name or any text on photos.', 'फ़ोटो पर अपना नाम या कुछ भी लिखें।', 'Photo par apna naam ya kuch bhi likho.'),
  run(el) {
    let first = null;
    const area = h('div'), out = output();
    const p = picker('image', { multi: true, onpick: async f => { out.clear(); first = f[0] ? await toCanvas(f[0], 1e6) : null; draw(); } });
    const t = text(L('Text', 'क्या लिखना है', 'Kya likhna hai'), 'Mitrojan'), size = range(L('Size', 'साइज़', 'Size'), 2, 25, 7, '%'), op = range(L('Strength', 'गहराई', 'Gehrai'), 10, 100, 70, '%');
    const col = h('input', { type: 'color', value: '#ffffff' }), pos = pick(L('Place', 'जगह', 'Jagah'), [['br', L('Bottom right', 'नीचे दाएँ', 'Neeche right')], ['bl', L('Bottom left', 'नीचे बाएँ', 'Neeche left')], ['c', L('Middle', 'बीच में', 'Beech mein')], ['t', L('Top', 'ऊपर', 'Upar')], ['b', L('Bottom', 'नीचे', 'Neeche')], ['all', L('All over', 'पूरी फ़ोटो पर', 'Poori photo par')]]);
    const mark = s => paint(s.width, s.height, (x, W, H) => {
      x.drawImage(s, 0, 0);
      const z = Math.max(8, Math.max(W, H) * size.v / 100), m = z * 0.6;
      x.font = '700 ' + z + 'px Anek, sans-serif'; x.fillStyle = col.value; x.globalAlpha = op.v / 100; x.shadowColor = 'rgba(0,0,0,.45)'; x.shadowBlur = z / 8;
      if (pos.v === 'all') {
        const tw = x.measureText(t.v).width + z * 2; x.translate(W / 2, H / 2); x.rotate(-Math.PI / 6); const R = Math.hypot(W, H);
        for (let y = -R; y < R; y += z * 3) for (let a = -R; a < R; a += tw) x.fillText(t.v, a, y);
      } else {
        x.textAlign = pos.v === 'br' ? 'right' : pos.v === 'bl' ? 'left' : 'center';
        x.textBaseline = pos.v === 'c' ? 'middle' : pos.v === 't' ? 'top' : 'bottom';
        x.fillText(t.v, pos.v === 'br' ? W - m : pos.v === 'bl' ? m : W / 2, pos.v === 'c' ? H / 2 : pos.v === 't' ? m : H - m, W - 2 * m);
      }
    });
    const draw = () => area.replaceChildren(...(first ? [show(mark(first))] : []));
    const opts = h('div', { oninput: draw, onchange: draw }, t.el, row(pos, h('label.field', {}, h('span', {}, L('Colour', 'रंग', 'Rang')), col)), size.el, op.el);
    el.append(p.el, area, opts, action(A, busy => { p.need(); if (!t.v.trim()) throw new Oops(L('Write some text first.', 'पहले कुछ लिखें।', 'Pehle kuch likhiye.')); return each(p, out, busy, async f => { const [type, ext] = typeOf(f), c = mark(await toCanvas(f)); return { blob: await encode(c, type, 0.94), name: base(f) + '-text' + ext, was: f.size }; }, 'photos-text.zip'); }), out.el);
  } },

{ id: 'join-photos', icon: 'columns-2', kind: 'image', keys: 'merge combine collage side by side aadhaar front back jodo',
  name: L('Join photos', 'फ़ोटो जोड़ें', 'Photo jodo'),
  desc: L('Put photos side by side, like ID front and back.', 'फ़ोटो साथ-साथ लगाएँ, जैसे ID का आगे-पीछे।', 'Photos saath-saath lagao, jaise ID ka aage-peeche.'),
  run(el) {
    const p = picker('image', { multi: true, sort: true }), out = output();
    const how = pick(L('Layout', 'कैसे लगाएँ', 'Kaise lagana hai'), [['v', L('One below another', 'एक के नीचे एक', 'Ek ke neeche ek')], ['h', L('Side by side', 'साथ-साथ', 'Saath-saath')], ['g', L('Grid of 2 columns', '2 कॉलम की ग्रिड', '2 column ki grid')]]);
    const gap = range(L('Gap', 'बीच की जगह', 'Beech ki jagah'), 0, 60, 12, ' px');
    el.append(p.el, how.el, gap.el, action(L('Join', 'जोड़ें', 'Jodo'), async () => {
      const files = p.need();
      if (files.length < 2) throw new Oops(L('Choose at least 2 photos.', 'कम से कम 2 फ़ोटो चुनें।', 'Kam se kam 2 photo chuniye.'));
      const cs = [];
      for (const f of files) cs.push(await toCanvas(f, 4e6));
      const cols = how.v === 'v' ? 1 : how.v === 'h' ? cs.length : 2, g = gap.v, rows = [];
      for (let i = 0; i < cs.length; i += cols) rows.push(cs.slice(i, i + cols));
      // every photo in a row gets the same height, every row the same width
      let W = Math.min(2400, Math.max(...rows.map(r => r.reduce((s, c) => s + c.width, 0)))), y = g;
      const place = rows.map(r => { const sum = r.reduce((s, c) => s + c.width / c.height, 0); let hh = (W - g * (r.length - 1)) / sum; const full = r.length === cols || cols === 1; if (!full) hh = Math.min(hh, W / 2); const o = { r, y, hh }; y += hh + g; return o; });
      const c = paint(Math.round(W + 2 * g), Math.round(y), x => place.forEach(o => { let a = g; o.r.forEach(i => { const w = o.hh * i.width / i.height; x.drawImage(i, a, o.y, w, o.hh); a += w + g; }); }), '#fff');
      out.files([{ blob: await encode(c), name: 'joined-photo.jpg', info: px(c) }]);
    }), out.el);
  } },

{ id: 'make-signature', icon: 'signature', keys: 'sign draw hastakshar png transparent sahi',
  name: L('Make a signature', 'हस्ताक्षर बनाएँ', 'Signature banao'),
  desc: L('Sign with your finger and save it as a picture.', 'उँगली से साइन करें और फ़ोटो की तरह सेव करें।', 'Ungli se sign karo aur photo ki tarah save karo.'),
  run(el) {
    const d = pad(), out = output();
    const pen = pick(L('Pen', 'पेन', 'Pen'), [['#10205c', L('Blue', 'नीला', 'Neela')], ['#111111', L('Black', 'काला', 'Kaala')]]), w = range(L('Thickness', 'मोटाई', 'Motai'), 2, 20, 7);
    pen.input.addEventListener('change', () => { d.color = pen.v; }); w.input.addEventListener('input', () => { d.width = w.v; });
    const bg = pick(L('Background', 'बैकग्राउंड', 'Background'), [['png', L('See-through (PNG)', 'पारदर्शी (PNG)', 'Transparent (PNG)')], ['jpg', L('White (JPG)', 'सफ़ेद (JPG)', 'Safed (JPG)')]]);
    el.append(d.el, h('div.chips', {}, btn(L('Clear', 'मिटाएँ', 'Mitao'), () => d.clear(), '', 'eraser')), row(pen, bg), w.el, action(L('Save signature', 'हस्ताक्षर सेव करें', 'Signature save karo'), async () => {
      if (!d.used) throw new Oops(L('Sign in the box first.', 'पहले बॉक्स में साइन करें।', 'Pehle box mein sign kariye.'));
      const c = d.trimmed(), png = bg.v === 'png';
      out.files([{ blob: await encode(c, png ? 'image/png' : 'image/jpeg', 0.95), name: 'signature.' + bg.v, info: px(c) }]);
    }), out.el);
  } },

{ id: 'clean-signature', icon: 'eraser', kind: 'image', keys: 'signature background remove white paper transparent saaf hastakshar',
  name: L('Clean signature photo', 'हस्ताक्षर की फ़ोटो साफ़ करें', 'Signature photo saaf karo'),
  desc: L('Remove the paper behind a signature photo.', 'हस्ताक्षर के पीछे का काग़ज़ हटाएँ।', 'Signature ke peeche ka kaagaz hatao.'),
  run(el) {
    let c = null;
    const area = h('div.checker'), out = output(), lim = range(L('How much to remove', 'कितना हटाना है', 'Kitna hatana hai'), 5, 80, 25, '%');
    const p = picker('image', { onpick: async f => { out.clear(); c = f[0] ? await toCanvas(f[0], 3e6) : null; draw(); } });
    function clean() {
      // Compare each point with the paper brightness around it, so shadows on the paper go too.
      const W = c.width, H = c.height, s = resized(c, Math.max(1, W / 24), Math.max(1, H / 24)), bgc = paint(W, H, x => { x.filter = 'none'; x.drawImage(s, 0, 0, W, H); });
      const o = paint(W, H, x => x.drawImage(c, 0, 0)), x = o.getContext('2d'), im = x.getImageData(0, 0, W, H), d = im.data, b = bgc.getContext('2d').getImageData(0, 0, W, H).data, cut = lim.v / 100 * 0.6;
      for (let i = 0; i < d.length; i += 4) {
        const y = 0.3 * d[i] + 0.59 * d[i + 1] + 0.11 * d[i + 2], g = Math.max(40, 0.3 * b[i] + 0.59 * b[i + 1] + 0.11 * b[i + 2]), dark = 1 - y / g;
        d[i + 3] = Math.max(0, Math.min(1, (dark - cut) / 0.18)) * 255;
      }
      x.putImageData(im, 0, 0);
      return o;
    }
    const draw = () => area.replaceChildren(...(c ? [show(clean())] : []));
    lim.input.addEventListener('change', draw);
    el.append(p.el, note(L('Works best with a dark pen on plain white paper.', 'सफ़ेद काग़ज़ पर गहरे पेन से सबसे अच्छा होता है।', 'Safed kaagaz par gehre pen se sabse achha hota hai.')), area, lim.el, action(L('Save signature', 'हस्ताक्षर सेव करें', 'Signature save karo'), async () => { const f = p.one, o = trim(clean()); out.files([{ blob: await encode(o, 'image/png'), name: base(f) + '-clean.png', info: px(o) }]); }), out.el);
  } },

{ id: 'hide-details', icon: 'eye-off', kind: 'image', keys: 'blur hide black box aadhaar number mask private chhupao redact',
  name: L('Hide private details', 'निजी जानकारी छिपाएँ', 'Private details chhupao'),
  desc: L('Cover an ID number, face or address before sharing.', 'भेजने से पहले ID नंबर, चेहरा या पता ढकें।', 'Bhejne se pehle ID number, chehra ya pata dhako.'),
  run(el) {
    let c = null, s = null;
    const area = h('div'), out = output();
    const p = picker('image', { onpick: async f => { out.clear(); area.replaceChildren(); s = null; c = f[0] ? await toCanvas(f[0]) : null; if (c) { s = stage(c, { fill: 'solid', box: { x: .3, y: .4, w: .4, h: .1 } }); area.append(s.el); } } });
    el.append(p.el, h('div.chips', {}, btn(L('Add a box', 'बॉक्स जोड़ें', 'Box jodo'), () => s && s.add({ x: .3, y: .6, w: .4, h: .1 }), '', 'plus'), btn(L('Remove last', 'आख़िरी हटाएँ', 'Aakhri hatao'), () => s && s.drop())), area, note(L('The hidden part is removed from the saved photo for good.', 'छिपाया हुआ हिस्सा सेव की गई फ़ोटो से हमेशा के लिए हट जाता है।', 'Chhupaya hua hissa save ki gayi photo se hamesha ke liye hat jaata hai.')),
      action(A, async () => { const f = p.one; if (!s.boxes.length) throw new Oops(L('Add a box first.', 'पहले बॉक्स जोड़ें।', 'Pehle box jodiye.')); const [type, ext] = typeOf(f), o = paint(c.width, c.height, x => { x.drawImage(c, 0, 0); x.fillStyle = '#000'; s.boxes.forEach(b => x.fillRect(...s.px(b))); }); out.files([{ blob: await encode(o, type, 0.94), name: base(f) + '-hidden' + ext }]); }), out.el);
  } },

{ id: 'colour-picker', icon: 'pipette', kind: 'image', keys: 'color code hex rgb rang design',
  name: L('Find a colour', 'रंग का कोड निकालें', 'Rang ka code nikalo'),
  desc: L('Tap a photo to get the colour code.', 'फ़ोटो पर टैप करें, रंग का कोड मिलेगा।', 'Photo par tap karo, rang ka code milega.'),
  run(el) {
    const area = h('div'), res = h('div.swatches');
    const p = picker('image', { onpick: async f => {
      area.replaceChildren(); res.replaceChildren(); if (!f[0]) return;
      const c = show(await toCanvas(f[0], 2e6)); c.style.cursor = 'crosshair'; area.append(c);
      c.addEventListener('click', e => {
        const r = c.getBoundingClientRect(), d = c.getContext('2d').getImageData(Math.min(c.width - 1, Math.floor((e.clientX - r.left) * c.width / r.width)), Math.min(c.height - 1, Math.floor((e.clientY - r.top) * c.height / r.height)), 1, 1).data;
        const hex = '#' + [d[0], d[1], d[2]].map(v => v.toString(16).padStart(2, '0')).join('').toUpperCase();
        const dot = h('i'); dot.style.background = hex;
        res.prepend(h('button.swatch', { type: 'button', onclick: () => copy(hex) }, dot, h('b', {}, hex), h('small', {}, 'rgb(' + d[0] + ', ' + d[1] + ', ' + d[2] + ')')));
        while (res.children.length > 8) res.lastChild.remove();
      });
    } });
    el.append(p.el, area, note(L('Tap a colour code to copy it.', 'कोड कॉपी करने के लिए उस पर टैप करें।', 'Code copy karne ke liye us par tap karo.')), res);
  } },

{ id: 'remove-photo-info', icon: 'map-pin-off', kind: 'image', keys: 'exif gps location metadata privacy hatao date camera',
  name: L('Remove location from photo', 'फ़ोटो से लोकेशन हटाएँ', 'Photo se location hatao'),
  desc: L('Photos can carry your location and phone model. Remove it.', 'फ़ोटो में आपकी लोकेशन और फ़ोन का नाम छिपा हो सकता है। हटाएँ।', 'Photo mein aapki location aur phone ka naam chhupa ho sakta hai. Hatao.'),
  run(el) {
    const p = picker('image', { multi: true }), out = output();
    const has = async f => { const s = new TextDecoder('latin1').decode(await f.slice(0, 262144).arrayBuffer()); return /Exif\0\0|eXIf|EXIF|http:\/\/ns\.adobe\.com\/xap/.test(s); };
    el.append(p.el, action(L('Remove hidden info', 'छिपी जानकारी हटाएँ', 'Chhupi jaankari hatao'), busy => each(p, out, busy, async f => {
      const [type, ext] = typeOf(f), found = await has(f);
      return { blob: await encode(await toCanvas(f), type, 0.95), name: base(f) + '-clean' + ext, was: f.size, info: found ? L('Hidden info found and removed', 'छिपी जानकारी मिली और हटा दी', 'Chhupi jaankari mili aur hata di') : L('No hidden info was found', 'कोई छिपी जानकारी नहीं मिली', 'Koi chhupi jaankari nahi mili') };
    }, 'photos-clean.zip')), out.el);
  } },

{ id: 'round-photo', icon: 'circle-user', kind: 'image', keys: 'circle dp profile gol whatsapp logo',
  name: L('Round photo', 'गोल फ़ोटो', 'Gol photo'),
  desc: L('Circle cut-out for a profile or logo.', 'प्रोफ़ाइल या लोगो के लिए गोल कट।', 'Profile ya logo ke liye gol cut.'),
  run(el) {
    let c = null, s = null;
    const area = h('div'), out = output();
    const p = picker('image', { onpick: async f => { out.clear(); area.replaceChildren(); c = f[0] ? await toCanvas(f[0]) : null; if (c) { s = stage(c, { ratio: 1, fill: 'round', box: { x: .1, y: .1, w: .8, h: .8 } }); area.append(s.el); } } });
    el.append(p.el, area, action(A, async () => {
      const f = p.one, [x, y, w] = s.px(), n = Math.min(w, 2000);
      const o = paint(n, n, g => { g.beginPath(); g.arc(n / 2, n / 2, n / 2, 0, 7); g.clip(); g.drawImage(c, x, y, w, w, 0, 0, n, n); });
      out.files([{ blob: await encode(o, 'image/png'), name: base(f) + '-round.png', info: px(o) }]);
    }), out.el);
  } }
].map(t => ({ ...t, cat: 'photo' }));
