// يولّد أيقونة التطبيق وشاشة الافتتاح
const { chromium } = require('playwright'); const fs = require('fs'), path = require('path');
const A = path.join(__dirname, '../ios/App/App/Assets.xcassets/');
const img = 'data:image/webp;base64,' + fs.readFileSync(path.join(__dirname, '../../sheikh-cut.webp')).toString('base64');
const star = (r, w, o, f) => { return `<g fill="${f || 'none'}" stroke="url(#g)" stroke-width="${w}" opacity="${o}" stroke-linejoin="round"><path d="${pts(r)}"/></g>`; };
function pts(r) { const inner = r * 0.7654; let d = ''; for (let i = 0; i < 16; i++) { const R = i % 2 ? inner : r, t = i * Math.PI / 8 - Math.PI / 2; d += (i ? 'L' : 'M') + (R * Math.cos(t)).toFixed(2) + ' ' + (R * Math.sin(t)).toFixed(2); } return d + 'Z'; }
const defs = '<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F2D893"/><stop offset="1" stop-color="#B98F3E"/></linearGradient><radialGradient id="b" cx=".5" cy=".4" r=".75"><stop offset="0" stop-color="#1E7A5C"/><stop offset="1" stop-color="#08261b"/></radialGradient></defs>';
(async () => {
  const b = await chromium.launch(); const p = await b.newPage();
  const shot = async (s, html, out) => { await p.setViewportSize({ width: s, height: s }); await p.setContent(`<body style="margin:0;width:${s}px;height:${s}px;overflow:hidden;position:relative">${html}`); await p.waitForTimeout(300); await p.screenshot({ path: out }); };
  await shot(1024, `<svg style="position:absolute;inset:0" width="1024" height="1024" viewBox="-512 -512 1024 1024">${defs}<rect x="-512" y="-512" width="1024" height="1024" fill="url(#b)"/><g transform="translate(0 -10)">${star(470, 14, 1)}${star(415, 4, .5)}</g></svg><img src="${img}" style="position:absolute;width:1060px;left:-36px;top:-30px">`, A + 'AppIcon.appiconset/AppIcon-512@2x.png');
  for (const n of ['', '-1', '-2']) await shot(2732, `<svg width="2732" height="2732" viewBox="-1366 -1366 2732 2732" style="display:block">${defs}<rect x="-1366" y="-1366" width="2732" height="2732" fill="#0A0E0C"/>${star(230, 10, 1)}${star(180, 4, .5)}</svg>`, A + `Splash.imageset/splash-2732x2732${n}.png`);
  await b.close();
})();
