/* طبقة التطبيق: تنحقن فوق الموقع داخل تطبيق الآيفون فقط، والموقع نفسه ما يتغير. */
(function () {
  if (window.__nufaisNative) return;
  window.__nufaisNative = true;
  var P = (window.Capacitor && window.Capacitor.Plugins) || {};
  var LN = P.LocalNotifications, HP = P.Haptics, AU = P.NufaisAudio;
  var SITE = 'https://alnufaisqrn.com/';
  var OFFLINE = location.protocol === 'capacitor:';
  document.documentElement.classList.add('native-app');

  /* ── الاهتزاز: Safari ما يدعم navigator.vibrate فنحوّله لاهتزاز الآيفون ── */
  try {
    Object.defineProperty(navigator, 'vibrate', { configurable: true, value: function (p) {
      if (!HP) return false;
      if (Array.isArray(p)) HP.notification({ type: 'SUCCESS' }).catch(function () {});
      else HP.impact({ style: 'LIGHT' }).catch(function () {});
      return true;
    } });
  } catch (e) {}

  /* ── التذكيرات ── */
  var KEY = 'native_reminders';
  var ITEMS = [
    { k: 'sabah', id: 101, name: 'أذكار الصباح', time: '06:00', url: 'azkar:sabah', body: 'حان وقت أذكار الصباح' },
    { k: 'masa',  id: 102, name: 'أذكار المساء', time: '17:00', url: 'azkar:masa',  body: 'حان وقت أذكار المساء' },
    { k: 'nawm',  id: 103, name: 'أذكار النوم',  time: '22:30', url: 'azkar:nawm',  body: 'لا تنسَ أذكار النوم' },
    { k: 'kahf',  id: 104, name: 'سورة الكهف يوم الجمعة', time: '09:00', url: 'mushaf', body: 'اليوم يوم الجمعة، لا تنسَ سورة الكهف', weekday: 6 }
  ];
  function load() { try { return JSON.parse(localStorage.getItem(KEY) || '{}') || {}; } catch (e) { return {}; } }
  function save(s) { try { localStorage.setItem(KEY, JSON.stringify(s)); } catch (e) {} }
  function stateOf(s, it) { var v = s[it.k] || {}; return { on: !!v.on, time: /^\d\d:\d\d$/.test(v.time) ? v.time : it.time }; }
  function anyOn() { var s = load(); return ITEMS.some(function (it) { return stateOf(s, it).on; }); }

  async function apply(s) {
    await LN.cancel({ notifications: ITEMS.map(function (it) { return { id: it.id }; }) });
    var list = ITEMS.filter(function (it) { return stateOf(s, it).on; }).map(function (it) {
      var t = stateOf(s, it).time.split(':'), on = { hour: +t[0], minute: +t[1] };
      if (it.weekday) on.weekday = it.weekday;
      return { id: it.id, title: it.name, body: it.body, schedule: { on: on, repeats: true }, extra: { url: it.url } };
    });
    if (list.length) await LN.schedule({ notifications: list });
  }
  function toast(m) { if (typeof window._pushToast === 'function') window._pushToast(m); }

  async function change(it, patch) {
    var s = load(), cur = stateOf(s, it);
    if (patch.on) {
      var p = await LN.requestPermissions();
      if (p.display !== 'granted') {
        toast('الإشعارات متوقفة. افتح الإعدادات ← الإشعارات ← النفيس، وفعّل السماح بالإشعارات');
        return render();
      }
    }
    s[it.k] = { on: 'on' in patch ? patch.on : cur.on, time: patch.time || cur.time };
    try { await apply(s); save(s); }
    catch (e) { toast('تعذّر حفظ التذكير، حاول مرة أخرى'); }
    render(); bell();
  }

  var CSS =
    '#pwa-prompt,#join-box{display:none!important}' +
    '#nr-ov{position:fixed;inset:0;z-index:10020;background:rgba(0,0,0,.6);display:none;align-items:flex-end;justify-content:center}' +
    '#nr-ov.open{display:flex}' +
    '#nr{width:100%;max-width:560px;max-height:88vh;overflow:auto;background:#111714;color:#F3E9CF;border-radius:24px 24px 0 0;padding:24px 20px calc(24px + env(safe-area-inset-bottom,0px));font-family:"IBM Plex Sans Arabic",system-ui,sans-serif;font-size:16px;line-height:1.7}' +
    '#nr h2{margin:0;font-family:Alexandria,system-ui,sans-serif;font-size:22px;font-weight:700}' +
    '#nr p{margin:4px 0 16px;color:#B9AE93}' +
    '#nr .r{display:flex;align-items:center;gap:12px;min-height:64px;border-top:1px solid rgba(217,180,95,.18)}' +
    '#nr .r label{flex:1}' +
    '#nr input[type=time]{min-height:44px;min-width:96px;background:#18201C;color:#F3E9CF;border:1px solid rgba(217,180,95,.3);border-radius:10px;font:inherit;padding:0 10px;color-scheme:dark}' +
    '#nr input[type=checkbox]{-webkit-appearance:none;appearance:none;position:relative;width:52px;height:32px;flex:none;border-radius:999px;background:#39423d;margin:0;transition:background .2s}' +
    '#nr input[type=checkbox]:before{content:"";position:absolute;top:3px;inset-inline-start:3px;width:26px;height:26px;border-radius:50%;background:#fff;transition:inset-inline-start .2s}' +
    '#nr input[type=checkbox]:checked{background:#1E7A5C}' +
    '#nr input[type=checkbox]:checked:before{inset-inline-start:23px}' +
    '#nr :focus-visible,#nr-off :focus-visible{outline:2px solid #F2D893;outline-offset:2px}' +
    '#nr .done{width:100%;min-height:52px;margin-top:16px;border:0;border-radius:999px;background:#D9B45F;color:#14110B;font:inherit;font-weight:700}' +
    '#nr-off{position:fixed;inset-inline:12px;bottom:calc(74px + env(safe-area-inset-bottom,0px));z-index:9000;display:flex;align-items:center;gap:12px;background:#18201C;color:#F3E9CF;border:1px solid rgba(217,180,95,.35);border-radius:16px;padding:10px 16px;font:16px/1.6 "IBM Plex Sans Arabic",system-ui,sans-serif}' +
    '#nr-off span{flex:1}#nr-off button{min-height:44px;padding:0 16px;border:0;border-radius:999px;background:#D9B45F;color:#14110B;font:inherit;font-weight:700}' +
    '.nr-list{position:fixed;inset:0;z-index:10020;background:rgba(0,0,0,.6);display:flex;align-items:flex-end;justify-content:center}' +
    '.nr-list>div{width:100%;max-width:560px;max-height:80vh;overflow:auto;background:#111714;color:#F3E9CF;border-radius:24px 24px 0 0;padding:24px 20px calc(24px + env(safe-area-inset-bottom,0px));font:16px/1.7 "IBM Plex Sans Arabic",system-ui,sans-serif}' +
    '.nr-list h2{margin:0;font-size:22px}.nr-list p{margin:4px 0 16px;color:#B9AE93}' +
    '.nr-list .it{display:block;width:100%;min-height:64px;padding:8px 0;text-align:start;background:none;border:0;border-top:1px solid rgba(217,180,95,.18);color:inherit;font:inherit}.nr-list .it b,.nr-list .it small{display:block}.nr-list small{color:#B9AE93;font-size:14px}' +
    '.nr-list .done{width:100%;min-height:52px;margin-top:16px;border:0;border-radius:999px;background:#D9B45F;color:#14110B;font:inherit;font-weight:700}' +
    '#na{font-family:"IBM Plex Sans Arabic",system-ui,sans-serif;color:#F3E9CF}#na [hidden]{display:none!important}#na button{background:none;border:0;color:inherit;font:inherit;padding:0}#na svg{width:24px;height:24px;display:block;margin:auto}' +
    '#na .mini{position:fixed;inset-inline:8px;bottom:calc(70px + env(safe-area-inset-bottom,0px));z-index:9001;display:flex;align-items:center;gap:4px;min-height:60px;padding:4px 8px;background:#18201C;border:1px solid rgba(217,180,95,.35);border-radius:16px}' +
    '#na .mini .open{flex:1;min-width:0;text-align:start;padding:4px 8px}#na .mini b,#na .mini small{display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}#na .mini b{font-size:16px}#na .mini small{font-size:14px;color:#B9AE93}' +
    '#na .mini .tg,#na .mini .cl{width:44px;height:44px;flex:none;color:#F2D893}' +
    '#na .full{position:fixed;inset:0;z-index:10010;display:flex;flex-direction:column;align-items:center;justify-content:center;background:linear-gradient(180deg,#123a2c,#0A0E0C 65%);padding:calc(64px + env(safe-area-inset-top,0px)) 24px calc(24px + env(safe-area-inset-bottom,0px));text-align:center}' +
    '#na .fold{position:absolute;top:calc(8px + env(safe-area-inset-top,0px));inset-inline-start:12px;width:48px;height:48px}' +
    '#na .full img{width:min(72vw,38vh);aspect-ratio:1;object-fit:cover;border-radius:24px;border:1px solid rgba(217,180,95,.4)}' +
    '#na h2{margin:24px 0 4px;font-family:Alexandria,system-ui,sans-serif;font-size:22px;line-height:1.6}#na .full p{margin:0;min-height:28px;color:#B9AE93}' +
    '#na input{width:100%;max-width:480px;height:44px;margin:12px 0 0;accent-color:#D9B45F}#na .tm{width:100%;max-width:480px;display:flex;justify-content:space-between;font-size:14px;color:#B9AE93}' +
    '#na .ct{display:flex;align-items:center;gap:32px;margin:16px 0 24px}#na .ct button{width:56px;height:56px}#na .ct .big{width:76px;height:76px;border-radius:50%;background:#D9B45F;color:#14110B}#na .ct .big svg{width:34px;height:34px}#na button:disabled{opacity:.35}' +
    '#na .ex{display:flex;flex-wrap:wrap;justify-content:center;gap:8px}#na .ex button{min-height:44px;padding:0 16px;border:1px solid rgba(217,180,95,.35);border-radius:999px}' +
    '#na :focus-visible,.nr-list :focus-visible{outline:2px solid #F2D893;outline-offset:2px}' +
    '#push-toast{z-index:10030!important;bottom:calc(84px + env(safe-area-inset-bottom,0px))!important}body.na-on #push-toast{bottom:calc(146px + env(safe-area-inset-bottom,0px))!important}' +
    'body.na-on #nr-off{bottom:calc(140px + env(safe-area-inset-bottom,0px))}' +
    '@media (prefers-reduced-motion:reduce){#nr input[type=checkbox],#nr input[type=checkbox]:before{transition:none}}';

  function build() {
    var st = document.createElement('style'); st.textContent = CSS; document.head.appendChild(st);
    var ov = document.createElement('div'); ov.id = 'nr-ov';
    ov.innerHTML = '<div id="nr" role="dialog" aria-modal="true" aria-labelledby="nr-t"><h2 id="nr-t">التذكيرات</h2><p>اختر ما تريد التذكير به ووقته.</p>' +
      ITEMS.map(function (it) {
        return '<div class="r" data-k="' + it.k + '"><label for="nr-' + it.k + '">' + it.name + '</label>' +
          '<input type="time" aria-label="وقت ' + it.name + '"><input type="checkbox" role="switch" id="nr-' + it.k + '"></div>';
      }).join('') + '<button class="done" type="button">تم</button></div>';
    document.body.appendChild(ov);
    ov.addEventListener('click', function (e) { if (e.target === ov || e.target.className === 'done') ov.classList.remove('open'); });
    ITEMS.forEach(function (it) {
      var r = ov.querySelector('[data-k=' + it.k + ']');
      r.querySelector('[type=checkbox]').addEventListener('change', function (e) { change(it, { on: e.target.checked }); });
      r.querySelector('[type=time]').addEventListener('change', function (e) { if (e.target.value) change(it, { time: e.target.value }); });
    });
    render();
  }
  function render() {
    var s = load();
    ITEMS.forEach(function (it) {
      var r = document.querySelector('#nr [data-k=' + it.k + ']'), v = stateOf(s, it); if (!r) return;
      r.querySelector('[type=checkbox]').checked = v.on; r.querySelector('[type=time]').value = v.time;
    });
  }
  function bell() {
    var b = document.getElementById('xa-bell'); if (!b) return;
    var on = anyOn(); b.classList.toggle('on', on); b.setAttribute('aria-label', on ? 'التذكيرات مفعّلة' : 'التذكيرات');
  }
  function openReminders() { render(); document.getElementById('nr-ov').classList.add('open'); }

  function go(url) {
    var p = String(url || '').split(':');
    if (!document.getElementById('page-' + p[0])) return;
    if (window.introSkip) window.introSkip();
    window.showPage(p[0]);
    if (p[0] === 'azkar' && p[1]) window.showZTab(p[1]);
  }


  /* ── المشغّل الصوتي ── */
  // audio.json: { "base": "https://…/", "items": { "<id>": "file.m4a" } }
  var manifest = { base: '', items: {} }, saved = {}, cur = {}, tracks = [], dragging = false, busy = {};
  function loadManifest() {
    var get = OFFLINE ? Promise.reject() : fetch('/audio.json', { cache: 'no-cache' }).then(function (r) { if (!r.ok) throw 0; return r.json(); });
    get.then(function (m) { if (m && m.items) manifest = m; }).catch(function () {});
    refreshSaved();
  }
  function refreshSaved() {
    if (!AU) return Promise.resolve();
    return AU.downloads().then(function (r) { saved = {}; r.items.forEach(function (t) { saved[t.id] = t; }); paint(); }).catch(function () {});
  }
  function urlOf(id) { var f = manifest.items[id]; return f ? manifest.base + f : (saved[id] ? saved[id].url : ''); }
  function relabel(root) {
    var w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT), n;
    while ((n = w.nextNode())) if (n.nodeValue.trim() === '▶ يوتيوب') n.nodeValue = '▶ استمع';
  }
  function openAudio(id, title, tag, queue, qi, favKey) {
    if (!AU) return;
    if (!urlOf(id)) { toast(OFFLINE ? 'هذا المقطع غير محمّل. اتصل بالإنترنت أو افتح تنزيلاتك' : 'الصوت لهذا المقطع غير متوفر حالياً'); return; }
    var q = queue && queue.length ? queue : [{ id: id, title: title, tag: tag }];
    tracks = q.filter(function (x) { return urlOf(x.id); }).map(function (x) {
      return { id: x.id, url: urlOf(x.id), title: x.title || 'تلاوة', tag: x.tag || x.rwaya || tag || '', favId: x.favId };
    });
    var i = Math.max(0, tracks.findIndex(function (x) { return x.id === id; }));
    window._ytFavKey = favKey || 'favs_featured';
    lastId = '';
    AU.setQueue({ items: tracks, index: i }).then(function (s) { onState(s); expand(true); })
      .catch(function () { toast('تعذّر تشغيل الصوت، حاول مرة أخرى'); });
  }
  var lastId = '';
  function onState(s) {
    cur = s;
    if (s.id && s.id !== lastId) {
      lastId = s.id;
      var t = tracks[s.index] || {};
      var su = window._ytFavKey === 'favs' && !t.favId && ALL_SURAHS.find(function (x) { return _ytIdFromUrl(x.src) === s.id; });
      window._ytFavId = t.favId || (su ? su.num : s.id);
      try { localStorage.setItem('lastPlayed', JSON.stringify({ yt: s.id, title: t.title, tag: t.tag, fav: window._ytFavKey, queue: tracks, idx: s.index })); } catch (e) {}
      if (window.showLastPlayed) window.showLastPlayed();
    }
    if (s.failed) toast('تعذّر تشغيل المقطع. تأكد من الاتصال بالإنترنت');
    paint();
  }
  function fmt(x) {
    x = Math.max(0, Math.floor(x || 0)); var h = Math.floor(x / 3600), m = Math.floor(x / 60) % 60, s = x % 60;
    var t = (h ? h + ':' + (m < 10 ? '0' : '') : '') + m + ':' + (s < 10 ? '0' : '') + s;
    return t.replace(/\d/g, function (d) { return '٠١٢٣٤٥٦٧٨٩'[d]; });
  }
  var I = {
    play: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M7 4l13 8-13 8z"/></svg>',
    pause: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M6 5h4v14H6zM14 5h4v14h-4z"/></svg>',
    next: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M5 5l10 7-10 7zM16 5h3v14h-3z"/></svg>',
    prev: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M19 5L9 12l10 7zM5 5h3v14H5z"/></svg>',
    down: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 9l6 6 6-6"/></svg>',
    x: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M6 6l12 12M18 6L6 18"/></svg>'
  };
  var pl;
  function buildPlayer() {
    pl = document.createElement('div'); pl.id = 'na';
    pl.innerHTML =
      '<div class="mini" hidden><button class="open" type="button"><b></b><small></small></button><button class="tg" type="button"></button><button class="cl" type="button" aria-label="إيقاف وإغلاق">' + I.x + '</button></div>' +
      '<div class="full" role="dialog" aria-modal="true" aria-label="المشغّل" hidden><button class="fold" type="button" aria-label="تصغير المشغّل">' + I.down + '</button>' +
      '<img src="/sheikh.jpg" alt=""><h2></h2><p></p>' +
      '<input type="range" min="0" max="1000" value="0" dir="ltr" aria-label="موضع التلاوة"><div class="tm" dir="ltr"><span></span><span></span></div>' +
      '<div class="ct" dir="ltr"><button class="pv" type="button" aria-label="السابق">' + I.prev + '</button><button class="tg big" type="button"></button><button class="nx" type="button" aria-label="التالي">' + I.next + '</button></div>' +
      '<div class="ex"><button class="fv" type="button"></button><button class="dl" type="button"></button><button class="rt" type="button"></button></div></div>';
    document.body.appendChild(pl);
    var on = function (c, f) { pl.querySelectorAll(c).forEach(function (b) { b.addEventListener('click', f); }); };
    on('.open', function () { expand(true); }); on('.fold', function () { expand(false); });
    on('.tg', function () { AU.toggle().then(onState); }); on('.nx', function () { AU.next().then(onState); }); on('.pv', function () { AU.previous().then(onState); });
    on('.cl', function () { AU.stop().then(function (s) { lastId = ''; onState(s); }); });
    on('.fv', function () { window._toggleFavItem(window._ytFavKey, window._ytFavId); window._refreshStarUI(window._ytFavKey, window._ytFavId); paint(); });
    on('.rt', function () { var r = [1, 1.25, 1.5, 0.75]; AU.setRate({ rate: r[(r.indexOf(cur.rate) + 1) % r.length] }).then(onState); });
    on('.dl', function () {
      var t = tracks[cur.index], id = t && t.id; if (!t || busy[id]) return;
      if (saved[id]) { if (confirm('هل تريد حذف هذا المقطع من تنزيلاتك؟')) AU.removeDownload({ id: id }).then(refreshSaved); return; }
      busy[id] = 1; paint();
      AU.download({ id: id, url: t.url, title: t.title, tag: t.tag }).then(function () { toast('اكتمل التنزيل، ويمكنك الاستماع دون إنترنت'); })
        .catch(function () { toast('لم يكتمل التنزيل، حاول مرة أخرى'); }).then(function () { delete busy[id]; return refreshSaved(); }).then(paint);
    });
    var r = pl.querySelector('input');
    r.addEventListener('input', function () { dragging = true; pl.querySelector('.tm span').textContent = fmt(r.value / 1000 * cur.duration); });
    r.addEventListener('change', function () { AU.seek({ time: r.value / 1000 * cur.duration }).then(function (s) { dragging = false; onState(s); }); });
    if (AU) { AU.addListener('state', onState); AU.getState().then(onState).catch(function () {}); }
    var g = document.getElementById('more-grid'), ref = g && g.lastElementChild;
    if (ref) {
      var b = ref.cloneNode(true); b.setAttribute('onclick', ''); b.querySelector('.more-label').textContent = 'تنزيلاتي';
      b.querySelector('.more-icon').innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 4v11M8 11l4 4 4-4M5 20h14"/></svg>';
      b.onclick = function () { window.closeMoreMenu(); openDownloads(); }; g.appendChild(b);
    }
  }
  function expand(open) {
    if (!pl) return; pl.classList.toggle('exp', open); paint();
    if (open) pl.querySelector('.fold').focus({ preventScroll: true });
  }
  function paint() {
    if (!pl) return;
    var has = !!cur.id, t = tracks[cur.index] || {}, exp = pl.classList.contains('exp') && has, $ = function (q) { return pl.querySelector(q); };
    $('.mini').hidden = !has || exp; $('.full').hidden = !exp; document.body.classList.toggle('na-on', has);
    if (!has) return;
    $('.mini b').textContent = $('h2').textContent = t.title || 'تلاوة';
    $('.mini small').textContent = cur.loading ? 'جاري التحميل…' : (t.tag || ''); $('.full p').textContent = cur.loading ? 'جاري التحميل…' : (t.tag || '');
    pl.querySelectorAll('.tg').forEach(function (b) {
      var k = cur.playing ? 'pause' : 'play';
      if (b.dataset.k !== k) { b.dataset.k = k; b.innerHTML = I[k]; b.setAttribute('aria-label', cur.playing ? 'إيقاف مؤقت' : 'تشغيل'); }
    });
    if (!dragging) { $('input').value = cur.duration ? Math.round(cur.position / cur.duration * 1000) : 0; $('.tm span').textContent = fmt(cur.position); }
    $('.tm span:last-child').textContent = fmt(cur.duration);
    $('.nx').disabled = cur.index >= cur.count - 1;
    $('.fv').textContent = window._isFavItem(window._ytFavKey, window._ytFavId) ? '★ في المفضلة' : '☆ للمفضلة';
    $('.dl').textContent = busy[cur.id] ? 'جاري التنزيل…' : saved[cur.id] ? '✓ محمّل' : 'تنزيل';
    $('.rt').textContent = 'السرعة ' + String(cur.rate || 1).replace('.', '٫').replace(/\d/g, function (d) { return '٠١٢٣٤٥٦٧٨٩'[d]; });
  }
  function openDownloads() {
    refreshSaved().then(function () {
      var list = Object.keys(saved).map(function (k) { return saved[k]; }), ov = document.createElement('div');
      ov.className = 'nr-list';
      ov.innerHTML = '<div role="dialog" aria-modal="true" aria-label="تنزيلاتي"><h2>تنزيلاتي</h2><p></p><button class="done" type="button">تم</button></div>';
      ov.querySelector('p').textContent = list.length ? 'تعمل دون إنترنت.' : 'لا توجد تنزيلات. افتح أي تلاوة واضغط «تنزيل».';
      list.forEach(function (t) {
        var b = document.createElement('button'); b.type = 'button'; b.className = 'it'; b.innerHTML = '<b></b><small></small>';
        b.firstChild.textContent = t.title; b.lastChild.textContent = t.tag;
        b.onclick = function () { ov.remove(); openAudio(t.id, t.title, t.tag, list, 0, 'favs_featured'); };
        ov.firstChild.insertBefore(b, ov.querySelector('.done'));
      });
      ov.onclick = function (e) { if (e.target === ov || e.target.className === 'done') ov.remove(); };
      document.body.appendChild(ov);
    });
  }

  function offlineBar() {
    var d = document.createElement('div'); d.id = 'nr-off'; d.setAttribute('role', 'status');
    d.innerHTML = '<span>أنت دون اتصال. الأذكار وتنزيلاتك متاحة.</span><button type="button">إعادة المحاولة</button>';
    d.querySelector('button').onclick = function () { location.replace(SITE); };
    document.body.appendChild(d);
    window.addEventListener('online', function () { location.replace(SITE); });
  }

  function start() {
    build();
    // بوكس «ثبّت الموقع» وإشعارات الويب ما لها معنى داخل التطبيق
    window.renderJoinBox = function () {};
    window.showPWAPrompt = function () {};
    window.xaBellState = bell;
    window.enableNufaisPush = openReminders;
    document.querySelectorAll('.more-item').forEach(function (b) {
      if (/enableNufaisPush/.test(b.getAttribute('onclick') || '')) { var l = b.querySelector('.more-label'); if (l) l.textContent = 'التذكيرات'; }
    });
    // ما فيه يوتيوب داخل التطبيق: كل تشغيل في الموقع يمر من ytOpen، فنحوّله للمشغّل الصوتي
    window.ytOpen = openAudio;
    window.playSurah = function (s) { window.ytPlaySurah(s.num); };
    ['yt-hidden', 'yt-modal-overlay'].forEach(function (id) { var e = document.getElementById(id); if (e) e.remove(); });
    window.stopAll = function () {};
    relabel(document.body);
    new MutationObserver(function (m) { m.forEach(function (x) { x.addedNodes.forEach(function (n) { if (n.nodeType === 1) relabel(n); }); }); }).observe(document.body, { childList: true, subtree: true });
    buildPlayer();
    loadManifest();
    if (OFFLINE) offlineBar();
    bell();
    if (LN) LN.addListener('localNotificationActionPerformed', function (e) { go(e && e.notification && e.notification.extra && e.notification.extra.url); });
    if (P.SplashScreen) P.SplashScreen.hide().catch(function () {});
  }
  window.__nufaisApp = { setManifest: function (m) { manifest = m; }, openDownloads: openDownloads, openReminders: openReminders, go: go, apply: apply, items: ITEMS };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
})();
