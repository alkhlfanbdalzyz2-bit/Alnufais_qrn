# يستخرج الصوتيات من ملفي 1.zip و2.zip، ويتأكد من بصمة كل ملف، ويجهزها للبث بأسماء ثابتة
import hashlib, json, os, subprocess, zipfile
from concurrent.futures import ThreadPoolExecutor
F = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'audio-files.json')))
os.makedirs('raw', exist_ok=True); os.makedirs('final', exist_ok=True)
members = {}
for z in ('1.zip', '2.zip'):
    members[z] = [i for i in zipfile.ZipFile(z).infolist() if not i.is_dir() and not i.filename.startswith('__MACOSX')]
def dur(p): return float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', p], capture_output=True, text=True, check=True).stdout)
def one(kv):
    name, m = kv; raw, out, h = 'raw/' + name, 'final/' + name, hashlib.sha256()
    with zipfile.ZipFile(m['zip']) as z, z.open(members[m['zip']][m['i']]) as s, open(raw, 'wb') as d:
        while b := s.read(1 << 20): h.update(b); d.write(b)
    assert h.hexdigest() == m['sha256'], name
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', raw, '-map', '0:a', '-c', 'copy', '-map_metadata', '-1', '-movflags', '+faststart', out], check=True)
    assert abs(dur(raw) - dur(out)) < 0.5, name
    os.remove(raw)
with ThreadPoolExecutor(4) as e: list(e.map(one, F.items()))
print(len(os.listdir('final')), 'files')
