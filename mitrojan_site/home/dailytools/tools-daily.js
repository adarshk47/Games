import { L, h, put, say, lang, num, text, pick, range, tick, date, row, btn, note, picker, action, output, calculator, Oops, toCanvas, paint, encode, zip, save, copy, lib, fmt, rs, kb, today, icon, toast } from './core.js';
import { picturesPdf, A4 } from './pdfkit.js';

const store = { get(k, d) { try { return JSON.parse(localStorage.getItem('dt.' + k)) ?? d; } catch { return d; } }, set(k, v) { try { localStorage.setItem('dt.' + k, JSON.stringify(v)); return true; } catch { toast(L('This phone did not allow saving.', 'इस फ़ोन ने सेव नहीं करने दिया।', 'Is phone ne save nahi karne diya.')); return false; } } };
const days = (a, b) => Math.round((Date.UTC(b.getFullYear(), b.getMonth(), b.getDate()) - Date.UTC(a.getFullYear(), a.getMonth(), a.getDate())) / 864e5);
const nice = d => d.toLocaleDateString(lang() === 'hi' ? 'hi-IN' : 'en-IN', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
const rand = n => { const lim = Math.floor(2 ** 32 / n) * n, a = new Uint32Array(1); do crypto.getRandomValues(a); while (a[0] >= lim); return a[0] % n; };
const D = n => L(fmt(n) + (n === 1 ? ' day' : ' days'), fmt(n) + ' दिन', fmt(n) + ' din');
const calc = o => ({ ...o, cat: 'calc' }), day = o => ({ ...o, cat: 'daily' });

// ---------- numbers in words ----------
const EN1 = ['', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen'], EN10 = ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];
const HI = '|एक|दो|तीन|चार|पाँच|छह|सात|आठ|नौ|दस|ग्यारह|बारह|तेरह|चौदह|पंद्रह|सोलह|सत्रह|अठारह|उन्नीस|बीस|इक्कीस|बाईस|तेईस|चौबीस|पच्चीस|छब्बीस|सत्ताईस|अट्ठाईस|उनतीस|तीस|इकतीस|बत्तीस|तैंतीस|चौंतीस|पैंतीस|छत्तीस|सैंतीस|अड़तीस|उनतालीस|चालीस|इकतालीस|बयालीस|तैंतालीस|चौवालीस|पैंतालीस|छियालीस|सैंतालीस|अड़तालीस|उनचास|पचास|इक्यावन|बावन|तिरपन|चौवन|पचपन|छप्पन|सत्तावन|अट्ठावन|उनसठ|साठ|इकसठ|बासठ|तिरसठ|चौंसठ|पैंसठ|छियासठ|सड़सठ|अड़सठ|उनहत्तर|सत्तर|इकहत्तर|बहत्तर|तिहत्तर|चौहत्तर|पचहत्तर|छिहत्तर|सतहत्तर|अठहत्तर|उनासी|अस्सी|इक्यासी|बयासी|तिरासी|चौरासी|पचासी|छियासी|सत्तासी|अट्ठासी|नवासी|नब्बे|इक्यानवे|बानवे|तिरानवे|चौरानवे|पचानवे|छियानवे|सत्तानवे|अट्ठानवे|निन्यानवे'.split('|');
export function words(n, hi) {
  if (n === 0) return hi ? 'शून्य' : 'zero';
  const two = x => hi ? HI[x] : x < 20 ? EN1[x] : (EN10[Math.floor(x / 10)] + ' ' + EN1[x % 10]).trim();
  const out = [], u = hi ? ['करोड़', 'लाख', 'हज़ार', 'सौ'] : ['crore', 'lakh', 'thousand', 'hundred'];
  if (n >= 1e7) { out.push(words(Math.floor(n / 1e7), hi), u[0]); n %= 1e7; }
  for (const [v, w] of [[1e5, u[1]], [1e3, u[2]], [100, u[3]]]) if (n >= v) { out.push(two(Math.floor(n / v)), w); n %= v; }
  if (n) out.push(two(n));
  return out.join(' ');
}
const cap = s => s.charAt(0).toUpperCase() + s.slice(1);
const rupeeWords = (v, hi) => { const p = Math.round(v * 100), r = Math.floor(p / 100), q = p % 100; return hi ? words(r, 1) + ' रुपये' + (q ? ' ' + words(q, 1) + ' पैसे' : '') + ' मात्र' : cap(words(r)) + ' rupees' + (q ? ' and ' + words(q) + ' paise' : '') + ' only'; };

// ---------- units ----------
const UNITS = {
  len: [L('Length', 'लंबाई', 'Lambai'), { mm: .001, cm: .01, metre: 1, km: 1000, inch: .0254, feet: .3048, 'yard (gaj)': .9144, mile: 1609.344 }],
  wt: [L('Weight', 'वज़न', 'Wazan'), { mg: 1e-6, gram: .001, kg: 1, quintal: 100, tonne: 1000, 'tola (11.66 g)': .0116638038, ounce: .028349523125, pound: .45359237 }],
  area: [L('Land / area', 'ज़मीन / क्षेत्रफल', 'Zameen / area'), { 'sq feet': .09290304, 'sq metre': 1, 'sq yard (gaj)': .83612736, acre: 4046.8564224, hectare: 1e4, 'sq km': 1e6 }],
  temp: [L('Temperature', 'तापमान', 'Temperature'), { '°C': 1, '°F': 1, K: 1 }],
  vol: [L('Liquid', 'तरल', 'Liquid'), { ml: .001, litre: 1, 'cup (250 ml)': .25, 'tablespoon (15 ml)': .015, 'teaspoon (5 ml)': .005, 'gallon (US)': 3.785411784 }],
  speed: [L('Speed', 'रफ़्तार', 'Speed'), { 'km/h': 1 / 3.6, 'm/s': 1, mph: .44704, knot: 1852 / 3600 }],
  data: [L('Phone data', 'डेटा', 'Data'), { KB: 1, MB: 1024, GB: 1024 ** 2, TB: 1024 ** 3 }],
  time: [L('Time', 'समय', 'Samay'), { second: 1, minute: 60, hour: 3600, day: 86400, week: 604800 }]
};
export const convert = (kind, v, a, b) => {
  if (kind !== 'temp') return v * UNITS[kind][1][a] / UNITS[kind][1][b];
  const c = a === '°F' ? (v - 32) * 5 / 9 : a === 'K' ? v - 273.15 : v;
  return b === '°F' ? c * 9 / 5 + 32 : b === 'K' ? c + 273.15 : c;
};

export default [
calc({ id: 'emi-calculator', icon: 'landmark', keys: 'loan home car bike interest kist bank',
  name: L('EMI calculator', 'EMI कैलकुलेटर', 'EMI calculator'), desc: L('Monthly payment for any loan.', 'किसी भी लोन की महीने की किस्त।', 'Kisi bhi loan ki mahine ki kist.'),
  run(el) {
    const p = num(L('Loan amount', 'लोन की रकम', 'Loan ki rakam'), 500000, { unit: '₹', min: 0 }), r = num(L('Interest per year', 'सालाना ब्याज', 'Saalana byaaj'), 9, { unit: '%', min: 0 }), y = num(L('Time', 'समय', 'Samay'), 5, { min: 0 }), u = pick(L('Years or months', 'साल या महीने', 'Saal ya mahine'), [['y', L('Years', 'साल', 'Saal')], ['m', L('Months', 'महीने', 'Mahine')]]);
    el.append(calculator([p, row(y, u), r], () => { const n = Math.round(u.v === 'y' ? y.v * 12 : y.v), i = r.v / 1200; if (!(p.v > 0 && n > 0 && r.v >= 0)) return null; const e = i ? p.v * i * (1 + i) ** n / ((1 + i) ** n - 1) : p.v / n; return [[L('EMI every month', 'हर महीने की EMI', 'Har mahine ki EMI'), rs(Math.round(e)), 1], [L('Total interest', 'कुल ब्याज', 'Kul byaaj'), rs(Math.round(e * n - p.v))], [L('Total you pay', 'कुल भुगतान', 'Kul bhugtaan'), rs(Math.round(e * n))]]; }), note(L('The bank may add fees or round differently.', 'बैंक फ़ीस जोड़ सकता है या थोड़ा अलग गिन सकता है।', 'Bank fees jod sakta hai ya thoda alag gin sakta hai.')));
  } }),
calc({ id: 'interest-calculator', icon: 'trending-up', keys: 'byaj simple compound fd rd sip savings',
  name: L('Interest and savings', 'ब्याज और बचत', 'Byaaj aur bachat'), desc: L('Simple, compound or monthly savings.', 'साधारण, चक्रवृद्धि या हर महीने की बचत।', 'Simple, compound ya har mahine ki bachat.'),
  run(el) {
    const k = pick(L('Type', 'तरीका', 'Type'), [['s', L('Simple interest', 'साधारण ब्याज', 'Simple interest')], ['c', L('Compound interest', 'चक्रवृद्धि ब्याज', 'Compound interest')], ['m', L('Save every month', 'हर महीने बचत', 'Har mahine bachat')]]), p = num(L('Amount', 'रकम', 'Rakam'), 10000, { unit: '₹', min: 0 }), r = num(L('Rate per year', 'सालाना दर', 'Saalana rate'), 7, { unit: '%', min: 0 }), y = num(L('Years', 'साल', 'Saal'), 3, { min: 0 }), f = pick(L('Interest is added', 'ब्याज कब जुड़ता है', 'Byaaj kab judta hai'), [[1, L('Every year', 'हर साल', 'Har saal')], [4, L('Every 3 months', 'हर 3 महीने', 'Har 3 mahine')], [12, L('Every month', 'हर महीने', 'Har mahine')]]);
    el.append(calculator([k, p, row(r, y), f], () => { f.el.hidden = k.v !== 'c'; if (!(p.v > 0 && y.v > 0 && r.v >= 0)) return null; let put = p.v, end; if (k.v === 's') end = p.v * (1 + r.v * y.v / 100); else if (k.v === 'c') end = p.v * (1 + r.v / 100 / f.v) ** (f.v * y.v); else { const n = Math.round(y.v * 12), i = r.v / 1200; put = p.v * n; end = i ? p.v * ((1 + i) ** n - 1) / i * (1 + i) : put; } return [[L('You get', 'आपको मिलेगा', 'Aapko milega'), rs(Math.round(end)), 1], [L('Your money', 'आपका पैसा', 'Aapka paisa'), rs(Math.round(put))], [L('Interest', 'ब्याज', 'Byaaj'), rs(Math.round(end - put))]]; }), note(L('This is only arithmetic at a fixed rate, not advice or a promise.', 'यह तय दर पर सिर्फ़ हिसाब है, सलाह या वादा नहीं।', 'Yeh fixed rate par sirf hisaab hai, salah ya vaada nahi.')));
  } }),
calc({ id: 'gst-calculator', icon: 'receipt-indian-rupee', keys: 'tax cgst sgst bill inclusive exclusive',
  name: L('GST calculator', 'GST कैलकुलेटर', 'GST calculator'), desc: L('Add GST or find it inside a price.', 'GST जोड़ें या दाम के अंदर का GST निकालें।', 'GST jodo ya daam ke andar ka GST nikalo.'),
  run(el) {
    const p = num(L('Price', 'दाम', 'Daam'), 1000, { unit: '₹', min: 0 }), g = num(L('GST rate', 'GST दर', 'GST rate'), 18, { unit: '%', min: 0 }), k = pick(L('This price is', 'यह दाम है', 'Yeh daam hai'), [['x', L('Without GST', 'GST के बिना', 'GST ke bina')], ['i', L('With GST inside', 'GST मिलाकर', 'GST milakar')]]);
    const chips = h('div.chips', {}, [5, 12, 18, 28, 40].map(n => h('button.chip', { type: 'button', onclick: () => { g.v = n; c.run(); } }, n + '%')));
    const c = calculator([p, k, g, chips], () => { if (!(p.v >= 0 && g.v >= 0)) return null; const net = k.v === 'x' ? p.v : p.v / (1 + g.v / 100), t = net * g.v / 100; return [[L('Total with GST', 'GST के साथ कुल', 'GST ke saath total'), rs(net + t), 1], [L('Price without GST', 'GST के बिना दाम', 'GST ke bina daam'), rs(net)], ['GST ' + g.v + '%', rs(t)], ['CGST + SGST', rs(t / 2) + ' + ' + rs(t / 2)]]; });
    el.append(c);
  } }),
calc({ id: 'percentage-calculator', icon: 'percent', keys: 'pratishat increase decrease kitna',
  name: L('Percentage', 'प्रतिशत', 'Percentage'), desc: L('Find a percent, or how much it changed.', 'प्रतिशत निकालें या कितना बदला, जानें।', 'Percent nikalo ya kitna badla, jaano.'),
  run(el) {
    const k = pick(L('Find', 'क्या निकालना है', 'Kya nikalna hai'), [['of', L('A% of B', 'B का A%', 'B ka A%')], ['is', L('A is what % of B', 'A, B का कितना % है', 'A, B ka kitna % hai')], ['ch', L('Change from A to B', 'A से B तक कितना % बदला', 'A se B tak kitna % badla')]]), a = num('A', 20), b = num('B', 500);
    el.append(calculator([k, row(a, b)], () => { const v = k.v === 'of' ? a.v * b.v / 100 : k.v === 'is' ? a.v / b.v * 100 : (b.v - a.v) / Math.abs(a.v) * 100; return Number.isFinite(v) ? [[L('Answer', 'जवाब', 'Jawab'), (k.v === 'ch' && v > 0 ? '+' : '') + fmt(v, 4) + (k.v === 'of' ? '' : '%'), 1]] : null; }));
  } }),
calc({ id: 'discount-calculator', icon: 'tag', keys: 'sale offer off chhoot price',
  name: L('Discount', 'छूट', 'Discount'), desc: L('Final price after one or two discounts.', 'एक या दो छूट के बाद आख़िरी दाम।', 'Ek ya do discount ke baad aakhri daam.'),
  run(el) { const p = num(L('Price', 'दाम', 'Daam'), 1999, { unit: '₹', min: 0 }), a = num(L('Discount', 'छूट', 'Discount'), 20, { unit: '%', min: 0, max: 100 }), b = num(L('Extra discount', 'और छूट', 'Extra discount'), 0, { unit: '%', min: 0, max: 100 }); el.append(calculator([p, row(a, b)], () => { const e = b.v || 0; if (!(p.v >= 0 && a.v >= 0 && a.v <= 100 && e >= 0 && e <= 100)) return null; const f = p.v * (1 - a.v / 100) * (1 - e / 100); return [[L('You pay', 'आपको देना है', 'Aapko dena hai'), rs(f), 1], [L('You save', 'आपकी बचत', 'Aapki bachat'), rs(p.v - f)], [L('Real discount', 'असली छूट', 'Asli discount'), p.v ? fmt((1 - f / p.v) * 100) + '%' : '–']]; })); } }),
calc({ id: 'marks-percentage', icon: 'graduation-cap', keys: 'exam result cgpa school number student',
  name: L('Marks percentage', 'नंबरों का प्रतिशत', 'Marks ka percentage'), desc: L('Percent from marks, or from CGPA.', 'नंबर या CGPA से प्रतिशत।', 'Number ya CGPA se percent.'),
  run(el) { const k = pick(L('I have', 'मेरे पास है', 'Mere paas hai'), [['m', L('Marks', 'नंबर', 'Marks')], ['c', 'CGPA']]), a = num(L('Marks you got', 'मिले नंबर', 'Mile number'), 412, { min: 0 }), b = num(L('Total marks', 'कुल नंबर', 'Kul number'), 500, { min: 1 }), g = num('CGPA', 8.2, { min: 0, max: 10 }), m = num(L('Multiply by', 'इससे गुणा करें', 'Isse guna karo'), 9.5, { min: 1 }), r1 = row(a, b), r2 = row(g, m), n = note(L('9.5 is the old CBSE rule. Your college may use another number.', '9.5 पुराना CBSE नियम है। आपके कॉलेज का नियम अलग हो सकता है।', '9.5 purana CBSE niyam hai. Aapke college ka niyam alag ho sakta hai.')); el.append(calculator([k, r1, r2, n], () => { r1.hidden = k.v !== 'm'; r2.hidden = n.hidden = k.v !== 'c'; const v = k.v === 'm' ? a.v / b.v * 100 : g.v * m.v; return Number.isFinite(v) && v >= 0 ? [[L('Percentage', 'प्रतिशत', 'Percentage'), fmt(v) + '%', 1]] : null; })); } }),
calc({ id: 'unit-converter', icon: 'ruler', keys: 'cm inch feet kg pound gaj acre tola gold celsius km mile litre convert',
  name: L('Unit converter', 'इकाई बदलें', 'Unit converter'), desc: L('Feet, cm, kg, tola, gaj, acre, °C and more.', 'फ़ुट, cm, kg, तोला, गज, एकड़, °C और भी।', 'Feet, cm, kg, tola, gaj, acre, °C aur bhi.'),
  run(el) {
    const k = pick(L('What', 'क्या', 'Kya'), Object.entries(UNITS).map(([i, u]) => [i, u[0]])), v = num(L('Value', 'संख्या', 'Sankhya'), 1), a = pick(L('From', 'इससे', 'Isse'), []), b = pick(L('To', 'इसमें', 'Isme'), []);
    const fill = () => { const u = Object.keys(UNITS[k.v][1]); for (const s of [a, b]) s.input.replaceChildren(...u.map(x => h('option', { value: x }, x))); const d = { len: ['feet', 'cm'], wt: ['kg', 'pound'], area: ['sq yard (gaj)', 'sq feet'], temp: ['°C', '°F'], vol: ['litre', 'ml'], speed: ['km/h', 'mph'], data: ['GB', 'MB'], time: ['hour', 'minute'] }[k.v]; a.v = d[0]; b.v = d[1]; };
    fill(); k.input.addEventListener('change', fill);
    const c = calculator([k, v, row(a, b), h('div.chips', {}, btn(L('Swap', 'उलटें', 'Ulta karo'), () => { const t = a.v; a.v = b.v; b.v = t; c.run(); }, '', 'repeat'))], () => { const r = convert(k.v, v.v, a.v, b.v); return Number.isFinite(r) ? [[fmt(v.v, 6) + ' ' + a.v + ' =', (Math.abs(r) < .001 && r ? r.toPrecision(5) : fmt(r, 5)) + ' ' + b.v, 1]] : null; });
    el.append(c);
  } }),
calc({ id: 'age-calculator', icon: 'cake', keys: 'umar umr birthday dob janam date of birth',
  name: L('Age calculator', 'उम्र कैलकुलेटर', 'Umar calculator'), desc: L('Exact age on any date, for forms too.', 'किसी भी तारीख़ को सही उम्र, फ़ॉर्म के लिए भी।', 'Kisi bhi tareekh ko sahi umar, form ke liye bhi.'),
  run(el) {
    const a = date(L('Date of birth', 'जन्म की तारीख़', 'Janam ki tareekh'), '2000-01-01'), b = date(L('Age on this date', 'इस तारीख़ को उम्र', 'Is tareekh ko umar'), today());
    el.append(calculator([a, b], () => { if (!a.v || !b.v || a.v > b.v) return null; const [y, m, d] = age(a.v, b.v); let nb = new Date(b.v.getFullYear(), a.v.getMonth(), a.v.getDate()); if (nb < b.v) nb = new Date(b.v.getFullYear() + 1, a.v.getMonth(), a.v.getDate()); return [[L('Age', 'उम्र', 'Umar'), L(y + ' years ' + m + ' months ' + d + ' days', y + ' साल ' + m + ' महीने ' + d + ' दिन', y + ' saal ' + m + ' mahine ' + d + ' din'), 1], [L('Total days', 'कुल दिन', 'Kul din'), fmt(days(a.v, b.v))], [L('Next birthday in', 'अगला जन्मदिन', 'Agla birthday'), D(days(b.v, nb))], [L('Born on', 'जन्म का दिन', 'Janam ka din'), nice(a.v)]]; }));
  } }),
calc({ id: 'date-calculator', icon: 'calendar-days', keys: 'days between din difference add tareekh',
  name: L('Days between dates', 'तारीख़ों के बीच दिन', 'Tareekhon ke beech din'), desc: L('Count days, or add days to a date.', 'दिन गिनें या तारीख़ में दिन जोड़ें।', 'Din gino ya tareekh mein din jodo.'),
  run(el) {
    const a = date(L('From', 'इस तारीख़ से', 'Is tareekh se'), today()), b = date(L('To', 'इस तारीख़ तक', 'Is tareekh tak'), today()), n = num(L('Or add this many days to the first date', 'या पहली तारीख़ में इतने दिन जोड़ें', 'Ya pehli tareekh mein itne din jodo'), 90);
    el.append(calculator([row(a, b), n], () => { if (!a.v) return null; const r = [], x = b.v && days(a.v, b.v); if (b.v) r.push([L('Between the dates', 'तारीख़ों के बीच', 'Tareekhon ke beech'), D(Math.abs(x)), 1], [L('In weeks', 'हफ़्तों में', 'Hafton mein'), L(Math.floor(Math.abs(x) / 7) + ' weeks ' + Math.abs(x) % 7 + ' days', Math.floor(Math.abs(x) / 7) + ' हफ़्ते ' + Math.abs(x) % 7 + ' दिन', Math.floor(Math.abs(x) / 7) + ' hafte ' + Math.abs(x) % 7 + ' din')]); if (Math.abs(n.v) < 1e6) { const d = new Date(a.v); d.setDate(d.getDate() + Math.trunc(n.v)); r.push([L('After ' + n.v + ' days', n.v + ' दिन बाद', n.v + ' din baad'), nice(d)]); } return r; }));
  } }),
calc({ id: 'bmi-calculator', icon: 'activity', keys: 'weight height health motapa vajan',
  name: L('BMI calculator', 'BMI कैलकुलेटर', 'BMI calculator'), desc: L('Weight for height, with Indian ranges.', 'लंबाई के हिसाब से वज़न, भारतीय सीमा के साथ।', 'Height ke hisaab se wazan, Indian range ke saath.'),
  run(el) { const w = num(L('Weight', 'वज़न', 'Wazan'), 65, { unit: 'kg', min: 1 }), c = num(L('Height', 'लंबाई', 'Height'), 168, { unit: 'cm', min: 50 }); el.append(calculator([row(w, c)], () => { const m = c.v / 100, b = w.v / m / m; if (!(b > 5 && b < 120)) return null; return [['BMI', fmt(b, 1), 1], [L('Range for Indian adults', 'भारतीय वयस्कों की सीमा', 'Indian adults ki range'), b < 18.5 ? L('Low', 'कम', 'Kam') : b < 23 ? L('Healthy', 'सही', 'Sahi') : b < 25 ? L('Overweight', 'ज़्यादा वज़न', 'Zyada wazan') : L('Obese', 'मोटापा', 'Motapa')], [L('Healthy weight for you', 'आपके लिए सही वज़न', 'Aapke liye sahi wazan'), fmt(18.5 * m * m, 0) + '–' + fmt(22.9 * m * m, 0) + ' kg']]; }), note(L('For adults 18 and over, not during pregnancy. It is a rough guide, not a diagnosis.', '18 साल से ऊपर वालों के लिए, गर्भावस्था में नहीं। यह सिर्फ़ अंदाज़ा है, जाँच नहीं।', '18 saal se upar walon ke liye, pregnancy mein nahi. Yeh sirf andaaza hai, jaanch nahi.'))); } }),
calc({ id: 'split-bill', icon: 'users', keys: 'friends party share baanto tip hisaab',
  name: L('Split a bill', 'बिल बाँटें', 'Bill baanto'), desc: L('How much each person should pay.', 'हर व्यक्ति को कितना देना है।', 'Har kisi ko kitna dena hai.'),
  run(el) { const t = num(L('Bill', 'बिल', 'Bill'), 1200, { unit: '₹', min: 0 }), n = num(L('People', 'लोग', 'Log'), 4, { min: 1 }), p = num(L('Tip', 'टिप', 'Tip'), 0, { unit: '%', min: 0 }); el.append(calculator([t, row(n, p)], () => { const k = Math.floor(n.v), s = t.v * (1 + (p.v || 0) / 100); return t.v >= 0 && k >= 1 ? [[L('Each person pays', 'हर व्यक्ति देगा', 'Har koi dega'), rs(Math.ceil(s / k * 100 - 1e-6) / 100), 1], [L('Total', 'कुल', 'Total'), rs(s)]] : null; })); } }),
calc({ id: 'fuel-cost', icon: 'fuel', keys: 'petrol diesel trip mileage safar gaadi km',
  name: L('Trip fuel cost', 'सफ़र का पेट्रोल खर्च', 'Safar ka petrol kharch'), desc: L('Petrol or diesel money for a journey.', 'सफ़र में पेट्रोल या डीज़ल का खर्च।', 'Safar mein petrol ya diesel ka kharch.'),
  run(el) { const d = num(L('Distance', 'दूरी', 'Doori'), 250, { unit: 'km', min: 0 }), m = num(L('Mileage', 'माइलेज', 'Mileage'), 18, { unit: 'km/l', min: 1 }), p = num(L('Fuel price', 'तेल का दाम', 'Tel ka daam'), 100, { unit: '₹/l', min: 0 }), n = num(L('People sharing', 'बाँटने वाले लोग', 'Baantne wale log'), 1, { min: 1 }), b = tick(L('Going and coming back', 'आना और जाना', 'Aana aur jaana')); el.append(calculator([row(d, m), row(p, n), b], () => { const l = d.v * (b.v ? 2 : 1) / m.v, c = l * p.v; return Number.isFinite(c) && c >= 0 ? [[L('Fuel cost', 'तेल का खर्च', 'Tel ka kharch'), rs(Math.round(c)), 1], [L('Fuel needed', 'कितना तेल', 'Kitna tel'), L(fmt(l) + ' litres', fmt(l) + ' लीटर', fmt(l) + ' litre')], n.v > 1 && [L('Each person', 'हर व्यक्ति', 'Har koi'), rs(Math.ceil(c / n.v))]].filter(Boolean) : null; })); } }),
calc({ id: 'number-to-words', icon: 'hash', keys: 'cheque check amount rupees shabd lakh crore ank',
  name: L('Number to words', 'संख्या शब्दों में', 'Number shabdon mein'), desc: L('Write an amount for a cheque, in lakh and crore.', 'चेक के लिए रकम शब्दों में, लाख-करोड़ में।', 'Cheque ke liye rakam shabdon mein, lakh-crore mein.'),
  run(el) { const n = num(L('Amount', 'रकम', 'Rakam'), 125450, { unit: '₹', min: 0 }), line = v => h('button.words', { type: 'button', onclick: () => copy(v), title: L('Tap to copy', 'कॉपी के लिए टैप करें', 'Copy ke liye tap karo') }, v); el.append(calculator([n], () => n.v >= 0 && n.v < 1e12 ? [[L('Number', 'संख्या', 'Number'), rs(n.v)], ['English', line(rupeeWords(n.v))], ['हिन्दी', line(rupeeWords(n.v, 1))]] : null), note(L('Tap the words to copy them.', 'शब्दों पर टैप करें, कॉपी हो जाएँगे।', 'Shabdon par tap karo, copy ho jayenge.'))); } }),

// ---------- everyday ----------
day({ id: 'make-qr-code', icon: 'qr-code', keys: 'qr generator link wifi upi payment banao',
  name: L('Make a QR code', 'QR कोड बनाएँ', 'QR code banao'), desc: L('For a link, text, Wi-Fi or your UPI.', 'लिंक, टेक्स्ट, Wi-Fi या अपने UPI के लिए।', 'Link, text, Wi-Fi ya apne UPI ke liye.'),
  run(el) {
    const k = pick(L('QR for', 'किसका QR', 'Kiska QR'), [['t', L('Link or text', 'लिंक या टेक्स्ट', 'Link ya text')], ['u', L('Receive money by UPI', 'UPI से पैसे लेना', 'UPI se paise lena')], ['w', 'Wi-Fi'], ['p', L('Phone number', 'फ़ोन नंबर', 'Phone number')]]), out = output();
    const t = text(L('Link or text', 'लिंक या टेक्स्ट', 'Link ya text'), 'https://mitrojan.in/', { rows: 3 }), ph = text(L('Phone number', 'फ़ोन नंबर', 'Phone number'), '', { mode: 'tel' });
    const id = text(L('Your UPI ID', 'आपकी UPI ID', 'Aapki UPI ID'), '', { ph: 'name@bank' }), nm = text(L('Name', 'नाम', 'Naam')), am = num(L('Amount (optional)', 'रकम (ज़रूरी नहीं)', 'Rakam (zaroori nahi)'), null, { unit: '₹', min: 0 });
    const ss = text(L('Wi-Fi name', 'Wi-Fi का नाम', 'Wi-Fi ka naam')), pw = text(L('Wi-Fi password', 'Wi-Fi का पासवर्ड', 'Wi-Fi ka password'));
    const G = { t: [t], p: [ph], u: [id, nm, am], w: [ss, pw] }, sync = () => { for (const g in G) G[g].forEach(f => { f.el.hidden = g !== k.v; }); out.clear(); };
    k.input.addEventListener('change', sync); sync();
    const esc = s => s.replace(/([\\;,:"])/g, '\\$1');
    el.append(k.el, ...Object.values(G).flat().map(f => f.el), action(L('Make QR', 'QR बनाएँ', 'QR banao'), async () => {
      let v = '';
      if (k.v === 't') v = t.v.trim();
      if (k.v === 'p') { v = ph.v.replace(/[^\d+]/g, ''); v = v && 'tel:' + v; }
      if (k.v === 'w') v = ss.v && 'WIFI:T:' + (pw.v ? 'WPA' : 'nopass') + ';S:' + esc(ss.v) + (pw.v ? ';P:' + esc(pw.v) : '') + ';;';
      if (k.v === 'u') { if (!/^[\w.-]{2,}@[a-z][\w.-]+$/i.test(id.v.trim())) throw new Oops(L('Write the UPI ID like name@bank.', 'UPI ID ऐसे लिखें: name@bank', 'UPI ID aise likhiye: name@bank')); v = 'upi://pay?pa=' + encodeURIComponent(id.v.trim()).replace('%40', '@') + '&pn=' + encodeURIComponent(nm.v.trim() || id.v.trim()) + (am.v > 0 ? '&am=' + am.v.toFixed(2) : '') + '&cu=INR'; }
      if (!v) throw new Oops(L('Fill in the box first.', 'पहले बॉक्स भरें।', 'Pehle box bhariye.'));
      await lib('lib/qrcode.js');
      qrcode.stringToBytes = qrcode.stringToBytesFuncs['UTF-8'];
      const q = qrcode(0, 'M');
      try { q.addData(v); q.make(); } catch { throw new Oops(L('This text is too long for a QR code.', 'यह टेक्स्ट QR के लिए बहुत लंबा है।', 'Yeh text QR ke liye bahut lamba hai.')); }
      const n = q.getModuleCount(), z = Math.max(4, Math.floor(1000 / (n + 8))), c = paint((n + 8) * z, (n + 8) * z, x => { x.fillStyle = '#000'; for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) if (q.isDark(i, j)) x.fillRect((j + 4) * z, (i + 4) * z, z, z); }, '#fff');
      out.files([{ blob: await encode(c, 'image/png'), name: 'qr-code.png', info: k.v === 'u' ? L('Send yourself ₹1 to check it before using.', 'इस्तेमाल से पहले ₹1 भेजकर जाँच लें।', 'Use karne se pehle ₹1 bhejkar check kar lijiye.') : null }]);
    }), out.el);
  } }),
day({ id: 'scan-qr-code', icon: 'scan-line', kind: 'image', keys: 'qr reader scanner camera padho',
  name: L('Scan a QR code', 'QR कोड स्कैन करें', 'QR code scan karo'), desc: L('Read a QR with the camera or from a photo.', 'कैमरे से या फ़ोटो से QR पढ़ें।', 'Camera se ya photo se QR padho.'),
  run(el) {
    let stream = null, live = false;
    const video = h('video', { muted: true, playsInline: true, hidden: true }), res = h('div.out', { 'aria-live': 'polite' }), none = L('No QR code was found. Try a clear, close photo.', 'QR कोड नहीं मिला। साफ़ और पास की फ़ोटो लें।', 'QR code nahi mila. Saaf aur paas ki photo lijiye.');
    const stop = () => { live = false; if (stream) stream.getTracks().forEach(t => t.stop()); stream = null; video.hidden = true; put(cam.lastChild, L('Open camera', 'कैमरा खोलें', 'Camera kholo')); };
    const show = v => { const ok = /^https?:\/\//i.test(v) && URL.canParse?.(v) !== false; res.replaceChildren(h('p.scan', {}, v), h('div.acts', {}, btn(L('Copy', 'कॉपी', 'Copy'), () => copy(v), 'go', 'copy'), ok && h('a.btn', { href: v, target: '_blank', rel: 'noopener noreferrer' }, L('Open link', 'लिंक खोलें', 'Link kholo'))), ok ? note(L('Check the address before you open it.', 'खोलने से पहले पता जाँच लें।', 'Kholne se pehle address check kar lijiye.')) : ''); };
    const read = c => { const x = c.getContext('2d'); return jsQR(x.getImageData(0, 0, c.width, c.height).data, c.width, c.height); };
    const p = picker('image', { onpick: async f => { res.replaceChildren(); if (!f[0]) return; stop(); await lib('lib/jsQR.js'); for (const px of [1e6, 3e5, 4e6]) { const src = await toCanvas(f[0], px), r = read(paint(src.width, src.height, x => x.drawImage(src, 0, 0), '#fff')); if (r && r.data) return show(r.data); } res.replaceChildren(h('p.err', {}, none)); } });
    const cam = h('button.btn.go', { type: 'button', onclick: async () => {
      if (stream) return stop();
      res.replaceChildren();
      try {
        await lib('lib/jsQR.js'); stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' } });
        if (!el.isConnected) return stop();
        video.srcObject = stream; video.hidden = false; await video.play(); live = true; put(cam.lastChild, L('Stop camera', 'कैमरा बंद करें', 'Camera band karo'));
        const loop = () => { if (!live) return; if (video.videoWidth) { const k = Math.min(1, 640 / video.videoWidth), r = read(paint(Math.round(video.videoWidth * k), Math.round(video.videoHeight * k), (x, w, hh) => x.drawImage(video, 0, 0, w, hh))); if (r && r.data) { stop(); navigator.vibrate?.(80); return show(r.data); } } setTimeout(loop, 160); };
        loop();
      } catch (e) { stop(); res.replaceChildren(h('p.err', {}, e instanceof Oops ? e.v : L('The camera did not open. Allow the camera, or choose a photo.', 'कैमरा नहीं खुला। कैमरे की अनुमति दें या फ़ोटो चुनें।', 'Camera nahi khula. Camera ki permission dijiye ya photo chuniye.'))); }
    } }, icon('scan-line'), L('Open camera', 'कैमरा खोलें', 'Camera kholo'));
    el.append(h('div.action', {}, cam), video, p.el, res);
    return stop;
  } }),
day({ id: 'bill-maker', icon: 'receipt', keys: 'invoice shop dukaan gst estimate quotation bill banao',
  name: L('Bill maker', 'बिल बनाएँ', 'Bill banao'), desc: L('Make a shop bill or estimate as a PDF.', 'दुकान का बिल या एस्टिमेट PDF में बनाएँ।', 'Dukaan ka bill ya estimate PDF mein banao.'),
  run(el) {
    const S = store.get('shop', {}), out = output(), F = { title: pick(L('Type', 'क्या है', 'Kya hai'), [['Invoice', L('Bill / Invoice', 'बिल', 'Bill / Invoice')], ['Estimate', L('Estimate', 'एस्टिमेट', 'Estimate')], ['Receipt', L('Receipt', 'रसीद', 'Raseed')]]), shop: text(L('Shop or business name', 'दुकान का नाम', 'Dukaan ka naam'), S.shop || ''), addr: text(L('Address and phone', 'पता और फ़ोन', 'Pata aur phone'), S.addr || '', { rows: 2 }), gstin: text(L('GSTIN (optional)', 'GSTIN (ज़रूरी नहीं)', 'GSTIN (zaroori nahi)'), S.gstin || ''), to: text(L('Customer', 'ग्राहक', 'Customer')), no: text(L('Bill number', 'बिल नंबर', 'Bill number'), String(S.next || 1)), on: date(L('Date', 'तारीख़', 'Tareekh'), today()), off: num(L('Discount', 'छूट', 'Discount'), 0, { unit: '₹', min: 0 }), gst: num('GST', 0, { unit: '%', min: 0 }) };
    const list = h('div.items'), sum = h('p.total', { 'aria-live': 'polite' });
    const add = () => { const n = text(L('Item', 'सामान', 'Item')), q = num(L('Qty', 'मात्रा', 'Qty'), 1, { min: 0 }), r = num(L('Rate', 'दर', 'Rate'), null, { min: 0 }), e = h('div.item', {}, n.el, q.el, r.el, h('button.mini', { type: 'button', 'aria-label': L('Remove item', 'सामान हटाएँ', 'Item hatao'), onclick: () => { e.remove(); total(); } }, icon('x'))); e.get = () => ({ n: n.v.trim(), q: q.v, r: r.v }); list.append(e); };
    const items = () => [...list.children].map(e => e.get()).filter(i => i.n && i.q > 0 && i.r >= 0), T = () => { const sub = items().reduce((s, i) => s + i.q * i.r, 0), off = Math.min(F.off.v || 0, sub), tax = (sub - off) * (F.gst.v || 0) / 100; return { sub, off, tax, all: sub - off + tax }; };
    const total = () => put(sum, L('Total: ' + rs(T().all), 'कुल: ' + rs(T().all), 'Total: ' + rs(T().all)));
    add(); add(); total();
    const form = h('div', { oninput: total }, row(F.title, F.no), F.shop.el, F.addr.el, F.gstin.el, row(F.to, F.on), h('h3', {}, L('Items', 'सामान', 'Saamaan')), list, btn(L('Add item', 'सामान जोड़ें', 'Item jodo'), () => add(), '', 'plus'), row(F.off, F.gst), sum);
    el.append(form, action(L('Make PDF', 'PDF बनाएँ', 'PDF banao'), async () => {
      const it = items(), t = T(); if (!F.shop.v.trim()) throw new Oops(L('Write the shop name.', 'दुकान का नाम लिखें।', 'Dukaan ka naam likhiye.')); if (!it.length) throw new Oops(L('Add at least one item with its rate.', 'कम से कम एक सामान और उसकी दर लिखें।', 'Kam se kam ek item aur uska rate likhiye.'));
      await Promise.all(['400', '700'].flatMap(w => [document.fonts.load(w + ' 16px Anek', 'aक')]));
      const K = 200 / 72, per = 20, list = [], R = A4[0] - 45, X = 45;
      for (let a = 0; a < it.length; a += per) {
        const last = a + per >= it.length, c = paint(Math.round(A4[0] * K), Math.round(A4[1] * K), x => {
          x.scale(K, K); const w = (s, px, py, z = 11, b, al = 'left', mw) => { x.font = (b ? 700 : 400) + ' ' + z + 'px Anek, sans-serif'; x.textAlign = al; x.fillText(s, px, py, mw); }, rule = (y, k = .7) => { x.fillRect(X, y, R - X, k); };
          x.fillStyle = '#15173a'; w(F.shop.v.trim(), X, 68, 24, 1, 'left', 330); w(F.title.v.toUpperCase(), R, 66, 16, 1, 'right');
          let y = 86; F.addr.v.trim().split('\n').slice(0, 3).forEach(l => { w(l, X, y, 10.5, 0, 'left', 330); y += 14; }); if (F.gstin.v.trim()) { w('GSTIN: ' + F.gstin.v.trim(), X, y, 10.5); y += 14; }
          w('No. ' + F.no.v, R, 86, 11, 0, 'right'); if (F.on.v) w(F.on.v.toLocaleDateString('en-IN', { day: '2-digit', month: 'short', year: 'numeric' }), R, 101, 11, 0, 'right');
          y = Math.max(y, 118) + 6; rule(y, 1.4); y += 20; if (F.to.v.trim()) { w('To: ' + F.to.v.trim(), X, y, 12, 1, 'left', R - X); y += 20; }
          x.fillStyle = '#eceef6'; x.fillRect(X, y - 6, R - X, 22); x.fillStyle = '#15173a'; y += 9; w('#', X + 6, y, 10.5, 1); w('Item', X + 30, y, 10.5, 1); w('Qty', 385, y, 10.5, 1, 'right'); w('Rate', 465, y, 10.5, 1, 'right'); w('Amount', R - 6, y, 10.5, 1, 'right'); y += 25;
          it.slice(a, a + per).forEach((i, j) => { w(String(a + j + 1), X + 6, y); w(i.n, X + 30, y, 11, 0, 'left', 270); w(fmt(i.q, 3), 385, y, 11, 0, 'right'); w(fmt(i.r), 465, y, 11, 0, 'right'); w(rs(i.q * i.r), R - 6, y, 11, 0, 'right'); x.fillStyle = '#d5d8e6'; rule(y + 7, .5); x.fillStyle = '#15173a'; y += 21; });
          if (!last) return w('Continued on next page', R, y + 8, 10, 0, 'right');
          y += 8; const li = (k, v, b) => { w(k, 465, y, b ? 14 : 11, b, 'right'); w(v, R - 6, y, b ? 14 : 11, b, 'right'); y += b ? 24 : 17; }; if (t.off || t.tax) li('Subtotal', rs(t.sub)); if (t.off) li('Discount', '– ' + rs(t.off)); if (t.tax) li('GST ' + F.gst.v + '%', rs(t.tax)); y += 4; li('Total', rs(t.all), 1); w(rupeeWords(t.all), R - 6, y, 10, 0, 'right', R - X);
        }, '#fff');
        list.push({ blob: await encode(c, 'image/jpeg', .9), page: A4 });
      }
      const n = parseInt(F.no.v, 10); store.set('shop', { shop: F.shop.v, addr: F.addr.v, gstin: F.gstin.v, next: Number.isFinite(n) ? n + 1 : 1 });
      out.files([{ blob: await picturesPdf(list), name: F.title.v.toLowerCase() + '-' + (F.no.v.replace(/[^\w-]/g, '') || '1') + '.pdf' }]);
    }), note(L('Shop details are remembered on this phone only.', 'दुकान की जानकारी सिर्फ़ इसी फ़ोन में याद रहती है।', 'Dukaan ki jaankari sirf isi phone mein yaad rehti hai.')), out.el);
  } }),
day({ id: 'whatsapp-without-saving', icon: 'message-circle', net: true, keys: 'whatsapp direct message number save bina chat',
  name: L('WhatsApp without saving', 'बिना नंबर सेव किए WhatsApp', 'Bina number save kiye WhatsApp'), desc: L('Message a new number directly.', 'नए नंबर पर सीधे मैसेज करें।', 'Naye number par seedhe message karo.'),
  run(el) { const n = text(L('Mobile number', 'मोबाइल नंबर', 'Mobile number'), '', { mode: 'tel', ph: '98765 43210' }), c = text(L('Country code', 'देश का कोड', 'Country code'), '91', { mode: 'numeric' }), m = text(L('Message (optional)', 'मैसेज (ज़रूरी नहीं)', 'Message (zaroori nahi)'), '', { rows: 3 }); el.append(row(c, n), m.el, action(L('Open WhatsApp', 'WhatsApp खोलें', 'WhatsApp kholo'), async () => { const cc = c.v.replace(/\D/g, ''); let d = n.v.replace(/\D/g, '').replace(/^0+/, ''); if (n.v.trim().startsWith('+') || (cc === '91' && d.length === 12 && d.startsWith('91'))) {} else d = cc + d; if (d.length < 9 || d.length > 15 || (cc === '91' && d.startsWith('91') && d.length !== 12)) throw new Oops(L('Check the mobile number.', 'मोबाइल नंबर जाँचें।', 'Mobile number check kariye.')); const a = h('a', { href: 'https://wa.me/' + d + (m.v.trim() ? '?text=' + encodeURIComponent(m.v.trim()) : ''), target: '_blank', rel: 'noopener' }); document.body.append(a); a.click(); a.remove(); }), note(L('Needs internet and WhatsApp on this phone.', 'इंटरनेट और फ़ोन में WhatsApp चाहिए।', 'Internet aur phone mein WhatsApp chahiye.'))); } }),
day({ id: 'notes', icon: 'notebook-pen', keys: 'note likho diary save memo yaad',
  name: L('Notes', 'नोट्स', 'Notes'), desc: L('Write and keep notes on this phone.', 'नोट लिखें और इसी फ़ोन में रखें।', 'Note likho aur isi phone mein rakho.'),
  run(el) {
    let all = store.get('notes', []); const list = h('div.notes');
    const keep = () => store.set('notes', all), draw = () => list.replaceChildren(...all.map(n => { const t = h('textarea', { rows: 5, 'aria-label': L('Note', 'नोट', 'Note'), placeholder: L('Write here…', 'यहाँ लिखें…', 'Yahan likhiye…') }); t.value = n.t; t.addEventListener('input', () => { n.t = t.value; keep(); }); let sure = false; const del = btn(L('Delete', 'हटाएँ', 'Hatao'), () => { if (!sure && n.t.trim()) { sure = true; put(del.lastChild, L('Tap again to delete', 'हटाने के लिए फिर दबाएँ', 'Hatane ke liye phir dabao')); return; } all = all.filter(x => x !== n); keep(); draw(); }, '', 'trash-2'); return h('div.note-card', {}, t, h('div.acts', {}, btn(L('Copy', 'कॉपी', 'Copy'), () => copy(n.t), '', 'copy'), del)); }));
    if (!all.length) all = [{ t: '' }]; draw();
    el.append(h('div.action', {}, btn(L('New note', 'नया नोट', 'Naya note'), () => { all.unshift({ t: '' }); draw(); list.querySelector('textarea').focus(); }, 'go', 'plus')), list, note(L('Saved as you type, only on this phone. Clearing browser data removes them.', 'लिखते ही सेव होता है, सिर्फ़ इसी फ़ोन में। ब्राउज़र का डेटा साफ़ करने पर मिट जाएगा।', 'Likhte hi save hota hai, sirf isi phone mein. Browser ka data clear karne par mit jayega.')));
  } }),
day({ id: 'to-do-list', icon: 'list-checks', keys: 'todo task kaam list grocery saamaan yaad',
  name: L('To-do and shopping list', 'काम और सामान की सूची', 'Kaam aur saamaan ki list'), desc: L('Tick things off as you finish.', 'काम पूरा होते ही टिक करें।', 'Kaam poora hote hi tick karo.'),
  run(el) { let all = store.get('todo', []); const list = h('ul.todo'), t = text(L('Add something', 'कुछ जोड़ें', 'Kuch jodo')), keep = () => { store.set('todo', all); draw(); }; const draw = () => list.replaceChildren(...all.map(i => { const c = tick(i.t, i.d); c.input.addEventListener('change', () => { i.d = c.v; keep(); }); return h('li' + (i.d ? '.done' : ''), {}, c.el, h('button.mini', { type: 'button', 'aria-label': L('Remove', 'हटाएँ', 'Hatao'), onclick: () => { all = all.filter(x => x !== i); keep(); } }, icon('x'))); })); draw(); el.append(h('form.addrow', { onsubmit: e => { e.preventDefault(); if (t.v.trim()) { all.push({ t: t.v.trim(), d: false }); t.v = ''; keep(); } } }, t.el, h('button.btn.go', { type: 'submit' }, L('Add', 'जोड़ें', 'Jodo'))), list, btn(L('Remove finished', 'पूरे हुए हटाएँ', 'Poore hue hatao'), () => { all = all.filter(i => !i.d); keep(); })); } }),
day({ id: 'timer', icon: 'timer', keys: 'countdown alarm cooking study pomodoro',
  name: L('Timer', 'टाइमर', 'Timer'), desc: L('Rings when the time is over.', 'समय पूरा होने पर बजता है।', 'Samay poora hone par bajta hai.'),
  run(el) {
    let end = 0, left = 0, iv = 0, ac = null, ring = 0, lock = null; const face = h('div.clock', { role: 'timer' }), m = num(L('Minutes', 'मिनट', 'Minute'), 5, { min: 0 }), s = num(L('Seconds', 'सेकंड', 'Second'), 0, { min: 0 });
    const want = () => Math.min(359999, Math.max(0, Math.round((m.v || 0) * 60 + (s.v || 0)))) * 1000, show = v => { const t = Math.ceil(v / 1000), hh = Math.floor(t / 3600); face.textContent = (hh ? hh + ':' : '') + String(Math.floor(t / 60) % 60).padStart(2, '0') + ':' + String(t % 60).padStart(2, '0'); };
    const beep = () => { for (let i = 0; i < 3; i++) { const o = ac.createOscillator(), g = ac.createGain(), t = ac.currentTime + i * .25; o.frequency.value = 880; g.gain.setValueAtTime(.35, t); g.gain.exponentialRampToValueAtTime(.001, t + .2); o.connect(g).connect(ac.destination); o.start(t); o.stop(t + .2); } navigator.vibrate?.(300); };
    const L1 = L('Start', 'शुरू', 'Shuru'), quiet = () => { clearInterval(ring); ring = 0; face.classList.remove('ring'); }, halt = () => { clearInterval(iv); iv = 0; lock?.release?.().catch(() => {}); lock = null; put(go, L1); };
    const go = h('button.btn.go', { type: 'button', onclick: async () => { quiet(); if (iv) { left = Math.max(0, end - Date.now()); halt(); return; } const v = left || want(); if (!v) return; ac ||= new (window.AudioContext || window.webkitAudioContext)(); ac.resume(); end = Date.now() + v; left = 0; put(go, L('Pause', 'रोकें', 'Roko')); iv = setInterval(() => { const r = end - Date.now(); show(Math.max(0, r)); if (r <= 0) { halt(); face.classList.add('ring'); beep(); let n = 0; ring = setInterval(() => { if (++n > 20) return quiet(); beep(); }, 1200); } }, 200); lock = await navigator.wakeLock?.request('screen').catch(() => null); if (!iv) { lock?.release?.(); lock = null; } } }, L1);
    const reset = () => { quiet(); halt(); left = 0; show(want()); }; [m, s].forEach(f => f.input.addEventListener('input', () => { if (!iv) reset(); })); show(want());
    el.append(face, h('div.action.two', {}, go, btn(L('Reset', 'फिर से', 'Reset'), reset)), h('div.chips', {}, [1, 3, 5, 10, 15, 25, 30, 60].map(n => h('button.chip', { type: 'button', onclick: () => { m.v = n; s.v = 0; reset(); } }, L(n + ' min', n + ' मिनट', n + ' min')))), row(m, s), note(L('Keep this page open until it rings.', 'बजने तक यह पेज खुला रखें।', 'Bajne tak yeh page khula rakhiye.')));
    return () => { quiet(); halt(); ac?.close(); };
  } }),
day({ id: 'stopwatch', icon: 'clock', keys: 'lap race samay running',
  name: L('Stopwatch', 'स्टॉपवॉच', 'Stopwatch'), desc: L('Count time and mark laps.', 'समय गिनें और लैप लगाएँ।', 'Samay gino aur lap lagao.'),
  run(el) { let t0 = 0, sum = 0, iv = 0, n = 0; const face = h('div.clock', {}, '00:00.0'), laps = h('ol.laps'), now = () => sum + (iv ? Date.now() - t0 : 0), f = v => { const d = Math.floor(v / 100), hh = Math.floor(d / 36000); return (hh ? hh + ':' : '') + String(Math.floor(d / 600) % 60).padStart(2, '0') + ':' + String(Math.floor(d / 10) % 60).padStart(2, '0') + '.' + d % 10; }, S = L('Start', 'शुरू', 'Shuru'); const go = h('button.btn.go', { type: 'button', onclick: () => { if (iv) { sum = now(); clearInterval(iv); iv = 0; put(go, S); } else { t0 = Date.now(); iv = setInterval(() => { face.textContent = f(now()); }, 100); put(go, L('Stop', 'रोकें', 'Roko')); } } }, S); el.append(face, h('div.action.two', {}, go, btn(L('Lap', 'लैप', 'Lap'), () => { if (now()) laps.prepend(h('li', {}, h('b', {}, String(++n)), ' ' + f(now()))); }), btn(L('Reset', 'फिर से', 'Reset'), () => { clearInterval(iv); iv = 0; sum = 0; n = 0; face.textContent = f(0); laps.replaceChildren(); put(go, S); })), laps); return () => clearInterval(iv); } }),
day({ id: 'password-maker', icon: 'key-round', keys: 'password generator strong secure',
  name: L('Strong password maker', 'मज़बूत पासवर्ड बनाएँ', 'Strong password banao'), desc: L('A new password nobody can guess.', 'ऐसा पासवर्ड जो कोई न समझ पाए।', 'Aisa password jo koi guess na kar paaye.'),
  run(el) { const n = range(L('Length', 'लंबाई', 'Length'), 8, 40, 16), a = tick(L('Capital letters A–Z', 'बड़े अक्षर A–Z', 'Bade akshar A–Z'), true), d = tick(L('Numbers', 'अंक', 'Numbers'), true), y = tick(L('Symbols', 'चिह्न', 'Symbols'), true), out = h('div.password', { 'aria-live': 'polite' }); const make = () => { const sets = ['abcdefghijkmnpqrstuvwxyz', a.v && 'ABCDEFGHJKLMNPQRSTUVWXYZ', d.v && '23456789', y.v && '!@#$%&*?-_+='].filter(Boolean), all = sets.join(''), c = sets.map(s => s[rand(s.length)]); while (c.length < n.v) c.push(all[rand(all.length)]); for (let i = c.length - 1; i; i--) { const j = rand(i + 1); [c[i], c[j]] = [c[j], c[i]]; } out.textContent = c.join(''); }; const f = h('div', { oninput: make }, n.el, a.el, d.el, y.el); make(); el.append(out, h('div.action.two', {}, btn(L('Copy', 'कॉपी', 'Copy'), () => copy(out.textContent), 'go', 'copy'), btn(L('New one', 'नया बनाएँ', 'Naya banao'), make, '', 'repeat')), f, note(L('Made on this phone and not saved anywhere.', 'इसी फ़ोन में बनता है, कहीं सेव नहीं होता।', 'Isi phone mein banta hai, kahin save nahi hota.'))); } }),
day({ id: 'word-counter', icon: 'letter-text', keys: 'count characters shabd essay letters',
  name: L('Word counter', 'शब्द गिनें', 'Shabd gino'), desc: L('Count words, letters and lines.', 'शब्द, अक्षर और लाइनें गिनें।', 'Shabd, akshar aur lines gino.'),
  run(el) { const t = text(L('Text', 'टेक्स्ट', 'Text'), '', { rows: 8 }); el.append(calculator([t], () => { const v = t.v, w = v.trim() ? v.trim().split(/\s+/).length : 0, seg = window.Intl?.Segmenter ? [...new Intl.Segmenter().segment(v)].length : [...v].length; return [[L('Words', 'शब्द', 'Shabd'), fmt(w), 1], [L('Letters', 'अक्षर', 'Akshar'), fmt(seg)], [L('Lines', 'लाइनें', 'Lines'), fmt(v ? v.split('\n').length : 0)], [L('Reading time', 'पढ़ने का समय', 'Padhne ka samay'), L(Math.max(w ? 1 : 0, Math.round(w / 200)) + ' min', Math.max(w ? 1 : 0, Math.round(w / 200)) + ' मिनट', Math.max(w ? 1 : 0, Math.round(w / 200)) + ' min')]]; })); } }),
day({ id: 'fix-text', icon: 'wand-sparkles', keys: 'uppercase lowercase capital spaces clean sort duplicate case',
  name: L('Clean up text', 'टेक्स्ट ठीक करें', 'Text theek karo'), desc: L('CAPITALS, small letters, extra spaces, sorting.', 'बड़े-छोटे अक्षर, फालतू जगह, क्रम से लगाना।', 'CAPITAL, small letters, faltu space, sorting.'),
  run(el) { const t = text(L('Text', 'टेक्स्ट', 'Text'), '', { rows: 9 }), old = [], j = (label, f) => h('button.chip', { type: 'button', onclick: () => { old.push(t.v); t.v = f(t.v); } }, label), ln = f => v => f(v.split('\n')).join('\n'); el.append(t.el, h('div.chips', {}, j('CAPITAL', v => v.toUpperCase()), j('small', v => v.toLowerCase()), j('Every Word', v => v.toLowerCase().replace(/(^|[\s"“(-])(\p{L})/gu, (m, a, b) => a + b.toUpperCase())), j('First letter.', v => v.toLowerCase().replace(/(^|[.!?]\s+|\n)(\p{L})/gu, (m, a, b) => a + b.toUpperCase())), j(L('Remove extra spaces', 'फालतू जगह हटाएँ', 'Faltu space hatao'), v => v.replace(/[^\S\n]+/g, ' ').replace(/ ?\n ?/g, '\n').replace(/\n{3,}/g, '\n\n').trim()), j(L('Join lines', 'लाइनें जोड़ें', 'Lines jodo'), v => v.replace(/\s*\n\s*/g, ' ').trim()), j(L('Sort A–Z', 'क्रम से लगाएँ', 'A–Z lagao'), ln(a => a.sort((x, y) => x.localeCompare(y)))), j(L('Remove repeats', 'दोहराव हटाएँ', 'Repeat hatao'), ln(a => [...new Set(a)]))), h('div.action.two', {}, btn(L('Copy', 'कॉपी', 'Copy'), () => copy(t.v), 'go', 'copy'), btn(L('Undo', 'वापस', 'Undo'), () => { if (old.length) t.v = old.pop(); }))); } }),
day({ id: 'read-aloud', icon: 'volume-2', keys: 'text to speech voice bolo suno padho',
  name: L('Read text aloud', 'टेक्स्ट सुनें', 'Text suno'), desc: L('Your phone reads Hindi or English to you.', 'फ़ोन आपको हिन्दी या अंग्रेज़ी पढ़कर सुनाए।', 'Phone aapko Hindi ya English padhkar sunaye.'),
  run(el) { const y = window.speechSynthesis; if (!y) { el.append(h('p.err', {}, L('This browser cannot read aloud.', 'यह ब्राउज़र पढ़कर नहीं सुना सकता।', 'Yeh browser padhkar nahi suna sakta.'))); return; } const t = text(L('Text', 'टेक्स्ट', 'Text'), 'नमस्ते! Hello!', { rows: 7 }), lg = pick(L('Language', 'भाषा', 'Bhasha'), [['auto', L('Automatic', 'अपने आप', 'Apne aap')], ['hi-IN', 'हिन्दी'], ['en-IN', 'English']]), sp = range(L('Speed', 'रफ़्तार', 'Speed'), 5, 18, 10); el.append(t.el, row(lg), sp.el, h('div.action.two', {}, btn(L('Read', 'सुनाएँ', 'Sunao'), () => { y.cancel(); for (const s of t.v.match(/[^.!?।\n]+[.!?।\n]*/g) || []) { if (!s.trim()) continue; const u = new SpeechSynthesisUtterance(s); u.lang = lg.v === 'auto' ? (/[\u0900-\u097f]/.test(s) ? 'hi-IN' : 'en-IN') : lg.v; const v = y.getVoices().find(x => x.lang.replace('_', '-') === u.lang) || y.getVoices().find(x => x.lang.startsWith(u.lang.slice(0, 2))); if (v) u.voice = v; u.rate = sp.v / 10; y.speak(u); } }, 'go', 'play'), btn(L('Stop', 'रोकें', 'Roko'), () => y.cancel())), note(L('Voices come from your phone. Some need internet the first time.', 'आवाज़ आपके फ़ोन की है। कुछ आवाज़ों को पहली बार इंटरनेट चाहिए।', 'Awaaz aapke phone ki hai. Kuch awaazon ko pehli baar internet chahiye.'))); return () => y.cancel(); } }),
day({ id: 'voice-recorder', icon: 'mic', keys: 'audio record awaaz sound',
  name: L('Voice recorder', 'आवाज़ रिकॉर्ड करें', 'Awaaz record karo'), desc: L('Record and save your voice.', 'अपनी आवाज़ रिकॉर्ड करके सेव करें।', 'Apni awaaz record karke save karo.'),
  run(el) {
    let rec = null, st = null, iv = 0; const urls = [], face = h('div.clock', {}, '00:00'), list = h('div.out'), err = h('p.err', { role: 'alert', hidden: true }), S = L('Start recording', 'रिकॉर्डिंग शुरू करें', 'Recording shuru karo');
    const off = () => { clearInterval(iv); st?.getTracks().forEach(t => t.stop()); st = null; rec = null; put(go, S); face.classList.remove('ring'); };
    const go = h('button.btn.go', { type: 'button', onclick: async () => {
      if (rec) return rec.state !== 'inactive' && rec.stop();
      err.hidden = true;
      try { st = await navigator.mediaDevices.getUserMedia({ audio: true }); if (!el.isConnected) return off(); const parts = [], t0 = Date.now(); rec = new MediaRecorder(st); rec.ondataavailable = e => parts.push(e.data); rec.onstop = () => { const type = (rec.mimeType || 'audio/webm').split(';')[0], b = new Blob(parts, { type }), u = URL.createObjectURL(b), name = 'recording-' + new Date().toISOString().slice(0, 16).replace(/[T:]/g, '-') + (type.includes('mp4') ? '.m4a' : type.includes('ogg') ? '.ogg' : '.webm'); urls.push(u); off(); list.prepend(h('div.result.audio', {}, h('audio', { controls: true, src: u }), h('div.meta', {}, h('small', {}, kb(b.size))), h('div.acts', {}, btn(L('Download', 'डाउनलोड', 'Download'), () => save(b, name), '', 'download')))); }; rec.start(); face.classList.add('ring'); put(go, L('Stop', 'रोकें', 'Roko')); iv = setInterval(() => { const s = Math.floor((Date.now() - t0) / 1000); face.textContent = String(Math.floor(s / 60)).padStart(2, '0') + ':' + String(s % 60).padStart(2, '0'); }, 250); }
      catch { off(); err.hidden = false; put(err, L('The microphone did not open. Allow the microphone and try again.', 'माइक नहीं खुला। माइक की अनुमति देकर फिर कोशिश करें।', 'Mic nahi khula. Mic ki permission dekar phir try kariye.')); }
    } }, S);
    el.append(face, h('div.action', {}, go, err), note(L('Download it before you leave this page.', 'पेज छोड़ने से पहले डाउनलोड कर लें।', 'Page chhodne se pehle download kar lijiye.')), list);
    return () => { if (rec) { rec.onstop = null; if (rec.state !== 'inactive') rec.stop(); } off(); urls.forEach(URL.revokeObjectURL); };
  } }),
day({ id: 'pick-random', icon: 'dices', keys: 'coin toss dice number name lucky draw random sikka',
  name: L('Toss, dice or lucky draw', 'टॉस, पासा या लकी ड्रॉ', 'Toss, paasa ya lucky draw'), desc: L('Let chance decide.', 'किस्मत से फ़ैसला करें।', 'Kismat se faisla karo.'),
  run(el) { const k = pick(L('What', 'क्या', 'Kya'), [['c', L('Coin toss', 'सिक्का उछालें', 'Sikka uchhalo')], ['d', L('Dice', 'पासा', 'Paasa')], ['n', L('Number', 'संख्या', 'Number')], ['l', L('Pick a name', 'नाम चुनें', 'Naam chuno')]]), a = num(L('From', 'यहाँ से', 'Yahan se'), 1), b = num(L('To', 'यहाँ तक', 'Yahan tak'), 100), r = row(a, b), names = text(L('Names, one on each line', 'नाम, हर लाइन में एक', 'Naam, har line mein ek'), '', { rows: 5 }), face = h('div.clock', { 'aria-live': 'assertive' }, '?'), sync = () => { r.hidden = k.v !== 'n'; names.el.hidden = k.v !== 'l'; face.textContent = '?'; }; k.input.addEventListener('change', sync); sync(); el.append(k.el, r, names.el, face, action(L('Go', 'चलाएँ', 'Chalao'), async () => { let v; if (k.v === 'c') v = rand(2) ? L('Heads', 'चित', 'Heads') : L('Tails', 'पट', 'Tails'); if (k.v === 'd') v = String(rand(6) + 1); if (k.v === 'n') { const x = Math.ceil(Math.min(a.v, b.v)), y = Math.floor(Math.max(a.v, b.v)); if (!(y >= x && y - x < 4e9)) throw new Oops(L('Write both numbers.', 'दोनों संख्याएँ लिखें।', 'Dono number likhiye.')); v = String(x + rand(y - x + 1)); } if (k.v === 'l') { const n = names.v.split('\n').map(s => s.trim()).filter(Boolean); if (n.length < 2) throw new Oops(L('Write at least 2 names.', 'कम से कम 2 नाम लिखें।', 'Kam se kam 2 naam likhiye.')); v = n[rand(n.length)]; } face.classList.remove('pop'); void face.offsetWidth; face.classList.add('pop'); put(face, v); })); } }),
day({ id: 'make-zip', icon: 'file-archive', kind: 'any', keys: 'zip compress files folder ek saath',
  name: L('Make a ZIP file', 'ZIP फ़ाइल बनाएँ', 'ZIP file banao'), desc: L('Pack many files into one to send.', 'भेजने के लिए कई फ़ाइलें एक में बाँधें।', 'Bhejne ke liye kai files ek mein baandho.'),
  run(el) { const p = picker('any', { multi: true }), n = text(L('ZIP name', 'ZIP का नाम', 'ZIP ka naam'), 'my-files'), out = output(); el.append(p.el, n.el, action(L('Make ZIP', 'ZIP बनाएँ', 'ZIP banao'), async () => { const f = p.need(); out.files([{ blob: await zip(f.map(x => ({ blob: x, name: x.name }))), name: (n.v.trim().replace(/[\\/:*?"<>|]/g, '') || 'files') + '.zip', was: f.reduce((s, x) => s + x.size, 0) }]); }), out.el); } }),
day({ id: 'open-zip', icon: 'package-open', kind: 'zip', keys: 'unzip extract kholo zip open',
  name: L('Open a ZIP file', 'ZIP फ़ाइल खोलें', 'ZIP file kholo'), desc: L('See what is inside and take files out.', 'अंदर क्या है देखें और फ़ाइलें निकालें।', 'Andar kya hai dekho aur files nikalo.'),
  run(el) { const list = h('ul.files'), p = picker('zip', { onpick: async f => { list.replaceChildren(); if (!f[0]) return; await lib('lib/jszip.min.js'); let z; try { z = await JSZip.loadAsync(f[0]); } catch (e) { throw new Oops(/encrypt/i.test(e.message) ? L('This ZIP has a password and cannot be opened here.', 'इस ZIP में पासवर्ड है, यह यहाँ नहीं खुलेगी।', 'Is ZIP mein password hai, yeh yahan nahi khulegi.') : L('This ZIP file is damaged.', 'यह ZIP फ़ाइल खराब है।', 'Yeh ZIP file kharab hai.')); } list.replaceChildren(...Object.values(z.files).filter(x => !x.dir).map(x => h('li', {}, h('span.fname', {}, x.name), btn(L('Take out', 'निकालें', 'Nikalo'), async () => save(await x.async('blob'), x.name.split('/').pop()), '', 'download')))); } }); el.append(p.el, list); } })
];

export function age(a, b) {
  let y = b.getFullYear() - a.getFullYear(), m = b.getMonth() - a.getMonth(), d = b.getDate() - a.getDate();
  if (d < 0) { m--; d += new Date(b.getFullYear(), b.getMonth(), 0).getDate(); if (d < 0) d = 0; }
  if (m < 0) { y--; m += 12; }
  return [y, m, d];
}
