#!/bin/bash
# بناء + تجربة حقيقية في محاكي الآيفون: الموقع الحي، الصوت والشاشة في الخلفية، التنزيل، ثم بدون إنترنت
set -uo pipefail
cd "$(dirname "$0")/.."; OUT="$PWD/../out"; mkdir -p "$OUT"; ID=com.alnufaisqrn.app
xcodebuild -version | tee "$OUT/xcode.txt"
npm ci --no-fund --no-audit && npm run sync || exit 1
/usr/libexec/PlistBuddy -c "Add :NSAppTransportSecurity dict" -c "Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true" ios/App/App/Info.plist # للاختبار فقط
build() { xcodebuild -project ios/App/App.xcodeproj -scheme App -configuration "$1" -sdk "$2" -destination "$3" -derivedDataPath build "${@:4}" > "$OUT/build-$1.log" 2>&1; local r=$?; grep -E "error:|warning:.*App/App/|BUILD" "$OUT/build-$1.log" | sort -u | tail -40 | tee "$OUT/build-$1.txt"; tail -c 6000 "$OUT/build-$1.log" > "$OUT/t" && mv "$OUT/t" "$OUT/build-$1.log"; return $r; }
build Release iphoneos 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO || exit 1
build Debug iphonesimulator 'generic/platform=iOS Simulator' || exit 1
APP=build/Build/Products/Debug-iphonesimulator/App.app

UDID=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=[x for v in json.load(sys.stdin)['devices'].values() for x in v if 'iPhone' in x['name']]
p=[x for x in d if 'Pro Max' in x['name']] or d
print(p[-1]['udid'])")
xcrun simctl list devices | grep "$UDID" | tee "$OUT/device.txt"
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null
mkdir -p srv; for n in 1 2; do say -o srv/$n.aiff "$(yes 'This is a test recording for the audio player.' | head -30 | tr '\n' ' ')"; afconvert -f m4af -d aac srv/$n.aiff srv/$n.m4a; done
(cd srv && python3 ../scripts/range-server.py 8123 > "$OUT/server.log" 2>&1) & SRV=$!
shot() { xcrun simctl io "$UDID" screenshot "$OUT/$1.png" > /dev/null 2>&1; }
run() { # الاسم، الانتظار، جافاسكربت
  xcrun simctl terminate "$UDID" $ID 2>/dev/null
  SIMCTL_CHILD_NUFAIS_TEST_JS="$3" xcrun simctl launch --console-pty "$UDID" $ID > "$OUT/$1.log" 2>&1 &
  sleep "$2"; shot "$1"; }
LOG='function L(t,x){console.log("NTEST "+t+" "+JSON.stringify(x||{}))};'
MAN='__nufaisApp.setManifest({base:"http://localhost:8123/",items:{[_ytIdFromUrl(ALL_SURAHS[0].src)]:"1.m4a",[_ytIdFromUrl(ALL_SURAHS[1].src)]:"2.m4a"}});'
xcrun simctl install "$UDID" "$APP" || exit 1
run live-home 30 "$LOG L('home',{url:location.href,plugins:Object.keys(Capacitor.Plugins),youtube:document.querySelectorAll('iframe').length})"
run live-reminders 20 "$LOG __nufaisApp.openReminders();Capacitor.Plugins.LocalNotifications.checkPermissions().then(r=>L('perm',r))"
run live-audio 22 "$LOG $MAN ytPlaySurah(1);var A=Capacitor.Plugins.NufaisAudio;setInterval(()=>A.getState().then(s=>L('state',{t:Date.now(),pos:s.position,playing:s.playing,loading:s.loading,dur:s.duration,error:s.error})),1000);A.download({id:_ytIdFromUrl(ALL_SURAHS[0].src),url:'http://localhost:8123/1.m4a',title:'سورة الفاتحة',tag:'المصحف الكامل'}).then(()=>A.downloads()).then(r=>L('downloaded',r)).catch(e=>L('dlerr',{m:String(e.message)}))"
xcrun simctl launch "$UDID" com.apple.Preferences > /dev/null; sleep 15; shot background
xcrun simctl launch "$UDID" $ID > /dev/null; sleep 5; shot live-audio-back
kill $SRV
GH='__nufaisApp.setManifest({base:"https://github.com/alkhlfanbdalzyz2-bit/Alnufais_qrn/releases/download/audio-inbox/",items:{[_ytIdFromUrl(ALL_SURAHS[108].src)]:"109.-.m4a"}});'
run github-audio 25 "$LOG $GH ytPlaySurah(109);var A=Capacitor.Plugins.NufaisAudio;setInterval(()=>A.getState().then(s=>L('state',{pos:s.position,playing:s.playing,loading:s.loading,dur:s.duration,failed:s.failed,error:s.error})),2000)"
# نسخة بدون إنترنت: نطاق غير موجود
/usr/bin/sed -i '' 's#https://alnufaisqrn.com#https://offline.invalid#' ios/App/App/capacitor.config.json
build Debug iphonesimulator 'generic/platform=iOS Simulator' || exit 1
xcrun simctl terminate "$UDID" $ID; xcrun simctl install "$UDID" "$APP"
run offline-home 20 "$LOG L('offline',{url:location.href});showPage('azkar')"
run offline-audio 20 "$LOG var A=Capacitor.Plugins.NufaisAudio;A.downloads().then(r=>{L('downloads',r);__nufaisApp.openDownloads();setTimeout(()=>document.querySelector('.nr-list .it').click(),1500)});setInterval(()=>A.getState().then(s=>L('state',{pos:s.position,playing:s.playing,failed:s.failed})),2000)"
xcrun simctl terminate "$UDID" $ID
for f in "$OUT"/*.log; do echo "== $(basename "$f")"; grep -a NTEST "$f" | tail -45; done > "$OUT/summary.txt"
cat "$OUT/summary.txt"
