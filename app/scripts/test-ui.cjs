// اختبار طبقة التطبيق في المتصفح مع محاكاة الجزء الأصلي
const { chromium } = require('playwright'), fs = require('fs'), path = require('path'), assert = require('assert');
const root = path.join(__dirname, '../..'), out = process.argv[2] || path.join(__dirname, '../shots'); fs.mkdirSync(out, { recursive: true });
const mock = () => {
  const L = {}, log = window.__log = []; let q = [], i = 0, playing = false, rate = 1, dl = [];
  const st = () => ({ id: q[i] ? q[i].id : '', index: i, count: q.length, playing, loading: false, failed: false, position: 30, duration: 120, rate });
  const P = (n, o) => new Proxy(o, { get: (t, k) => k === 'addListener' ? (e, f) => { L[e] = f; } : async (a) => { log.push([n, k, a]); return t[k] ? t[k](a) : {}; } });
  window.__fire = (e, d) => L[e](d);
  window.Capacitor = { Plugins: {
    LocalNotifications: P('LN', { requestPermissions: () => ({ display: window.__deny ? 'denied' : 'granted' }) }), Haptics: P('HP', {}), SplashScreen: P('SS', {}),
    NufaisAudio: P('AU', { setQueue: (a) => { q = a.items; i = a.index; playing = true; return st(); }, toggle: () => { playing = !playing; return st(); }, next: () => { i++; return st(); }, previous: () => { i--; return st(); }, seek: st, setRate: (a) => { rate = a.rate; return st(); }, stop: () => { q = []; i = 0; playing = false; return st(); }, getState: st,
      download: (a) => { dl.push(a); }, removeDownload: (a) => { dl = dl.filter(x => x.id !== a.id); }, downloads: () => ({ items: dl }) }) } };
};
(async () => {
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 390, height: 844 } }), errs = [], yt = [];
  p.on('pageerror', e => errs.push(e.message)); p.on('dialog', d => d.accept());
  await p.route('**/*', r => { const u = new URL(r.request().url());
    if (/youtube(-nocookie)?\.com/.test(u.host)) yt.push(u.href);
    const f = path.join(root, u.pathname === '/' ? 'index.html' : u.pathname);
    if (u.host !== 'alnufaisqrn.com') return r.abort(); return fs.existsSync(f) ? r.fulfill({ path: f }) : r.fulfill({ status: 404, body: '' }); });
  await p.addInitScript(mock);
  await p.goto('https://alnufaisqrn.com/?nointro'); await p.addScriptTag({ path: path.join(__dirname, '../native/native-app.js') }); await p.waitForTimeout(600);
  const shot = n => p.screenshot({ path: path.join(out, n + '.png') }), J = f => p.evaluate(f), log = () => J(() => window.__log);
  assert.equal(await p.locator('#join-box').isVisible(), false); await shot('ui-home');
  // التذكيرات
  await p.click('#xa-bell'); await p.locator('#nr-sabah').click(); await p.waitForTimeout(100); await p.locator('#nr-kahf').click(); await p.waitForTimeout(100); await shot('ui-reminders');
  let sch = (await log()).filter(x => x[1] === 'schedule').pop()[2].notifications;
  assert.deepEqual(sch.map(n => n.schedule.on), [{ hour: 6, minute: 0 }, { hour: 9, minute: 0, weekday: 6 }]);
  await p.locator('[data-k=sabah] input[type=time]').fill('05:15'); await p.waitForTimeout(100);
  sch = (await log()).filter(x => x[1] === 'schedule').pop()[2].notifications; assert.equal(sch[0].schedule.on.minute, 15);
  await J(() => { window.__deny = 1; }); await p.locator('#nr-masa').click(); await p.waitForTimeout(100); assert.equal(await p.locator('#nr-masa').isChecked(), false);
  await p.click('#nr .done');
  await J(() => __fire('localNotificationActionPerformed', { notification: { extra: { url: 'azkar:masa' } } }));
  assert.equal(await J(() => document.querySelector('#page-azkar').classList.contains('active') && _zTab), 'masa');
  // مقطع بدون صوت: لا يفتح يوتيوب
  await J(() => ytPlaySurah(1)); await p.waitForTimeout(200); assert.equal(await p.locator('#na .full').isVisible(), false);
  // كل نقاط التشغيل تروح للمشغّل
  await J(() => { const it = {}; ALL_SURAHS.forEach(s => it[_ytIdFromUrl(s.src)] = 'x.m4a'); ISHA.forEach(s => it[s.yt] = 'x.m4a'); __nufaisApp.setManifest({ base: 'https://a.test/', items: it }); });
  await J(() => ytPlaySurah(2)); await p.waitForTimeout(200); assert.equal(await p.locator('#na h2').textContent(), 'سورة البقرة'); await shot('ui-player');
  await p.click('#na .fv'); assert.deepEqual(await J(() => getFavs()), [2]);
  await p.click('#na .nx'); await p.waitForTimeout(100); assert.equal(await p.locator('#na h2').textContent(), 'سورة آل عمران');
  await p.click('#na .dl'); await p.waitForTimeout(200); assert.equal(await p.locator('#na .dl').textContent(), '✓ محمّل');
  await p.click('#na .fold'); await shot('ui-mini'); await J(() => toggleMoreMenu()); await p.waitForTimeout(500); await shot('ui-more'); await J(() => closeMoreMenu());
  await J(() => __nufaisApp.openDownloads()); await p.waitForTimeout(200); await shot('ui-downloads'); await p.click('.nr-list .it'); await p.waitForTimeout(200); assert.equal(await p.locator('#na h2').textContent(), 'سورة آل عمران');
  await p.click('#na .fold'); await p.click('#na .cl'); await p.waitForTimeout(100); assert.equal(await p.locator('#na .mini').isVisible(), false);
  await J(() => { showPage('isha'); ytPlayIsha(1); }); await p.waitForTimeout(200); assert.equal(await p.locator('#na .full').isVisible(), true); await p.click('#na .fold');
  await J(() => resumeLast()); await p.waitForTimeout(200); assert.equal(await p.locator('#na .full').isVisible(), true);
  assert.equal(await J(() => [...document.querySelectorAll('.page *')].filter(e => e.childNodes.length === 1 && e.textContent.trim() === '▶ يوتيوب').length), 0);
  assert.deepEqual(yt, []); assert.deepEqual(errs, []); console.log('UI OK'); await b.close();
})().catch(e => { console.error(e); process.exit(1); });
