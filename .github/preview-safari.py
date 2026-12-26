import hashlib, os, sys, time, urllib.request
from selenium import webdriver

url = os.environ['URL']
want = hashlib.sha256(open('tatbiq/index.html', 'rb').read()).hexdigest()
for _ in range(36):  # ينتظر نشر هذه النسخة
    try:
        if hashlib.sha256(urllib.request.urlopen(url).read()).hexdigest() == want: break
    except Exception as e: print(e)
    time.sleep(5)
else: sys.exit('النسخة لم تُنشر')

d = webdriver.Safari()
d.set_window_rect(0, 30, 430, 620)
bad = 0
try:
    d.get(url)
    time.sleep(3)
    def click(sel):
        time.sleep(1)
        print('زر', sel, d.execute_script('const e=document.querySelector(arguments[0]),b=e.getBoundingClientRect(),h=document.elementFromPoint(b.x+b.width/2,b.y+b.height/2);return [Math.round(b.y),innerHeight,screen.height,screenY,e.contains(h)]', sel), flush=True)
        d.find_element('css selector', sel).click()
    state = lambda: d.execute_script('return [cur()&&cur().url.slice(-9),au.paused,au.currentTime,au.duration,au.error&&au.error.code+" "+au.error.message]')
    def check(name):
        global bad
        for _ in range(20):
            time.sleep(1)
            s = state()
            if s[2] > 1 and not s[1]: break
        good = s[2] > 1 and not s[1] and not s[4]
        bad += not good
        print('ok  ' if good else 'FAIL', name, s, flush=True)
    click('[data-a=latest]'); check('الجديد')
    click('[data-a=tab][data-id=mushaf]'); time.sleep(1)
    click('#scr .li button[data-a=play]'); check('الفاتحة m4a')
    mp3 = d.execute_script('return C.surahs.findIndex(s=>C.audio[s.id].endsWith(".mp3"))')
    print('أول سورة mp3', mp3)
    if mp3 >= 0:
        d.execute_script('Q=C.surahs.map(surah);load(arguments[0],true)', mp3); check('mp3')
    d.execute_script('au.currentTime=au.duration-3'); time.sleep(1); before = d.execute_script('return I'); time.sleep(8)
    moved = d.execute_script('return I') == before + 1
    bad += not moved
    print('ok  ' if moved else 'FAIL', 'ينتقل للسورة التالية'); check('بعد الانتقال')
finally: d.quit()
sys.exit(bad)
