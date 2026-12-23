// PDF helpers used by the PDF tools and the bill maker.
import { L, lib, Oops, paint, encode, zip } from './core.js';

const LOCKED = L('This PDF has a password. Use "Remove PDF password" first.', 'इस PDF में पासवर्ड है। पहले "PDF का पासवर्ड हटाएँ" इस्तेमाल करें।', 'Is PDF mein password hai. Pehle "PDF ka password hatao" use kariye.');
const WRONG = L('That password is not right.', 'यह पासवर्ड सही नहीं है।', 'Yeh password sahi nahi hai.');

export async function PL() { await lib('lib/pdf-lib.min.js'); return window.PDFLib; }
export async function openPdf(file, password) {
  const P = await PL();
  try { return await P.PDFDocument.load(await file.arrayBuffer(), password ? { password } : {}); }
  catch (e) {
    if (/encrypt|password/i.test(e.name + e.message)) throw new Oops(password ? WRONG : LOCKED);
    throw e;
  }
}
export const pdfBlob = async doc => new Blob([await doc.save()], { type: 'application/pdf' });

let engine;
export async function view(file, password) {
  const J = await (engine ||= import('./lib/pdf.min.mjs').then(m => { m.GlobalWorkerOptions.workerSrc = new URL('lib/pdf.worker.min.mjs', document.baseURI).href; return m; }, e => { engine = null; throw e; }));
  try {
    return await J.getDocument({ data: new Uint8Array(await file.arrayBuffer()), password, isEvalSupported: false, standardFontDataUrl: new URL('lib/standard_fonts/', document.baseURI).href }).promise;
  } catch (e) { if (e.name === 'PasswordException') throw new Oops(password ? WRONG : LOCKED); throw e; }
}
export async function draw(pdf, n, scale) {
  const page = await pdf.getPage(n);
  let v = page.getViewport({ scale });
  const k = Math.sqrt(16e6 / (v.width * v.height));
  if (k < 1) v = page.getViewport({ scale: scale * k });
  const c = paint(Math.max(1, Math.round(v.width)), Math.max(1, Math.round(v.height)), null, '#fff');
  await page.render({ canvasContext: c.getContext('2d'), viewport: v, intent: 'print' }).promise;
  page.cleanup();
  return c;
}

// "1-3, 5" → [1,2,3,5]
export function pagesOf(str, total) {
  const out = [];
  for (const part of str.split(',').map(s => s.trim()).filter(Boolean)) {
    const m = part.match(/^(\d+)(?:\s*-\s*(\d+))?$/), a = m && +m[1], b = m && +(m[2] || m[1]);
    if (!m || a < 1 || b < 1 || a > total || b > total) throw new Oops(L('Write pages like 1-3, 5. This PDF has ' + total + ' pages.', 'पेज ऐसे लिखें: 1-3, 5। इस PDF में ' + total + ' पेज हैं।', 'Pages aise likhiye: 1-3, 5. Is PDF mein ' + total + ' pages hain.'));
    for (let i = a; a <= b ? i <= b : i >= b; i += a <= b ? 1 : -1) out.push(i);
  }
  if (!out.length) throw new Oops(L('Write the page numbers, like 1-3, 5.', 'पेज नंबर लिखें, जैसे 1-3, 5।', 'Page number likhiye, jaise 1-3, 5.'));
  return out;
}

// Work in the page as the reader sees it, even when the PDF page is stored turned.
export function seen(page) {
  const b = page.getCropBox(), R = ((page.getRotation().angle % 360) + 360) % 360, side = R % 180 !== 0;
  return {
    W: side ? b.height : b.width, H: side ? b.width : b.height, R,
    at(x, y) { const [a, c] = R === 90 ? [b.width - y, x] : R === 180 ? [b.width - x, b.height - y] : R === 270 ? [y, b.height - x] : [x, y]; return { x: a + b.x, y: c + b.y }; }
  };
}

// Pictures → PDF. size: points [w,h] per page.
export async function picturesPdf(list) {
  const P = await PL(), doc = await P.PDFDocument.create();
  for (const { blob, page, box } of list) {
    const img = await (blob.type === 'image/png' ? doc.embedPng(await blob.arrayBuffer()) : doc.embedJpg(await blob.arrayBuffer()));
    const [w, h] = page, b = box || [0, 0, w, h];
    doc.addPage([w, h]).drawImage(img, { x: b[0], y: b[1], width: b[2], height: b[3] });
  }
  return pdfBlob(doc);
}

export const A4 = [595.28, 841.89];
const PLAIN = /^[\x20-\x7e\u00a0-\u00ff\u2013\u2014\u2018\u2019\u201c\u201d\u2022\u2026\u20ac]*$/;
// Paragraphs [{t, size?, bold?, brk?}] → A4 PDF. Hindi and other scripts are drawn as pictures, so they always look right.
export async function textPdf(paras) {
  const P = await PL(), M = 56, W = A4[0] - 2 * M;
  paras = paras.flatMap(p => p.t.replace(/\t/g, '    ').replace(/\r/g, '').split('\n').map((t, i) => ({ ...p, t, brk: p.brk && i === 0 })));
  const real = paras.every(p => PLAIN.test(p.t));
  const doc = await P.PDFDocument.create();
  const f = real && [await doc.embedFont(P.StandardFonts.Helvetica), await doc.embedFont(P.StandardFonts.HelveticaBold)];
  const K = 200 / 72, ruler = document.createElement('canvas').getContext('2d');
  const font = (s, b) => (b ? 700 : 400) + ' ' + s + 'px Anek, "Noto Sans Devanagari", sans-serif';
  if (!real) await Promise.all([document.fonts.load(font(16), 'कa'), document.fonts.load(font(16, 1), 'कa')]);
  const wide = (t, s, b) => real ? f[b ? 1 : 0].widthOfTextAtSize(t, s) : ((ruler.font = font(100, b)), ruler.measureText(t).width * s / 100);
  const pages = [[]];
  let y = M;
  const put = (t, s, b) => { const lh = s * (real ? 1.4 : 1.6); if (y + lh > A4[1] - M) { pages.push([]); y = M; } pages.at(-1).push([t, y + s, s, b]); y += lh; };
  for (const p of paras) {
    const s = p.size || 12, b = p.bold;
    if (p.brk && pages.at(-1).length) { pages.push([]); y = M; }
    let line = '';
    for (let word of p.t.split(/(?<= )/)) {
      if (line && wide((line + word).trimEnd(), s, b) > W) { put(line.trimEnd(), s, b); line = ''; }
      while (wide(word.trimEnd(), s, b) > W) { let n = word.length; while (n > 1 && wide(word.slice(0, n), s, b) > W) n--; put(word.slice(0, n), s, b); word = word.slice(n); }
      line += word;
    }
    put(line.trimEnd(), s, b);
  }
  if (real) {
    for (const pg of pages) { const q = doc.addPage(A4); for (const [t, yy, s, b] of pg) if (t) q.drawText(t, { x: M, y: A4[1] - yy, size: s, font: f[b ? 1 : 0] }); }
    return pdfBlob(doc);
  }
  const list = [];
  for (const pg of pages) {
    const c = paint(Math.round(A4[0] * K), Math.round(A4[1] * K), x => { x.fillStyle = '#111'; x.scale(K, K); for (const [t, yy, s, b] of pg) { x.font = font(s, b); x.fillText(t, M, yy); } }, '#fff');
    list.push({ blob: await encode(c, 'image/jpeg', 0.88), page: A4 });
  }
  return picturesPdf(list);
}

// Text lines with their size, page by page.
export async function readText(pdf, busy) {
  const pages = [];
  for (let n = 1; n <= pdf.numPages; n++) {
    busy && busy(n + ' / ' + pdf.numPages);
    const page = await pdf.getPage(n), { items } = await page.getTextContent(), lines = [];
    let cur = null;
    for (const it of items) {
      if (it.str) {
        const x = it.transform[4], y = it.transform[5], s = Math.hypot(it.transform[2], it.transform[3]) || it.height || 11;
        if (!cur || Math.abs(cur.y - y) > s * 0.6) { cur = { t: '', y, x, end: x, s: 0 }; lines.push(cur); }
        else if (x - cur.end > s * 1.5 && !/\s$/.test(cur.t)) cur.t += '   ';
        else if (x - cur.end > s * 0.18 && !/\s$/.test(cur.t) && !/^\s/.test(it.str)) cur.t += ' ';
        cur.t += it.str; cur.end = x + it.width; if (it.str.trim()) cur.s = Math.max(cur.s, s);
      }
      if (it.hasEOL) cur = null;
    }
    pages.push(lines.filter(l => l.t.trim()));
    page.cleanup();
  }
  if (!pages.some(p => p.length)) throw new Oops(L('This PDF has no text inside. It is a scan or photo, so the words cannot be taken out.', 'इस PDF में टेक्स्ट नहीं है। यह स्कैन या फ़ोटो है, इसलिए शब्द नहीं निकाले जा सकते।', 'Is PDF mein text nahi hai. Yeh scan ya photo hai, isliye shabd nahi nikal sakte.'));
  return pages;
}
// Join wrapped lines back into paragraphs.
export function paragraphs(pages) {
  const out = [];
  pages.forEach((lines, n) => {
    const right = Math.max(...lines.map(l => l.end), 0), left = Math.min(...lines.map(l => l.x), 0);
    let p = null, prev = null;
    for (const l of lines) {
      const joins = prev && Math.abs(prev.s - l.s) < 0.6 && prev.y - l.y > 0 && prev.y - l.y < l.s * 1.75 && prev.end > left + (right - left) * 0.8 && !/^\s*([•▪●–-]|\d+[.)])\s/.test(l.t) && !/ {3}/.test(l.t + prev.t);
      if (joins) p.t = p.t.trimEnd() + ' ' + l.t.trim();
      else { p = { t: l.t.trim(), size: Math.round(l.s * 2) / 2 || 11, brk: n > 0 && l === lines[0] }; out.push(p); }
      prev = l;
    }
  });
  return out;
}
export async function makeDocx(paras) {
  const x = s => s.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  const body = paras.map(p => { const z = Math.round(Math.min(48, Math.max(8, p.size)) * 2); return '<w:p>' + (p.brk ? '<w:r><w:br w:type="page"/></w:r>' : '') + '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:cs="Nirmala UI"/><w:sz w:val="' + z + '"/><w:szCs w:val="' + z + '"/></w:rPr><w:t xml:space="preserve">' + x(p.t) + '</w:t></w:r></w:p>'; }).join('');
  const H = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>', part = (name, s) => ({ name, blob: new Blob([H + s]) });
  const b = await zip([
    part('[Content_Types].xml', '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>'),
    part('_rels/.rels', '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'),
    part('word/document.xml', '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>' + body + '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="567" w:footer="567" w:gutter="0"/></w:sectPr></w:body></w:document>')
  ]);
  return new Blob([b], { type: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' });
}
export async function readDocx(file) {
  await lib('lib/jszip.min.js');
  const bad = new Oops(L('This Word file could not be read.', 'यह Word फ़ाइल पढ़ी नहीं जा सकी।', 'Yeh Word file padhi nahi ja saki.'));
  let xml;
  try { xml = await (await JSZip.loadAsync(file)).file('word/document.xml').async('string'); } catch { throw bad; }
  const NS = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main', d = new DOMParser().parseFromString(xml, 'application/xml'), out = [];
  const v = (n, tag) => { const e = n.getElementsByTagNameNS(NS, tag)[0]; return e && (e.getAttributeNS(NS, 'val') ?? '1'); };
  for (const p of d.getElementsByTagNameNS(NS, 'p')) {
    let t = '', brk = false;
    for (const n of p.getElementsByTagNameNS(NS, '*')) {
      if (n.closest && n.parentNode.localName === 'tabs') continue;
      if (n.localName === 't') t += n.textContent;
      else if (n.localName === 'tab') t += '\t';
      else if (n.localName === 'br' || n.localName === 'cr') { if (n.getAttributeNS(NS, 'type') === 'page') brk = true; else t += '\n'; }
    }
    const style = v(p, 'pStyle') || '', lvl = style.match(/^(?:heading|title)\s*(\d?)/i), b = v(p, 'b');
    if (p.getElementsByTagNameNS(NS, 'numPr').length) t = '• ' + t;
    out.push({ t, brk, size: Math.min(40, Math.max(6, Number(v(p, 'sz')) / 2 || (lvl ? 22 - 2 * (lvl[1] || 0) : 11))), bold: !!lvl || (b && b !== '0' && b !== 'false') });
  }
  if (!out.some(p => p.t.trim())) throw bad;
  return out;
}

// ---------- smaller PDFs ----------
// Re-saves only the photos inside, so the text stays sharp and selectable.
export async function shrinkPhotos(file, side, q) {
  const P = await PL(), doc = await openPdf(file), N = s => P.PDFName.of(s), { context } = doc;
  for (const [ref, o] of context.enumerateIndirectObjects()) {
    if (!(o instanceof P.PDFRawStream) || o.dict.get(N('Subtype')) !== N('Image') || o.dict.has(N('Decode')) || o.dict.has(N('ImageMask'))) continue;
    let fl = o.dict.lookup(N('Filter'));
    if (fl instanceof P.PDFArray) fl = fl.size() === 1 ? fl.lookup(0) : null;
    if (fl !== N('DCTDecode') || o.contents.length < 15000 || parts(o.contents) === 4) continue;
    let bmp;
    try { bmp = await createImageBitmap(new Blob([o.contents], { type: 'image/jpeg' }), { imageOrientation: 'none' }); } catch { continue; }
    const k = Math.min(1, side / Math.max(bmp.width, bmp.height)), c = paint(Math.max(1, Math.round(bmp.width * k)), Math.max(1, Math.round(bmp.height * k)), (x, w, h) => x.drawImage(bmp, 0, 0, w, h));
    bmp.close();
    const b = await encode(c, 'image/jpeg', q);
    if (b.size >= o.contents.length) continue;
    o.dict.set(N('Width'), P.PDFNumber.of(c.width)); o.dict.set(N('Height'), P.PDFNumber.of(c.height));
    o.dict.set(N('BitsPerComponent'), P.PDFNumber.of(8)); o.dict.set(N('ColorSpace'), N('DeviceRGB')); o.dict.set(N('Filter'), N('DCTDecode')); o.dict.delete(N('DecodeParms'));
    context.assign(ref, P.PDFRawStream.of(o.dict, new Uint8Array(await b.arrayBuffer())));
  }
  return pdfBlob(doc);
}
function parts(a) {  // colour parts in a JPEG: 1, 3 or 4
  for (let i = 2; i < a.length - 9;) { if (a[i] !== 0xff) { i++; continue; } const m = a[i + 1]; if (m >= 0xc0 && m <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(m)) return a[i + 9]; if (m === 0xff) { i++; continue; } i += 2 + (a[i + 2] << 8 | a[i + 3]); }
  return 0;
}
// Every page becomes a picture.
export async function pagesAsPhotos(pdf, dpi, q, busy, tint) {
  const list = [];
  for (let n = 1; n <= pdf.numPages; n++) {
    busy && busy(n + ' / ' + pdf.numPages);
    const v = (await pdf.getPage(n)).getViewport({ scale: 1 }), c = await draw(pdf, n, dpi / 72);
    if (tint) tint(c);
    list.push({ blob: await encode(c, 'image/jpeg', q), page: [v.width, v.height] });
  }
  return picturesPdf(list);
}
export async function shrinkTo(file, max, busy) {
  if (file.size <= max) return { blob: file, same: true };
  let best = null;
  for (const [side, q] of [[2000, .75], [1400, .6], [1000, .45], [700, .35]]) {
    const b = await shrinkPhotos(file, side, q);
    if (b.size <= max) return { blob: b };
    if (!best || b.size < best.size) best = b;
  }
  const pdf = await view(file), N = pdf.numPages, try3 = [...new Set([1, Math.ceil(N / 2), N])];
  for (const [dpi, q] of [[150, .7], [130, .6], [110, .5], [96, .42], [80, .38], [65, .33], [50, .28], [40, .22]]) {
    let s = 0;
    for (const n of try3) s += (await encode(await draw(pdf, n, dpi / 72), 'image/jpeg', q)).size;
    if (s / try3.length * N > max * 1.1 && dpi > 40) continue;
    const b = await pagesAsPhotos(pdf, dpi, q, busy);
    if (b.size <= max) return { blob: b, photo: true };
    if (b.size < best.size) best = b;
  }
  return { blob: best, over: true };
}
