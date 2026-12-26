import os, time
from selenium import webdriver
d = webdriver.Safari()
B = 'https://github.com/alkhlfanbdalzyz2-bit/Alnufais_qrn/releases/download/audio-v1/'
try:
    for page in (os.environ['URL'], 'https://example.com/'):  # مع سياسة الأمان وبدونها
        for f, t in (('s112.m4a', ''), ('s112.m4a', 'audio/mp4'), ('s112.m4a', 'audio/x-m4a'), ('t067.m4a', 'audio/mp4')):
            d.get(page); time.sleep(1.5)
            d.execute_script('''window.v=[];document.addEventListener('securitypolicyviolation',e=>v.push(e.blockedURI+' '+e.violatedDirective));
              const a=window.zz=document.createElement('audio');a.muted=true;document.body.append(a);
              if(arguments[1]){const s=document.createElement('source');s.type=arguments[1];s.src=arguments[0];s.onerror=()=>v.push('source error');a.append(s)}else a.src=arguments[0];
              a.load();a.play().catch(e=>v.push(e.name+' '+e.message))''', B + f, t)
            time.sleep(4)
            print('DIAG', page[8:30], f, t or '-', d.execute_script('return [zz.readyState,zz.currentTime,zz.duration,zz.error&&zz.error.code+zz.error.message,v]'), flush=True)
finally: d.quit()
