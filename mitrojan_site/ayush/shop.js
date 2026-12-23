// AYUSH Vaidya demo shop: products, cart and checkout (products.html, cart.html, checkout.html).
// DEMO ONLY: prices are dummy, nothing is sold, no payment is taken and nothing typed at
// checkout is saved or sent. The cart (product id -> quantity) lives in this browser only.
//
// To use a real photo, put it in images/ and set photo: 'images/name.jpg' on the product.
// Texts are [English, Hindi, Hinglish].
(function () {
  var KEY = 'ayush.cart';
  var MAX_QTY = 10;
  var DELIVERY = 49, FREE_FROM = 499;

  var CATS = {
    tea: ['Teas & kadha', 'चाय और काढ़ा', 'Chai aur kadha'],
    churna: ['Churna & spices', 'चूर्ण और मसाले', 'Churna aur masale'],
    pantry: ['Ghee & honey', 'घी और शहद', 'Ghee aur shahad'],
    oil: ['Oils', 'तेल', 'Tel'],
    gift: ['Gift kits', 'गिफ़्ट किट', 'Gift kits'],
    sweet: ['Gulkand & laddu', 'गुलकंद और लड्डू', 'Gulkand aur laddu']
  };

  var PRODUCTS = [
    { id: 'tulsi-tea', cat: 'tea', price: 199, shape: 'box', c: ['#2f8f5b', '#d9f6e5'], e: '🍵', photo: '',
      size: ['25 tea bags', '25 टी बैग', '25 tea bags'],
      name: ['Tulsi Ginger Tea', 'तुलसी अदरक चाय', 'Tulsi Adrak Chai'],
      desc: ['A warm everyday cup with tulsi and dried ginger.', 'तुलसी और सोंठ वाली रोज़ की गरम चाय।', 'Tulsi aur sonth wali roz ki garam chai.'] },
    { id: 'kadha', cat: 'tea', price: 179, shape: 'pouch', c: ['#a85a2a', '#ffe5d6'], e: '🌿', photo: '',
      size: ['100 g', '100 ग्राम', '100 g'],
      name: ['Herbal Kadha Mix', 'हर्बल काढ़ा मिक्स', 'Herbal Kadha Mix'],
      desc: ['Dalchini, saunf, elaichi and other kitchen herbs.', 'दालचीनी, सौंफ, इलायची और रसोई की दूसरी चीज़ें।', 'Dalchini, saunf, elaichi aur rasoi ki dusri cheezein.'] },
    { id: 'triphala', cat: 'churna', price: 149, shape: 'jar', c: ['#7a5a2b', '#f5e7cf'], e: '🌰', ask: true, photo: '',
      size: ['100 g', '100 ग्राम', '100 g'],
      name: ['Triphala Churna', 'त्रिफला चूर्ण', 'Triphala Churna'],
      desc: ['Amla, harad and baheda, finely ground.', 'आँवला, हरड़ और बहेड़ा, बारीक पिसा हुआ।', 'Amla, harad aur baheda, baareek pisa hua.'] },
    { id: 'haldi', cat: 'churna', price: 129, shape: 'pouch', c: ['#d98a12', '#fff3c4'], e: '🫚', photo: '',
      size: ['200 g', '200 ग्राम', '200 g'],
      name: ['Haldi Powder', 'हल्दी पाउडर', 'Haldi Powder'],
      desc: ['Plain ground turmeric for daily cooking.', 'रोज़ के खाने के लिए सादी पिसी हल्दी।', 'Roz ke khaane ke liye saadi pisi haldi.'] },
    { id: 'ghee', cat: 'pantry', price: 649, shape: 'jar', c: ['#e0a21b', '#fff3c4'], e: '🧈', photo: '',
      size: ['500 ml', '500 मिली', '500 ml'],
      name: ['Desi Cow Ghee', 'देसी गाय का घी', 'Desi Gaay ka Ghee'],
      desc: ['For rotis, dal and khichdi.', 'रोटी, दाल और खिचड़ी के लिए।', 'Roti, dal aur khichdi ke liye.'] },
    { id: 'honey', cat: 'pantry', price: 349, shape: 'jar', c: ['#c9660a', '#ffe5c2'], e: '🍯', photo: '',
      size: ['350 g', '350 ग्राम', '350 g'],
      name: ['Raw Honey', 'कच्चा शहद', 'Kachcha Shahad'],
      desc: ['Unflavoured honey. Not for babies under 1 year.', 'बिना फ़्लेवर का शहद। 1 साल से छोटे बच्चों को न दें।', 'Bina flavour ka shahad. 1 saal se chhote bachchon ko na dein.'] },
    { id: 'til-oil', cat: 'oil', price: 299, shape: 'bottle', c: ['#8a5a1e', '#fbe9d2'], e: '💆', photo: '',
      size: ['200 ml', '200 मिली', '200 ml'],
      name: ['Til Massage Oil', 'तिल का मालिश तेल', 'Til ka Maalish Tel'],
      desc: ['Sesame oil for abhyanga, the self-massage.', 'अभ्यंग यानी मालिश के लिए तिल का तेल।', 'Abhyanga yaani maalish ke liye til ka tel.'] },
    { id: 'hair-oil', cat: 'oil', price: 249, shape: 'bottle', c: ['#1f6b43', '#d9f6e5'], e: '🌱', photo: '',
      size: ['100 ml', '100 मिली', '100 ml'],
      name: ['Bhringraj Hair Oil', 'भृंगराज हेयर ऑयल', 'Bhringraj Hair Oil'],
      desc: ['A light oil for a weekly head massage.', 'हफ़्ते में एक बार सिर की मालिश के लिए हल्का तेल।', 'Hafte mein ek baar sir ki maalish ke liye halka tel.'] },
    { id: 'gift-kit', cat: 'gift', price: 999, shape: 'gift', c: ['#6c4fd0', '#e9e1ff'], e: '🎁', photo: '',
      size: ['4 items', '4 चीज़ें', '4 items'],
      name: ['Wellness Gift Kit', 'वेलनेस गिफ़्ट किट', 'Wellness Gift Kit'],
      desc: ['Tea, honey, haldi and massage oil in one box.', 'एक डिब्बे में चाय, शहद, हल्दी और मालिश तेल।', 'Ek box mein chai, shahad, haldi aur maalish tel.'] },
    // Coming soon: soon: true shows no price and no cart button. To put one on sale,
    // remove soon and add price: 199 and size: ['250 g', '250 ग्राम', '250 g'].
    { id: 'gulkand', cat: 'sweet', soon: true, shape: 'jar', c: ['#c2416b', '#ffe0ea'], e: '🌹', photo: '',
      name: ['Gulkand', 'गुलकंद', 'Gulkand'],
      desc: ['Sweet rose petal jam.', 'गुलाब की पंखुड़ियों का मीठा जैम।', 'Gulaab ki pankhudiyon ka meetha jam.'] },
    { id: 'amla-murabba', cat: 'sweet', soon: true, shape: 'jar', c: ['#7d9a2c', '#eef7d0'], e: '🟢', photo: '',
      name: ['Amla Murabba', 'आँवला मुरब्बा', 'Amla Murabba'],
      desc: ['Whole amla in sugar syrup.', 'चाशनी में डूबे साबुत आँवले।', 'Chaashni mein doobe saabut amle.'] },
    { id: 'til-laddu', cat: 'sweet', soon: true, shape: 'box', c: ['#b9803a', '#fbe9d2'], e: '🟤', photo: '',
      name: ['Til Laddu', 'तिल के लड्डू', 'Til ke Laddu'],
      desc: ['Sweet sesame laddus.', 'तिल के मीठे लड्डू।', 'Til ke meethe laddu.'] },
    { id: 'methi-laddu', cat: 'sweet', soon: true, shape: 'box', c: ['#8a6a1f', '#fff3c4'], e: '🟡', photo: '',
      name: ['Methi Laddu', 'मेथी के लड्डू', 'Methi ke Laddu'],
      desc: ['Sweet fenugreek laddus.', 'मेथी के मीठे लड्डू।', 'Methi ke meethe laddu.'] }
  ];

  var T = {
    all: ['All', 'सभी', 'Sab'],
    add: ['Add to cart', 'कार्ट में डालें', 'Cart mein daalo'],
    soon: ['Coming soon', 'जल्द आ रहा है', 'Jald aa raha hai'],
    askFirst: ['Ask a Vaidya first', 'पहले वैद्य से पूछें', 'Pehle Vaidya se poochho'],
    less: ['One less: ', 'एक कम: ', 'Ek kam: '],
    more: ['One more: ', 'एक और: ', 'Ek aur: '],
    remove: ['Remove', 'हटाएँ', 'Hatao'],
    added: ['Added to cart: ', 'कार्ट में डाला: ', 'Cart mein daala: '],
    viewCart: ['View cart', 'कार्ट देखें', 'Cart dekho'],
    items: ['Items', 'सामान', 'Saamaan'],
    delivery: ['Delivery', 'डिलीवरी', 'Delivery'],
    free: ['Free', 'मुफ़्त', 'Free'],
    total: ['Total', 'कुल', 'Total'],
    freeHint: ['Add {x} more for free delivery', 'मुफ़्त डिलीवरी के लिए {x} का और सामान डालें', 'Free delivery ke liye {x} ka aur saamaan daalo'],
    eName: ['Please enter a name.', 'कृपया नाम लिखें।', 'Please naam likhiye.'],
    ePhone: ['Please enter a 10-digit mobile number.', 'कृपया 10 अंकों का मोबाइल नंबर लिखें।', 'Please 10 digit ka mobile number likhiye.'],
    eAddr: ['Please enter the address and city.', 'कृपया पता और शहर लिखें।', 'Please pata aur shehar likhiye.'],
    ePin: ['Please enter a 6-digit PIN code.', 'कृपया 6 अंकों का पिन कोड लिखें।', 'Please 6 digit ka PIN code likhiye.'],
    upi: ['UPI', 'UPI', 'UPI'],
    card: ['Debit / credit card', 'डेबिट / क्रेडिट कार्ड', 'Debit / credit card'],
    cod: ['Cash on delivery', 'कैश ऑन डिलीवरी', 'Cash on delivery']
  };

  var $ = function (id) { return document.getElementById(id); };
  var li = function () { return AYUSH.lang === 'hi' ? 1 : AYUSH.lang === 'hinglish' ? 2 : 0; };
  var t = function (key) { return T[key][li()]; };
  var rupees = function (n) { return '₹' + n.toLocaleString('en-IN'); };
  var byId = function (id) { return PRODUCTS.filter(function (p) { return p.id === id; })[0]; };

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }
  function button(cls, text, label, onClick) {
    var b = el('button', cls, text);
    b.type = 'button';
    if (label) b.setAttribute('aria-label', label);
    b.addEventListener('click', onClick);
    return b;
  }

  // ---------- cart ----------
  var memory = {};  // used when the browser blocks storage
  function readCart() {
    var raw = memory;
    try { raw = JSON.parse(localStorage.getItem(KEY)) || {}; } catch (e) {}
    var cart = {};
    PRODUCTS.forEach(function (p) {
      var q = Math.floor(Number(raw[p.id]));
      if (q > 0 && !p.soon) cart[p.id] = Math.min(q, MAX_QTY);
    });
    return cart;
  }
  function setQty(id, qty) {
    var cart = readCart();
    if (qty > 0) cart[id] = Math.min(qty, MAX_QTY); else delete cart[id];
    saveCart(cart);
  }
  function saveCart(cart) {
    memory = cart;
    try { localStorage.setItem(KEY, JSON.stringify(cart)); } catch (e) {}
    document.dispatchEvent(new CustomEvent('ayush:cart', { detail: cart }));
  }
  function totals(cart) {
    var sub = PRODUCTS.reduce(function (s, p) { return s + (cart[p.id] ? cart[p.id] * p.price : 0); }, 0);
    var del = sub === 0 || sub >= FREE_FROM ? 0 : DELIVERY;
    return { sub: sub, delivery: del, total: sub + del };
  }

  // ---------- product pictures (drawn, so every item has one without a photo) ----------
  var SHAPES = {
    jar: function (a) { return '<rect x="62" y="34" width="76" height="20" rx="6" fill="#3b2a1a" opacity=".85"/><path d="M58 62q0-8 8-8h68q8 0 8 8v92q0 14-14 14H72q-14 0-14-14z" fill="' + a + '"/><path d="M66 62h10v98h-4q-6 0-6-6z" fill="#fff" opacity=".25"/><rect x="58" y="84" width="84" height="56" fill="#fffdf6"/>'; },
    bottle: function (a) { return '<rect x="86" y="20" width="28" height="20" rx="5" fill="#3b2a1a" opacity=".85"/><path d="M88 40h24v14q22 8 22 30v72q0 12-12 12H78q-12 0-12-12V84q0-22 22-30z" fill="' + a + '"/><path d="M74 88q0-14 12-20v92h-6q-6 0-6-6z" fill="#fff" opacity=".22"/><rect x="66" y="92" width="68" height="52" fill="#fffdf6"/>'; },
    pouch: function (a) { return '<path d="M56 40h88l6 118q0 10-10 10H60q-10 0-10-10z" fill="' + a + '"/><path d="M56 40h88l1 16H55z" fill="#000" opacity=".16"/><path d="M58 48h84" stroke="#fff" stroke-width="2" stroke-dasharray="5 4" opacity=".7"/><rect x="62" y="80" width="76" height="62" rx="8" fill="#fffdf6"/>'; },
    box: function (a) { return '<path d="M52 56l14-18h80l-14 18z" fill="' + a + '" opacity=".7"/><path d="M132 56l14-18v112l-14 18z" fill="#000" opacity=".28"/><path d="M132 56l14-18v112l-14 18z" fill="' + a + '" opacity=".55"/><rect x="52" y="56" width="80" height="112" fill="' + a + '"/><rect x="60" y="80" width="64" height="64" rx="6" fill="#fffdf6"/>'; },
    gift: function (a) { return '<rect x="44" y="76" width="112" height="92" rx="8" fill="' + a + '"/><rect x="38" y="62" width="124" height="24" rx="6" fill="' + a + '"/><rect x="38" y="62" width="124" height="24" rx="6" fill="#fff" opacity=".18"/><rect x="91" y="62" width="18" height="106" fill="#ffd84d"/><path d="M100 62q-34-4-28-22t28 22q34-4 28-22t-28 22z" fill="none" stroke="#ffd84d" stroke-width="8" stroke-linejoin="round"/>'; }
  };
  function picture(p) {
    var box = el('div', 'pic');
    box.style.background = 'radial-gradient(circle at 50% 38%, #fff, ' + p.c[1] + ' 75%)';
    if (p.photo) {
      var img = el('img');
      img.src = p.photo; img.alt = ''; img.loading = 'lazy';
      box.append(img);
      return box;
    }
    var label = p.shape === 'gift' ? '' : '<text x="' + (p.shape === 'box' ? 92 : 100) + '" y="124" text-anchor="middle" font-size="30">' + p.e + '</text>';
    box.innerHTML = '<svg viewBox="0 0 200 184" aria-hidden="true"><ellipse cx="100" cy="170" rx="62" ry="8" fill="#14302a" opacity=".14"/>' + SHAPES[p.shape](p.c[0]) + label + '</svg>';
    return box;
  }

  // Quantity buttons are rebuilt on every change; put focus back so keyboard users keep their place.
  function stepper(p, qty, key) {
    var name = p.name[li()];
    var w = el('div', 'qty');
    var change = function (d) {
      return function () {
        setQty(p.id, (readCart()[p.id] || 0) + d);
        var again = document.querySelector('[data-f="' + key + (d < 0 ? '-' : '+') + p.id + '"]') || document.querySelector('[data-f="add' + p.id + '"]') || $('cartTitle');
        if (again) again.focus();
      };
    };
    var minus = button('', '−', t('less') + name, change(-1));
    var plus = button('', '+', t('more') + name, change(1));
    minus.dataset.f = key + '-' + p.id;
    plus.dataset.f = key + '+' + p.id;
    plus.disabled = qty >= MAX_QTY;
    w.append(minus, el('b', '', qty), plus);
    return w;
  }

  function summaryRows(box, cart) {
    var sum = totals(cart);
    var row = function (label, value, cls) {
      var r = el('div', 'row ' + (cls || ''));
      r.append(el('span', '', label), el('b', '', value));
      box.append(r);
    };
    row(t('items'), rupees(sum.sub));
    row(t('delivery'), sum.delivery ? rupees(sum.delivery) : t('free'));
    row(t('total'), rupees(sum.total), 'total');
    if (sum.delivery) box.append(el('p', 'note', t('freeHint').replace('{x}', rupees(FREE_FROM - sum.sub))));
  }

  // ---------- products.html ----------
  var grid = $('shopGrid');
  var filter = 'all';
  function renderProducts() {
    var cart = readCart(), i = li();
    var chips = $('shopFilters');
    chips.replaceChildren();
    ['all'].concat(Object.keys(CATS)).forEach(function (c) {
      var b = button('chip', c === 'all' ? t('all') : CATS[c][i], '', function () { filter = c; renderProducts(); document.querySelector('[data-cat="' + c + '"]').focus(); });
      b.dataset.cat = c;
      b.setAttribute('aria-pressed', String(filter === c));
      chips.append(b);
    });
    grid.replaceChildren();
    PRODUCTS.forEach(function (p) {
      if (filter !== 'all' && p.cat !== filter) return;
      var card = el('article', 'card prod');
      var info = el('div', 'info');
      info.append(el('small', '', CATS[p.cat][i] + (p.size ? ' · ' + p.size[i] : '')), el('h3', '', p.name[i]), el('p', '', p.desc[i]));
      if (p.ask) {
        var ask = el('a', 'ask', '🩺 ' + t('askFirst'));
        ask.href = 'consult.html';
        info.append(ask);
      }
      var buy = el('div', 'buy');
      if (p.soon) buy.append(el('b', 'soon', '⏳ ' + t('soon')));
      else buy.append(el('b', 'price', rupees(p.price)));
      if (p.soon) { /* nothing to buy yet */ }
      else if (cart[p.id]) buy.append(stepper(p, cart[p.id], 'p'));
      else {
        var add = button('btn primary', t('add'), t('add') + ': ' + p.name[i], function () {
          setQty(p.id, 1);
          toast(p);
          var plus = document.querySelector('[data-f="p+' + p.id + '"]');
          if (plus) plus.focus();
        });
        add.dataset.f = 'add' + p.id;
        buy.append(add);
      }
      info.append(buy);
      card.append(picture(p), info);
      grid.append(card);
    });
  }
  var toastTimer;
  function toast(p) {
    var box = $('toast');
    box.replaceChildren(el('span', '', '✅ ' + t('added') + p.name[li()]));
    var a = el('a', '', t('viewCart') + ' →');
    a.href = 'cart.html';
    box.append(a);
    box.classList.add('on');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { box.classList.remove('on'); }, 4000);
  }

  // ---------- cart.html ----------
  var lines = $('cartLines');
  function renderCart() {
    var cart = readCart(), i = li();
    var any = Object.keys(cart).length > 0;
    $('cartEmpty').hidden = any;
    $('cartFull').hidden = !any;
    lines.replaceChildren();
    PRODUCTS.forEach(function (p) {
      if (!cart[p.id]) return;
      var row = el('article', 'card line');
      var mid = el('div', 'mid');
      mid.append(el('h3', '', p.name[i]), el('small', '', p.size[i] + ' · ' + rupees(p.price)));
      var ctl = el('div', 'ctl');
      ctl.append(stepper(p, cart[p.id], 'c'), button('link', t('remove'), t('remove') + ': ' + p.name[i], function () { setQty(p.id, 0); $('cartTitle').focus(); }));
      mid.append(ctl);
      row.append(picture(p), mid, el('b', 'price', rupees(p.price * cart[p.id])));
      lines.append(row);
    });
    $('cartSum').replaceChildren();
    summaryRows($('cartSum'), cart);
  }

  // ---------- checkout.html ----------
  var form = $('addrForm');
  var step = 'address', placed = null, errKey = '';
  function renderCheckout() {
    var cart = placed ? placed.cart : readCart(), i = li();
    var any = Object.keys(cart).length > 0;
    $('coEmpty').hidden = any;
    $('coMain').hidden = !any;
    ['address', 'payment', 'done'].forEach(function (s, n) {
      $('step-' + s).hidden = step !== s;
      var dot = $('dot-' + s);
      dot.classList.toggle('on', n <= ['address', 'payment', 'done'].indexOf(step));
      if (step === s) dot.setAttribute('aria-current', 'step'); else dot.removeAttribute('aria-current');
    });
    var list = $('coLines');
    list.replaceChildren();
    PRODUCTS.forEach(function (p) {
      if (!cart[p.id]) return;
      var r = el('div', 'row');
      r.append(el('span', '', p.name[i] + ' × ' + cart[p.id]), el('b', '', rupees(p.price * cart[p.id])));
      list.append(r);
    });
    $('coSum').replaceChildren();
    summaryRows($('coSum'), cart);
    $('addrErr').hidden = !errKey;
    $('addrErr').textContent = errKey ? t(errKey) : '';
    $('payTotal').textContent = rupees(totals(cart).total);
    var f = form.elements;
    $('shipTo').textContent = [f.name.value, f.address.value, f.city.value, f.pin.value].map(function (v) { return v.trim(); }).join(', ');
    if (placed) {
      $('orderNo').textContent = placed.no;
      $('orderPay').textContent = t(placed.pay);
    }
  }
  function goStep(s) {
    step = s;
    renderCheckout();
    var h = $('step-' + s).querySelector('h2');
    h.focus();
    h.scrollIntoView({ block: 'center' });
  }
  function checkAddress() {
    var f = form.elements;
    if (f.name.value.trim().length < 2) return ['eName', f.name];
    if (!/^[6-9]\d{9}$/.test(f.phone.value.trim())) return ['ePhone', f.phone];
    if (f.address.value.trim().length < 5) return ['eAddr', f.address];
    if (f.city.value.trim().length < 2) return ['eAddr', f.city];
    if (!/^[1-9]\d{5}$/.test(f.pin.value.trim())) return ['ePin', f.pin];
    return null;
  }
  if (form) {
    form.addEventListener('submit', function (ev) {
      ev.preventDefault();
      var bad = checkAddress();
      errKey = bad ? bad[0] : '';
      if (bad) { renderCheckout(); bad[1].focus(); return; }
      goStep('payment');
    });
    $('backAddr').addEventListener('click', function () { goStep('address'); });
    $('payForm').addEventListener('submit', function (ev) {
      ev.preventDefault();
      if (placed) return;
      placed = { cart: readCart(), pay: $('payForm').elements.pay.value, no: 'DEMO-' + (1000 + Math.floor(Math.random() * 9000)) };
      saveCart({});
      goStep('done');
    });
  }

  function render() {
    if (grid) renderProducts();
    if (lines) renderCart();
    if (form) renderCheckout();
  }
  document.addEventListener('ayush:lang', render);
  document.addEventListener('ayush:cart', render);
  // Another tab changed the cart.
  window.addEventListener('storage', function (e) { if (e.key === KEY) render(); });
  // Coming back with the browser's Back button can restore an old copy of the page.
  window.addEventListener('pageshow', function (e) { if (e.persisted) render(); });
  render();
})();
