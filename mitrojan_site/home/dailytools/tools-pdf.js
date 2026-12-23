import { L, h, num, text, pick, range, row, btn, note, picker, action, output, Oops, toCanvas, paint, encode, base, stage, pad, icon, kindOf } from './core.js';
import { PL, openPdf, pdfBlob, view, draw, pagesOf, seen, picturesPdf, A4, textPdf, readText, paragraphs, makeDocx, readDocx, shrinkPhotos, shrinkTo, pagesAsPhotos } from './pdfkit.js';

const N = n => L(n + (n === 1 ? ' page' : ' pages'), n + ' पेज', n + ' page');
// Shows the page count once a PDF is chosen and hands the open document to the tool.
function chooser(on) {
  const info = h('p.note', {});
  const p = picker('pdf', { onpick: async f => { info.replaceChildren(); p.pdf = null; if (f[0]) { p.pdf = await view(f[0]); info.replaceChildren(h('span', {}, N(p.pdf.numPages))); } on && await on(p.pdf); } });
  p.info = info;
  return p;
}
const done = async (out, doc, f, tail, info) => out.files([{ blob: await pdfBlob(doc), name: base(f) + tail + '.pdf', was: f.size, info }]);

export default [
{ id: 'merge-pdf', icon: 'combine', kind: 'pdf', keys: 'join combine jodo merger ek',
  name: L('Merge PDF', 'PDF जोड़ें', 'PDF jodo'),
  desc: L('Join many PDFs and photos into one file.', 'कई PDF और फ़ोटो को एक फ़ाइल में जोड़ें।', 'Kai PDF aur photos ko ek file mein jodo.'),
  run(el) {
    const p = picker('any', { multi: true, sort: true }), out = output();
    el.append(p.el, note(L('PDFs and photos both work. Use the arrows to set the order.', 'PDF और फ़ोटो दोनों चलेंगे। तीर से क्रम बदलें।', 'PDF aur photo dono chalenge. Teer se order badlo.')), action(L('Merge', 'जोड़ें', 'Jodo'), async busy => {
      const files = p.need(), P = await PL(), doc = await P.PDFDocument.create();
      if (files.length < 2) throw new Oops(L('Choose at least 2 files.', 'कम से कम 2 फ़ाइलें चुनें।', 'Kam se kam 2 files chuniye.'));
      for (let i = 0; i < files.length; i++) {
        const f = files[i], k = kindOf(f); busy(i + 1 + ' / ' + files.length);
        if (k === 'pdf') { const s = await openPdf(f); (await doc.copyPages(s, s.getPageIndices())).forEach(x => doc.addPage(x)); }
        else if (k === 'image') { const c = await toCanvas(f, 6e6), img = await doc.embedJpg(await (await encode(c, 'image/jpeg', .88)).arrayBuffer()), z = Math.min(A4[0] / c.width, A4[1] / c.height); doc.addPage([c.width * z, c.height * z]).drawImage(img, { x: 0, y: 0, width: c.width * z, height: c.height * z }); }
        else throw new Oops(L('"' + f.name + '" is not a PDF or photo.', '"' + f.name + '" PDF या फ़ोटो नहीं है।', '"' + f.name + '" PDF ya photo nahi hai.'));
      }
      out.files([{ blob: await pdfBlob(doc), name: 'merged.pdf', info: N(doc.getPageCount()) }]);
    }), out.el);
  } },

{ id: 'compress-pdf', icon: 'file-down', kind: 'pdf', keys: 'reduce size kb mb 100kb 200kb chhota small',
  name: L('Compress PDF', 'PDF का साइज़ घटाएँ', 'PDF ka size ghatao'),
  desc: L('Make a PDF smaller, or under the KB you need.', 'PDF छोटी करें, या जितने KB चाहिए उतनी।', 'PDF chhoti karo, ya jitne KB chahiye utni.'),
  run(el) {
    const p = picker('pdf', { multi: true }), out = output();
    const how = pick(L('How small', 'कितना छोटा', 'Kitna chhota'), [['kb', L('Under a size I choose', 'जो साइज़ मैं लिखूँ उससे कम', 'Jo size main likhun usse kam')], ['good', L('Smaller, good quality', 'छोटा, अच्छी क्वालिटी', 'Chhota, achhi quality')], ['small', L('Very small, lower quality', 'बहुत छोटा, कम क्वालिटी', 'Bahut chhota, kam quality')]]);
    const max = num(L('Size must be under', 'साइज़ इससे कम हो', 'Size isse kam ho'), 200, { unit: 'KB', min: 5 });
    const chips = h('div.chips', {}, [100, 200, 300, 500, 1024, 2048].map(n => h('button.chip', { type: 'button', onclick: () => { max.v = n; } }, n >= 1024 ? n / 1024 + ' MB' : n + ' KB')));
    how.input.addEventListener('change', () => { max.el.hidden = chips.hidden = how.v !== 'kb'; });
    el.append(p.el, how.el, max.el, chips, action(L('Compress', 'साइज़ घटाएँ', 'Size ghatao'), async busy => {
      const items = [];
      if (how.v === 'kb' && !(max.v >= 5)) throw new Oops(L('Enter a size of 5 KB or more.', '5 KB या उससे ज़्यादा लिखें।', '5 KB ya usse zyada likhiye.'));
      for (const f of p.need()) {
        let r;
        if (how.v === 'kb') r = await shrinkTo(f, max.v * 1000, busy);
        else { const b = await (how.v === 'good' ? shrinkPhotos(f, 1700, .7) : shrinkPhotos(f, 1000, .45)); r = b.size < f.size ? { blob: b } : { blob: f, same: true }; }
        items.push({ blob: r.blob.slice(0, r.blob.size, 'application/pdf'), name: base(f) + '-small.pdf', was: f.size,
          info: r.over ? L('This is the smallest it can go. Try splitting the PDF.', 'इससे छोटा नहीं हो सकता। PDF को बाँटकर देखें।', 'Isse chhota nahi ho sakta. PDF ko todkar dekhiye.')
            : r.photo ? L('Pages were saved as pictures to reach this size, so text cannot be selected.', 'इस साइज़ के लिए पेज फ़ोटो बन गए, इसलिए टेक्स्ट चुना नहीं जा सकता।', 'Is size ke liye pages photo ban gaye, isliye text select nahi hoga.')
            : r.same ? L('This PDF is already small.', 'यह PDF पहले से छोटी है।', 'Yeh PDF pehle se chhoti hai.') : null });
      }
      out.files(items, 'pdf-small.zip');
    }), out.el);
  } },

{ id: 'photo-to-pdf', icon: 'images', kind: 'image', keys: 'jpg to pdf image scan photo se pdf convert png',
  name: L('Photo to PDF', 'फ़ोटो से PDF', 'Photo se PDF'),
  desc: L('Turn JPG or PNG photos into one PDF.', 'JPG या PNG फ़ोटो की एक PDF बनाएँ।', 'JPG ya PNG photos ki ek PDF banao.'),
  run(el) {
    const p = picker('image', { multi: true, sort: true }), out = output();
    const size = pick(L('Page size', 'पेज का साइज़', 'Page ka size'), [['a4', 'A4'], ['fit', L('Same as photo', 'फ़ोटो जितना', 'Photo jitna')]]);
    const gap = pick(L('Border', 'किनारा', 'Kinara'), [[24, L('Small', 'छोटा', 'Chhota')], [0, L('None', 'नहीं', 'Nahi')], [50, L('Large', 'बड़ा', 'Bada')]]);
    const q = pick(L('Quality', 'क्वालिटी', 'Quality'), [['n', L('Normal', 'सामान्य', 'Normal')], ['h', L('Best', 'सबसे अच्छी', 'Sabse achhi')], ['s', L('Small file', 'छोटी फ़ाइल', 'Chhoti file')]]);
    el.append(p.el, row(size, gap), q.el, action(L('Make PDF', 'PDF बनाएँ', 'PDF banao'), async busy => {
      const files = p.need(), list = [], [mp, jq] = { n: [4e6, .85], h: [12e6, .93], s: [1.2e6, .6] }[q.v];
      for (let i = 0; i < files.length; i++) {
        busy(i + 1 + ' / ' + files.length);
        const c = await toCanvas(files[i], mp), blob = await encode(c, 'image/jpeg', jq), g = Number(gap.v);
        if (size.v === 'fit') { const k = Math.min(1, 1400 / Math.max(c.width, c.height)) * .75, w = c.width * k, hh = c.height * k; list.push({ blob, page: [w + 2 * g, hh + 2 * g], box: [g, g, w, hh] }); }
        else { const pg = c.width > c.height ? [A4[1], A4[0]] : A4, k = Math.min((pg[0] - 2 * g) / c.width, (pg[1] - 2 * g) / c.height), w = c.width * k, hh = c.height * k; list.push({ blob, page: pg, box: [(pg[0] - w) / 2, (pg[1] - hh) / 2, w, hh] }); }
      }
      out.files([{ blob: await picturesPdf(list), name: (files.length === 1 ? base(files[0]) : 'photos') + '.pdf', info: N(files.length) }]);
    }), out.el);
  } },

{ id: 'pdf-to-photo', icon: 'file-image', kind: 'pdf', keys: 'pdf to jpg png image convert pdf se photo',
  name: L('PDF to photo (JPG)', 'PDF से फ़ोटो (JPG)', 'PDF se photo (JPG)'),
  desc: L('Save every page as a picture.', 'हर पेज को फ़ोटो की तरह सेव करें।', 'Har page ko photo ki tarah save karo.'),
  run(el) {
    const out = output(), p = chooser(d => { pages.v = d ? '1-' + d.numPages : ''; out.clear(); });
    const pages = text(L('Pages', 'पेज', 'Pages'), '', { ph: '1-3, 5' }), to = pick(L('Save as', 'किस रूप में', 'Save as'), [['jpeg', 'JPG'], ['png', 'PNG']]), dpi = pick(L('Quality', 'क्वालिटी', 'Quality'), [[150, L('Normal', 'सामान्य', 'Normal')], [250, L('High', 'ज़्यादा', 'High')], [90, L('Small file', 'छोटी फ़ाइल', 'Chhoti file')]]);
    el.append(p.el, p.info, pages.el, row(to, dpi), action(L('Make photos', 'फ़ोटो बनाएँ', 'Photo banao'), async busy => {
      const f = p.one, list = pagesOf(pages.v, p.pdf.numPages), items = [];
      for (const n of list) { busy(items.length + 1 + ' / ' + list.length); items.push({ blob: await encode(await draw(p.pdf, n, dpi.v / 72), 'image/' + to.v, .9), name: base(f) + '-' + n + (to.v === 'png' ? '.png' : '.jpg') }); }
      out.files(items, base(f) + '-photos.zip');
    }), out.el);
  } },

{ id: 'pdf-to-word', icon: 'file-text', kind: 'pdf', keys: 'docx doc convert edit pdf se word',
  name: L('PDF to Word', 'PDF से Word', 'PDF se Word'),
  desc: L('Get the text into a Word file you can edit.', 'टेक्स्ट को Word फ़ाइल में लाएँ और बदलें।', 'Text ko Word file mein lao aur edit karo.'),
  run(el) {
    const p = chooser(), out = output();
    el.append(p.el, p.info, note(L('Brings over the text, not photos, tables or design. Scanned PDFs have no text to take.', 'सिर्फ़ टेक्स्ट आता है; फ़ोटो, टेबल और डिज़ाइन नहीं। स्कैन की हुई PDF में टेक्स्ट नहीं होता।', 'Sirf text aata hai; photo, table aur design nahi. Scan ki hui PDF mein text nahi hota.')), action(L('Make Word file', 'Word फ़ाइल बनाएँ', 'Word file banao'), async busy => { const f = p.one; out.files([{ blob: await makeDocx(paragraphs(await readText(p.pdf, busy))), name: base(f) + '.docx' }]); }), out.el);
  } },

{ id: 'word-to-pdf', icon: 'file-plus-2', kind: 'docx', keys: 'docx doc convert word se pdf',
  name: L('Word to PDF', 'Word से PDF', 'Word se PDF'),
  desc: L('Turn the text of a .docx file into a PDF.', '.docx फ़ाइल के टेक्स्ट की PDF बनाएँ।', '.docx file ke text ki PDF banao.'),
  run(el) {
    const p = picker('docx'), out = output();
    el.append(p.el, note(L('Good for letters and notes. Photos, tables and special design are not kept.', 'चिट्ठी और नोट्स के लिए अच्छा। फ़ोटो, टेबल और ख़ास डिज़ाइन नहीं आते।', 'Chitthi aur notes ke liye achha. Photo, table aur khaas design nahi aate.')), action(L('Make PDF', 'PDF बनाएँ', 'PDF banao'), async () => { const f = p.one; out.files([{ blob: await textPdf(await readDocx(f)), name: base(f) + '.pdf', was: f.size }]); }), out.el);
  } },

{ id: 'split-pdf', icon: 'scissors', kind: 'pdf', keys: 'extract pages separate alag todo nikalo cut',
  name: L('Split PDF', 'PDF बाँटें', 'PDF todo'),
  desc: L('Take out some pages or make every page a file.', 'कुछ पेज निकालें या हर पेज की अलग फ़ाइल बनाएँ।', 'Kuch pages nikalo ya har page ki alag file banao.'),
  run(el) {
    const out = output(), p = chooser(() => out.clear());
    const how = pick(L('What to do', 'क्या करना है', 'Kya karna hai'), [['pick', L('Take out these pages', 'ये पेज निकालें', 'Yeh pages nikalo')], ['each', L('Every page as its own file', 'हर पेज की अलग फ़ाइल', 'Har page ki alag file')], ['n', L('Cut after every few pages', 'हर कुछ पेज पर काटें', 'Har kuch pages par kaato')]]);
    const pages = text(L('Pages', 'पेज', 'Pages'), '1', { ph: '1-3, 5' }), n = num(L('Pages in each file', 'हर फ़ाइल में पेज', 'Har file mein pages'), 2, { min: 1 });
    const sync = () => { pages.el.hidden = how.v !== 'pick'; n.el.hidden = how.v !== 'n'; };
    how.input.addEventListener('change', sync); sync();
    el.append(p.el, p.info, how.el, pages.el, n.el, action(L('Split', 'बाँटें', 'Todo'), async busy => {
      const f = p.one, P = await PL(), src = await openPdf(f), all = src.getPageCount(), sets = [], items = [];
      if (how.v === 'pick') sets.push(pagesOf(pages.v, all));
      else { const k = how.v === 'each' ? 1 : Math.floor(n.v); if (!(k >= 1)) throw new Oops(L('Write how many pages go in each file.', 'हर फ़ाइल में कितने पेज, यह लिखें।', 'Har file mein kitne pages, yeh likhiye.')); for (let i = 1; i <= all; i += k) sets.push(Array.from({ length: Math.min(k, all - i + 1) }, (_, j) => i + j)); }
      for (const s of sets) {
        busy(items.length + 1 + ' / ' + sets.length);
        const d = await P.PDFDocument.create(); (await d.copyPages(src, s.map(x => x - 1))).forEach(x => d.addPage(x));
        items.push({ blob: await pdfBlob(d), name: base(f) + (how.v === 'pick' ? '-pages' : '-' + s[0] + (s.length > 1 ? '-' + s.at(-1) : '')) + '.pdf', info: N(s.length) });
      }
      out.files(items, base(f) + '-split.zip');
    }), out.el);
  } },

{ id: 'arrange-pdf', icon: 'layout-grid', kind: 'pdf', keys: 'delete remove pages reorder order organise rotate hatao',
  name: L('Arrange or delete PDF pages', 'PDF के पेज सजाएँ या हटाएँ', 'PDF ke pages sajao ya hatao'),
  desc: L('See all pages; move, turn or delete them.', 'सारे पेज देखें; खिसकाएँ, घुमाएँ या हटाएँ।', 'Saare pages dekho; khiskao, ghumao ya hatao.'),
  run(el) {
    let list = [];
    const grid = h('div.pages'), out = output();
    const p = chooser(async d => {
      list = []; grid.replaceChildren(); out.clear(); if (!d) return;
      for (let i = 1; i <= d.numPages; i++) { const w = (await d.getPage(i)).getViewport({ scale: 1 }).width, c = await draw(d, i, 220 / w); if (p.pdf !== d) return; list.push({ n: i, r: 0, c }); render(); }
    });
    const act = (ic, label, fn, off) => h('button.mini', { type: 'button', disabled: off, 'aria-label': label, onclick: () => { fn(); render(); } }, icon(ic));
    const render = () => grid.replaceChildren(...list.map((g, i) => { g.c.style.transform = 'rotate(' + g.r + 'deg)' + (g.r % 180 ? ' scale(.72)' : ''); return h('div.page', {}, h('div.thumb', {}, g.c), h('b', {}, String(g.n)), h('div.minis', {},
      act('arrow-left', L('Move earlier', 'पहले करें', 'Pehle karo'), () => list.splice(i - 1, 0, list.splice(i, 1)[0]), i === 0),
      act('rotate-cw', L('Turn', 'घुमाएँ', 'Ghumao'), () => { g.r = (g.r + 90) % 360; }),
      act('trash-2', L('Delete', 'हटाएँ', 'Hatao'), () => list.splice(i, 1)),
      act('arrow-right', L('Move later', 'बाद में करें', 'Baad mein karo'), () => list.splice(i + 1, 0, list.splice(i, 1)[0]), i === list.length - 1))); }));
    el.append(p.el, p.info, grid, action(L('Save PDF', 'PDF सेव करें', 'PDF save karo'), async () => {
      const f = p.one, P = await PL(), src = await openPdf(f), d = await P.PDFDocument.create();
      if (!list.length) throw new Oops(L('Keep at least one page.', 'कम से कम एक पेज रखें।', 'Kam se kam ek page rakhiye.'));
      (await d.copyPages(src, list.map(g => g.n - 1))).forEach((x, i) => { x.setRotation(P.degrees((x.getRotation().angle + list[i].r) % 360)); d.addPage(x); });
      await done(out, d, f, '-arranged', N(list.length));
    }), out.el);
  } },

{ id: 'rotate-pdf', icon: 'rotate-cw', kind: 'pdf', keys: 'turn ghumao seedha',
  name: L('Rotate PDF', 'PDF घुमाएँ', 'PDF ghumao'),
  desc: L('Turn all or some pages the right way up.', 'सारे या कुछ पेज सीधे करें।', 'Saare ya kuch pages seedhe karo.'),
  run(el) {
    const out = output(), p = chooser(d => { pages.v = d ? '1-' + d.numPages : ''; }), pages = text(L('Pages', 'पेज', 'Pages'), '', { ph: '1-3, 5' });
    const by = pick(L('Turn', 'कितना घुमाएँ', 'Kitna ghumana hai'), [[90, L('Right 90°', 'दाएँ 90°', 'Right 90°')], [270, L('Left 90°', 'बाएँ 90°', 'Left 90°')], [180, L('Upside down 180°', 'उल्टा 180°', 'Ulta 180°')]]);
    el.append(p.el, p.info, row(by, pages), action(L('Rotate', 'घुमाएँ', 'Ghumao'), async () => { const f = p.one, P = await PL(), d = await openPdf(f); for (const n of new Set(pagesOf(pages.v, d.getPageCount()))) { const g = d.getPage(n - 1); g.setRotation(P.degrees((g.getRotation().angle + Number(by.v)) % 360)); } await done(out, d, f, '-rotated'); }), out.el);
  } },

{ id: 'pdf-page-numbers', icon: 'file-digit', kind: 'pdf', keys: 'number pages numbering sankhya',
  name: L('Add page numbers', 'पेज नंबर डालें', 'Page number daalo'),
  desc: L('Number every page of a PDF.', 'PDF के हर पेज पर नंबर डालें।', 'PDF ke har page par number daalo.'),
  run(el) {
    const p = chooser(), out = output();
    const pos = pick(L('Place', 'जगह', 'Jagah'), [['bc', L('Bottom middle', 'नीचे बीच में', 'Neeche beech mein')], ['br', L('Bottom right', 'नीचे दाएँ', 'Neeche right')], ['tr', L('Top right', 'ऊपर दाएँ', 'Upar right')]]), style = pick(L('Style', 'तरीका', 'Style'), [['1', '1, 2, 3'], ['of', '1 / 10']]), from = num(L('Start from', 'कहाँ से शुरू', 'Kahan se shuru'), 1);
    el.append(p.el, p.info, row(pos, style), from.el, action(L('Add numbers', 'नंबर डालें', 'Number daalo'), async () => {
      const f = p.one, P = await PL(), d = await openPdf(f), font = await d.embedFont(P.StandardFonts.Helvetica), pages = d.getPages(), a = Math.floor(from.v) || 1;
      pages.forEach((g, i) => { const v = seen(g), t = style.v === 'of' ? a + i + ' / ' + (a + pages.length - 1) : String(a + i), w = font.widthOfTextAtSize(t, 11); g.drawText(t, { ...v.at(pos.v === 'bc' ? (v.W - w) / 2 : v.W - w - 30, pos.v === 'tr' ? v.H - 30 : 20), size: 11, font, rotate: P.degrees(v.R) }); });
      await done(out, d, f, '-numbered');
    }), out.el);
  } },

{ id: 'watermark-pdf', icon: 'stamp', kind: 'pdf', keys: 'watermark text copy confidential likho',
  name: L('Watermark PDF', 'PDF पर वॉटरमार्क', 'PDF par watermark'),
  desc: L('Write light text across every page.', 'हर पेज पर हल्के अक्षरों में लिखें।', 'Har page par halke aksharon mein likho.'),
  run(el) {
    const p = chooser(), out = output(), t = text(L('Text', 'क्या लिखना है', 'Kya likhna hai'), 'COPY', { max: 60 }), op = range(L('Strength', 'गहराई', 'Gehrai'), 5, 80, 30, '%'), dir = pick(L('Direction', 'दिशा', 'Disha'), [['45', L('Slanted', 'तिरछा', 'Tirchha')], ['0', L('Straight', 'सीधा', 'Seedha')]]);
    el.append(p.el, p.info, t.el, dir.el, op.el, action(L('Add watermark', 'वॉटरमार्क लगाएँ', 'Watermark lagao'), async () => {
      const f = p.one; if (!t.v.trim()) throw new Oops(L('Write some text first.', 'पहले कुछ लिखें।', 'Pehle kuch likhiye.'));
      const P = await PL(), d = await openPdf(f), font = '700 120px Anek, sans-serif', m = document.createElement('canvas').getContext('2d'); m.font = font;
      const c = paint(Math.ceil(m.measureText(t.v).width) + 20, 190, x => { x.font = font; x.fillStyle = '#444'; x.textBaseline = 'middle'; x.fillText(t.v, 10, 95); }), img = await d.embedPng(await (await encode(c, 'image/png')).arrayBuffer()), a = Number(dir.v) * Math.PI / 180;
      for (const g of d.getPages()) { const v = seen(g), room = a ? Math.hypot(v.W, v.H) * .62 : v.W * .85, w = Math.min(room, v.H * .2 * c.width / c.height), hh = w * c.height / c.width, x = v.W / 2 - (Math.cos(a) * w - Math.sin(a) * hh) / 2, y = v.H / 2 - (Math.sin(a) * w + Math.cos(a) * hh) / 2; g.drawImage(img, { ...v.at(x, y), width: w, height: hh, opacity: op.v / 100, rotate: P.degrees(v.R + Number(dir.v)) }); }
      await done(out, d, f, '-watermark');
    }), out.el);
  } },

{ id: 'sign-pdf', icon: 'pen-line', kind: 'pdf', keys: 'signature sign hastakshar form bharo',
  name: L('Sign PDF', 'PDF पर हस्ताक्षर करें', 'PDF par sign karo'),
  desc: L('Draw your signature or use a photo and place it.', 'हस्ताक्षर बनाएँ या फ़ोटो लें और सही जगह लगाएँ।', 'Signature banao ya photo lo aur sahi jagah lagao.'),
  run(el) {
    let s = null, img = null, at = 0;
    const out = output(), area = h('div'), d = pad();
    async function show() { const n = Math.floor(no.v); if (!p.pdf || !(n >= 1 && n <= p.pdf.numPages)) return; const w = (await p.pdf.getPage(n)).getViewport({ scale: 1 }).width; s = stage(await draw(p.pdf, n, 1000 / w)); at = n; area.replaceChildren(s.el); if (img) place(); }
    const p = chooser(async x => { out.clear(); area.replaceChildren(); s = null; if (x) { no.v = x.numPages; await show(); } });
    const no = num(L('Page number', 'पेज नंबर', 'Page number'), 1, { min: 1 }); no.input.addEventListener('change', show);
    const ph = picker('image', { onpick: async f => { if (f[0]) { img = await toCanvas(f[0], 2e6); place(); } } });
    function place() { if (!s) return; s.drop(); s.setRatio(img.width / img.height); const b = s.add({ x: .55, y: .75, w: .35, h: .1 }); b.node.style.backgroundImage = 'url(' + img.toDataURL() + ')'; b.node.scrollIntoView({ block: 'center', behavior: 'smooth' }); }
    el.append(p.el, p.info, no.el, h('h3', {}, L('Your signature', 'आपके हस्ताक्षर', 'Aapke signature')), d.el, h('div.chips', {}, btn(L('Put on page', 'पेज पर लगाएँ', 'Page par lagao'), () => { if (d.used) { img = d.trimmed(); place(); } }, 'go'), btn(L('Clear', 'मिटाएँ', 'Mitao'), () => d.clear(), '', 'eraser')), h('details', {}, h('summary', {}, L('Use a signature photo instead', 'या हस्ताक्षर की फ़ोटो लगाएँ', 'Ya signature ki photo lagao')), ph.el), area, note(L('Drag the signature to its place. This is a picture of your signature, not a digital certificate.', 'हस्ताक्षर को खिसकाकर सही जगह लाएँ। यह हस्ताक्षर की फ़ोटो है, डिजिटल सर्टिफ़िकेट नहीं।', 'Signature ko khiskakar sahi jagah lao. Yeh signature ki photo hai, digital certificate nahi.')),
      action(L('Save signed PDF', 'साइन की हुई PDF सेव करें', 'Signed PDF save karo'), async () => {
        const f = p.one; if (!img || !s.boxes.length) throw new Oops(L('Make your signature and tap "Put on page".', 'हस्ताक्षर बनाकर "पेज पर लगाएँ" दबाएँ।', 'Signature banakar "Page par lagao" dabaiye.'));
        const P = await PL(), doc = await openPdf(f), g = doc.getPage(at - 1), v = seen(g), b = s.boxes[0], e = await doc.embedPng(await (await encode(img, 'image/png')).arrayBuffer());
        g.drawImage(e, { ...v.at(b.x * v.W, (1 - b.y - b.h) * v.H), width: b.w * v.W, height: b.h * v.H, rotate: P.degrees(v.R) });
        await done(out, doc, f, '-signed');
      }), out.el);
  } },

{ id: 'pdf-to-text', icon: 'letter-text', kind: 'pdf', keys: 'copy extract text txt nikalo',
  name: L('Copy text from PDF', 'PDF से टेक्स्ट निकालें', 'PDF se text nikalo'),
  desc: L('Take out all the words to copy or save.', 'सारे शब्द निकालें, कॉपी या सेव करें।', 'Saare shabd nikalo, copy ya save karo.'),
  run(el) { const p = chooser(), out = output(); el.append(p.el, p.info, action(L('Get text', 'टेक्स्ट निकालें', 'Text nikalo'), async busy => { const f = p.one; out.text((await readText(p.pdf, busy)).map(l => l.map(x => x.t).join('\n')).join('\n\n'), base(f) + '.txt'); }), out.el); } },

{ id: 'text-to-pdf', icon: 'type', keys: 'write likho letter application hindi',
  name: L('Text to PDF', 'टेक्स्ट से PDF', 'Text se PDF'),
  desc: L('Write or paste text and save it as a PDF.', 'लिखें या पेस्ट करें और PDF में सेव करें।', 'Likho ya paste karo aur PDF mein save karo.'),
  run(el) {
    const head = text(L('Heading (optional)', 'शीर्षक (ज़रूरी नहीं)', 'Heading (zaroori nahi)')), t = text(L('Text', 'टेक्स्ट', 'Text'), '', { rows: 10 }), z = pick(L('Letter size', 'अक्षर का साइज़', 'Akshar ka size'), [[12, L('Normal', 'सामान्य', 'Normal')], [10, L('Small', 'छोटा', 'Chhota')], [15, L('Large', 'बड़ा', 'Bada')]]), out = output();
    el.append(head.el, t.el, z.el, action(L('Make PDF', 'PDF बनाएँ', 'PDF banao'), async () => { if (!t.v.trim()) throw new Oops(L('Write some text first.', 'पहले कुछ लिखें।', 'Pehle kuch likhiye.')); out.files([{ blob: await textPdf([...(head.v.trim() ? [{ t: head.v, size: 20, bold: true }, { t: '', size: 8 }] : []), { t: t.v, size: Number(z.v) }]), name: 'text.pdf' }]); }), out.el);
  } },

{ id: 'lock-pdf', icon: 'lock', kind: 'pdf', keys: 'password protect secure lagao',
  name: L('Put a password on PDF', 'PDF पर पासवर्ड लगाएँ', 'PDF par password lagao'),
  desc: L('Only people with the password can open it.', 'पासवर्ड वाला ही खोल पाएगा।', 'Password wala hi khol paayega.'),
  run(el) {
    const p = picker('pdf'), out = output(), a = text(L('New password', 'नया पासवर्ड', 'Naya password'), '', { type: 'password' }), b = text(L('Type it again', 'फिर से लिखें', 'Phir se likhiye'), '', { type: 'password' });
    el.append(p.el, a.el, b.el, note(L('Remember it. Nobody can recover a forgotten password.', 'इसे याद रखें। भूला हुआ पासवर्ड कोई वापस नहीं ला सकता।', 'Ise yaad rakhiye. Bhoola hua password koi wapas nahi la sakta.')), action(L('Lock PDF', 'लॉक करें', 'Lock karo'), async () => {
      const f = p.one; if (a.v.length < 4) throw new Oops(L('Use at least 4 letters or numbers.', 'कम से कम 4 अक्षर या अंक रखें।', 'Kam se kam 4 akshar ya number rakhiye.')); if (a.v !== b.v) throw new Oops(L('The two passwords do not match.', 'दोनों पासवर्ड एक जैसे नहीं हैं।', 'Dono password ek jaise nahi hain.'));
      const d = await openPdf(f); d.encrypt({ userPassword: a.v, ownerPassword: a.v }); await done(out, d, f, '-locked');
    }), out.el);
  } },

{ id: 'unlock-pdf', icon: 'lock-open', kind: 'pdf', keys: 'password remove hatao unlock bank statement aadhaar',
  name: L('Remove PDF password', 'PDF का पासवर्ड हटाएँ', 'PDF ka password hatao'),
  desc: L('You must know the password, like for a bank statement.', 'पासवर्ड पता होना चाहिए, जैसे बैंक स्टेटमेंट का।', 'Password pata hona chahiye, jaise bank statement ka.'),
  run(el) {
    const p = picker('pdf'), out = output(), a = text(L('Password of this PDF', 'इस PDF का पासवर्ड', 'Is PDF ka password'), '', { type: 'password' });
    el.append(p.el, a.el, action(L('Unlock', 'पासवर्ड हटाएँ', 'Password hatao'), async busy => {
      const f = p.one; if (!a.v) throw new Oops(L('Type the password.', 'पासवर्ड लिखें।', 'Password likhiye.'));
      let blob; const pdf = await view(f, a.v);
      try { const P = await PL(), src = await openPdf(f, a.v), d = await P.PDFDocument.create(); (await d.copyPages(src, src.getPageIndices())).forEach(x => d.addPage(x)); blob = await pdfBlob(d); if ((await view(blob)).numPages !== pdf.numPages) throw 0; }
      catch { blob = await pagesAsPhotos(pdf, 170, .85, busy); }
      out.files([{ blob, name: base(f) + '-unlocked.pdf', was: f.size, info: N(pdf.numPages) }]);
    }), out.el);
  } }
].map(t => ({ ...t, cat: 'pdf' }));
