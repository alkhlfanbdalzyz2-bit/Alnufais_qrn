// يحوّل محتوى الموقع (index.html) وخريطة الصوت (audio.json) إلى content.json الذي يقرأه التطبيق
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const app = path.join(__dirname, '..'), site = path.join(app, '../index.html');
(async () => {
  const b = await chromium.launch(), p = await b.newPage();
  await p.route('**/*', r => r.request().url().startsWith('file:') ? r.continue() : r.abort());
  await p.goto('file://' + site); await p.waitForTimeout(800);
  const c = await p.evaluate(() => {
    const known = {}; [...FEATURED_ITEMS, ...ADIYA_ITEMS, ...ANASHEED_SEERA, ...ANASHEED_MISC, ...ANASHEED_ALIF, ...ANASHEED_QASAED].forEach(x => { known[x.id] = x; });
    const dom = (sel, fn, tag) => [...new Map([...document.querySelectorAll(sel + ' [onclick*=' + fn + ']')].map(e => {
      const m = e.getAttribute('onclick').match(new RegExp(fn + "\\(['\"]([\\w-]{11})['\"]"));
      if (!m) return null;
      const t = e.querySelector('.xc-title,[style*="font-weight:700"],[style*="1.1rem"]');
      const card = e.closest('[data-show-at]');
      const title = (t ? t.textContent : (known[m[1]] || {}).title || '').trim().replace(/\s+/g, ' ');
      return [m[1], { id: m[1], title, tag, ...(card ? { showAt: card.dataset.showAt } : {}) }];
    }).filter(Boolean)).values()];
    const arr = (a, tag) => a.map(x => ({ id: x.id, title: x.title, tag, ...(x.showAt ? { showAt: x.showAt } : {}) }));
    const R = [['hafs', 'حفص عن عاصم'], ['khalaf', 'خلف عن حمزة'], ['warsh', 'ورش عن نافع'], ['qalon', 'قالون عن نافع'], ['sossi', 'السوسي عن أبي عمرو'], ['shuaba', 'شعبة عن عاصم']];
    const L = [['khutab', 'خطب الجمعة'], ['mahadarat', 'محاضرات'], ['podcast', 'لقاءات']];
    return {
      surahs: ALL_SURAHS.map(s => ({ num: s.num, name: s.ar, verses: s.verses, id: _ytIdFromUrl(s.src) })),
      sections: [
        { id: 'riwayat', title: 'تلاوات مميزة', groups: R.map(([k, t]) => ({ id: k, title: t, items: dom('#ftab-content-' + k, 'ytOpenFeat', t) })) },
        { id: 'isha', title: 'عشائيات', groups: [{ id: 'isha', title: 'عشائيات', items: ISHA.map(x => ({ id: x.yt, title: x.title, tag: 'عشائية' })) }] },
        { id: 'adiya', title: 'أدعية', groups: [{ id: 'adiya', title: 'أدعية', items: arr(ADIYA_ITEMS, 'دعاء') }] },
        { id: 'lectures', title: 'خطب ومحاضرات', groups: L.map(([k, t]) => ({ id: k, title: t, items: dom('#tab-content-' + k, 'ytOpenLecture', t) })) },
        { id: 'alif', title: 'ألفبائية النفيس', groups: [{ id: 'alif', title: 'ألفبائية النفيس', items: arr(ANASHEED_ALIF, 'ألفبائية النفيس') }] },
        { id: 'anasheed', title: 'أناشيد ومنظومات', groups: [['seera', 'السيرة النبوية', ANASHEED_SEERA], ['qasaed', 'قصائد', ANASHEED_QASAED], ['misc', 'أناشيد', ANASHEED_MISC]].map(([k, t, a]) => ({ id: k, title: t, items: arr(a, t) })) }
      ],
      latest: NUFAIS_LATEST.map(x => ({ id: x.id, title: x.title, tag: x.tag, date: x.date, ...(x.showAt ? { showAt: x.showAt } : {}) })),
      azkar: [['sabah', 'الصباح'], ['masa', 'المساء'], ['nawm', 'النوم'], ['salah', 'بعد الصلاة']].map(([k, t]) => ({ id: k, title: t, audio: (AZKAR_YT.find(x => (k === 'sabah' && /الصباح/.test(x.title)) || (k === 'masa' && /المساء/.test(x.title))) || {}).id || null,
        items: AZKAR[k].map(z => ({ id: z.id, text: z.text, source: z.src, count: z.r })) }))
    };
  });
  await b.close();
  const extra = path.join(app, 'extra.json'); // أقسام خاصة بالتطبيق وليست في الموقع
  if (fs.existsSync(extra)) c.sections.splice(1, 0, ...JSON.parse(fs.readFileSync(extra)).sections);
  const a = JSON.parse(fs.readFileSync(path.join(app, 'audio.json')));
  c.audio = Object.fromEntries(Object.entries(a.items).map(([k, f]) => [k, new URL(f, a.base).href]));
  c.en = JSON.parse(fs.readFileSync(path.join(app, 'en.json'))); // أسماء الأقسام والسور والمصادر بالإنجليزية
  c.soon = c.sections.filter(s => !s.groups.some(g => g.items.some(i => c.audio[i.id]))).map(s => s.id); // «قريبًا» إلى أن يصل صوتها
  const missing = [...new Set([...c.surahs.map(s => 'سورة ' + s.name), ...c.sections.flatMap(s => [s.title, ...s.groups.flatMap(g => [g.title, ...g.items.map(i => i.tag)])]), ...c.latest.map(x => x.tag), ...c.azkar.flatMap(z => [z.title, ...z.items.map(i => i.source)])])].filter(x => !c.en[x]);
  if (missing.length) throw new Error('بلا ترجمة: ' + missing);
  const items = c.sections.flatMap(s => s.groups.flatMap(g => g.items.map(i => ({ ...i, g: g.id })))), all = [...c.surahs, ...items];
  if (c.surahs.length !== 114 || all.some(x => !/^[\w-]{1,40}$/.test(x.id)) || items.some(x => !x.title) || c.azkar.some(z => !z.items.length)) throw new Error('محتوى ناقص: ' + JSON.stringify(items.filter(x => !x.title)));
  fs.writeFileSync(path.join(app, 'ios/Nufais/content.json'), JSON.stringify(c));
  const ids = new Set(all.map(x => x.id)); c.latest.forEach(x => ids.add(x.id)); c.azkar.forEach(z => z.audio && ids.add(z.audio));
  console.log(c.sections.map(s => s.title + ': ' + s.groups.map(g => g.title + ' ' + g.items.length).join('، ')).join('\n'));
  console.log('معرّفات مختلفة', ids.size, '— لها صوت', [...ids].filter(i => c.audio[i]).length, '— في الخريطة وليست في المحتوى', Object.keys(c.audio).filter(i => !ids.has(i)));
})();
