#!/bin/bash
# بناء + تجربة حقيقية في محاكي الآيفون: كل الشاشات، الصوت من النت وفي الخلفية، التنزيل، ثم التشغيل من الجهاز
set -uo pipefail
cd "$(dirname "$0")/.."; OUT="$PWD/../out"; mkdir -p "$OUT"; ID=com.alnufaisqrn.app
xcodebuild -version | tee "$OUT/xcode.txt"
build() { xcodebuild -project ios/Nufais.xcodeproj -scheme Nufais -configuration "$1" -destination "$2" -derivedDataPath "build-$1" "${@:3}" > "$OUT/build-$1.log" 2>&1; local r=$?; grep -E "error:|warning:.*Nufais/|\.swift:[0-9]+.*warning:|BUILD" "$OUT/build-$1.log" | sort -u | head -60 > "$OUT/build-$1.txt"; tail -c 6000 "$OUT/build-$1.log" > "$OUT/t-$1" && mv "$OUT/t-$1" "$OUT/build-$1.log"; return $r; }
build Debug 'generic/platform=iOS Simulator' & D=$!
build Release 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO & R=$!
UDID=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=[x for v in json.load(sys.stdin)['devices'].values() for x in v if 'iPhone' in x['name']]
p=[x for x in d if 'Pro Max' in x['name']] or d
print(p[-1]['udid'])")
xcrun simctl list devices | grep "$UDID" | tee "$OUT/device.txt"
xcrun simctl boot "$UDID"
wait $D; d=$?; wait $R; r=$?; cat "$OUT"/build-*.txt
[ $d = 0 ] && [ $r = 0 ] || exit 1
xcrun simctl bootstatus "$UDID" -b > /dev/null
mkdir -p ipa/Payload && cp -R build-Release/Build/Products/Release-iphoneos/Nufais.app ipa/Payload/ && (cd ipa && zip -qry "$OUT/Nufais-unsigned.ipa" Payload)
du -sh build-Release/Build/Products/Release-iphoneos/Nufais.app | tee "$OUT/size.txt"
xcrun simctl install "$UDID" build-Debug/Build/Products/Debug-iphonesimulator/Nufais.app || exit 1
shot() { xcrun simctl io "$UDID" screenshot "$OUT/$1.png" > /dev/null 2>&1; sips -Z 1400 "$OUT/$1.png" > /dev/null 2>&1; }
run() { # الاسم، الانتظار، متغيرات
  local n=$1 w=$2; shift 2
  xcrun simctl terminate "$UDID" $ID 2>/dev/null
  env "$@" xcrun simctl launch --console-pty "$UDID" $ID > "$OUT/$n.log" 2>&1 &
  for _ in $(seq 60); do grep -qa NTEST "$OUT/$n.log" && break; sleep 1; done # الشاشة ظهرت فعلًا
  sleep "$w"; shot "$n"; }
P=SIMCTL_CHILD_NUFAIS; A=${P}_SHOW_ALL=1
U=https://github.com/alkhlfanbdalzyz2-bit/Alnufais_qrn/releases/download/audio-v1
run home 12
run mushaf 6 $A ${P}_TAB=mushaf
run recitations 6 ${P}_TAB=recitations
run shelf 6 $A ${P}_TAB=recitations ${P}_SHELF=riwayat
run ramadan 6 $A ${P}_TAB=recitations ${P}_SHELF=ramadan
run azkar 6 $A ${P}_TAB=azkar
run library 6 $A ${P}_TAB=library
run reminders 6 $A ${P}_TAB=library ${P}_PAGE=reminders
run about 6 $A ${P}_TAB=library ${P}_PAGE=about
run player 24 $A "${P}_PLAY=$U/s109.m4a,$U/t067.m4a" ${P}_PLAYER=1 ${P}_DOWNLOAD=1
xcrun simctl launch "$UDID" com.apple.Preferences > /dev/null; sleep 45; shot background # ينتهي المقطع الأول ويبدأ الثاني في الخلفية
xcrun simctl launch "$UDID" $ID > /dev/null; sleep 4; shot player-back
run saved 14 $A ${P}_TAB=library ${P}_PAGE=downloads ${P}_SAVED=1
run real-home 8 ${P}_TAB=mushaf # كما يراه المستخدم: ما له صوت فقط
xcrun simctl ui "$UDID" appearance light; xcrun simctl spawn "$UDID" defaults write $ID appearance system
run light-home 8
run light-recitations 6 ${P}_TAB=recitations
run light-azkar 6 $A ${P}_TAB=azkar ${P}_AZKAR=masa
# فيديو معاينة
xcrun simctl spawn "$UDID" defaults delete $ID lastPlayed; xcrun simctl spawn "$UDID" defaults write $ID appearance dark
xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT/tour.mp4" > /dev/null 2>&1 & V=$!
sleep 2; run tour 62 ${P}_TOUR=1; kill -INT $V; wait $V
# المقطع المرئي داخل المشغّل وبملء الشاشة
run video 10 "${P}_PLAY=file://$(cd "$OUT" && pwd -P)/tour.mp4" ${P}_PLAYER=1
run video-full 10 "${P}_PLAY=file://$(cd "$OUT" && pwd -P)/tour.mp4" ${P}_PLAYER=1 ${P}_FULL=1
xcrun simctl spawn "$UDID" defaults write $ID language en; xcrun simctl spawn "$UDID" defaults write $ID appearance dark
run en-home 8
run en-mushaf 6 ${P}_TAB=mushaf
run en-recitations 6 ${P}_TAB=recitations
run en-azkar 6 ${P}_TAB=azkar
run en-library 6 ${P}_TAB=library
run en-reminders 6 ${P}_TAB=library ${P}_PAGE=reminders
run en-about 6 ${P}_TAB=library ${P}_PAGE=about
run en-player 10 "${P}_PLAY=$U/s109.m4a,$U/s112.m4a" ${P}_PLAYER=1
run switch-to-ar 12 ${P}_TAB=mushaf ${P}_SWITCH=1
xcrun simctl terminate "$UDID" $ID
# أصغر شاشة متوفرة
SMALL=$(xcrun simctl list devices available | grep -E 'iPhone (SE|1[0-9]e|13 mini|12 mini)' | tail -1 | grep -oE '[0-9A-F-]{36}')
if [ -n "$SMALL" ]; then
  BIG=$UDID; UDID=$SMALL; xcrun simctl shutdown "$BIG"; xcrun simctl bootstatus "$UDID" -b > /dev/null; xcrun simctl list devices | grep "$UDID" >> "$OUT/device.txt"
  xcrun simctl install "$UDID" build-Debug/Build/Products/Debug-iphonesimulator/Nufais.app
  run small-home 6 $A; run small-player 10 $A "${P}_PLAY=$U/s109.m4a" ${P}_PLAYER=1; run small-mushaf 6 $A ${P}_TAB=mushaf
fi
for f in player saved real-home video; do echo "== $f"; grep -a NTEST "$OUT/$f.log"; done > "$OUT/summary.txt"
cat "$OUT/summary.txt"
