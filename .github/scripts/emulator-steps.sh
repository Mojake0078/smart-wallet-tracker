#!/bin/bash
set -uo pipefail
mkdir -p shots logs
APK=build/app/outputs/flutter-apk/app-release.apk
PKG=com.example.smart_bank_tracker_egypt
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

say() { echo "$*" >> "$S"; echo "$*"; }
shot() { adb exec-out screencap -p > "shots/$1.png"; say "- screenshot shots/$1.png ($(wc -c < "shots/$1.png" | tr -d " ") bytes)"; }

dumpnodes() { # $1 tag
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml "logs/$1.xml" >/dev/null 2>&1
  say ""
  say "**UI text after $1**"
  say '```'
  python3 - "$1" <<'PY' >> "$S" 2>&1
import re,sys
tag=sys.argv[1]
try: x=open(f'logs/{tag}.xml',encoding='utf-8',errors='replace').read()
except Exception as e:
    print("no dump:",e); raise SystemExit
n=0
for m in re.finditer(r'<node[^>]*>', x):
    t=m.group(0)
    txt=re.search(r'text="([^"]*)"',t); desc=re.search(r'content-desc="([^"]*)"',t); bnd=re.search(r'bounds="([^"]*)"',t)
    v=((txt.group(1) if txt else '')+' '+(desc.group(1) if desc else '')).strip()
    if v:
        print((bnd.group(1) if bnd else '?'), '::', v[:100]); n+=1
    if n>60: print("..."); break
if n==0: print("(no text nodes in dump)")
PY
  say '```'
}

tapword() { # $1 keyword ; returns 0 if tapped
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml logs/tap.xml >/dev/null 2>&1
  local xy
  xy=$(python3 - "$1" <<'PY'
import re,sys
kw=sys.argv[1]
try: x=open('logs/tap.xml',encoding='utf-8',errors='replace').read()
except Exception: raise SystemExit
for m in re.finditer(r'<node[^>]*>', x):
    t=m.group(0)
    txt=re.search(r'text="([^"]*)"',t); desc=re.search(r'content-desc="([^"]*)"',t); bnd=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',t)
    v=((txt.group(1) if txt else '')+' '+(desc.group(1) if desc else ''))
    if kw in v and bnd:
        x1,y1,x2,y2=map(int,bnd.groups())
        print((x1+x2)//2,(y1+y2)//2); break
PY
)
  if [ -n "$xy" ]; then say "- tap '$1' at $xy"; adb shell input tap $xy; sleep 1; return 0; fi
  say "- tap '$1': NOT FOUND"; return 1
}

say "## Emulator run"
say ""
say "- apk: $(wc -c < "$APK" | tr -d " ") bytes"
say "- apk sha256: $(sha256sum "$APK" | cut -d' ' -f1)"
adb wait-for-device
adb shell settings put global window_animation_scale 0 || true
adb shell settings put global transition_animation_scale 0 || true
adb shell settings put global animator_duration_scale 0 || true
say "- device: $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"
adb install -r "$APK" 2>&1 | tee logs/install.log | tail -2
adb shell pm grant $PKG android.permission.READ_SMS 2>&1 | tee -a logs/grant.log || true
adb shell pm grant $PKG android.permission.RECEIVE_SMS 2>&1 | tee -a logs/grant.log || true
adb shell cmd notification allow_listener $PKG/notification.listener.service.NotificationListener 2>&1 | tee -a logs/grant.log || true
adb shell am start -n $PKG/.MainActivity 2>&1 | tee logs/launch.log
sleep 10
for i in 1 2 3 4; do
  f=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)
  case "$f" in
    *$PKG*) say "- focus: $f"; break;;
    *) say "- focus (not app): $f"; adb shell input keyevent 4; sleep 2; adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 5;;
  esac
done
say "- final focus: $(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)"
shot 00-launch
dumpnodes launch

say ""
say "### 1. mandatory 1000-message test"
tapword '1000' || true
sleep 10
shot 10-test-1000
dumpnodes test1000
adb shell input keyevent 4; sleep 2
shot 11-after-1000
dumpnodes after1000

say ""
say "### 2. simulator, 14 scenarios, run all"
tapword '14' || true
sleep 4
shot 20-simulator
dumpnodes simulator
tapword 'تشغيل الكل' || true
sleep 10
shot 21-simulator-run
dumpnodes simrun
adb shell input keyevent 4; sleep 2

say ""
say "### 3. real inbox sync with an injected bank SMS"
adb emu sms send 01012345678 "CIB: تم خصم مبلغ 250.00 EGP من بطاقتك المنتهية بـ 6520 لدى CARREFOUR. الرصيد المتاح 4750.00 EGP" 2>&1 | tee logs/sms.log || true
sleep 4
tapword 'مزامنة' || true
sleep 8
shot 30-sync
dumpnodes sync

say ""
say "### 4. wallet tab"
tapword 'المحفظة' || true
sleep 3
shot 40-wallet
dumpnodes wallet

say ""
say "### files"
ls -l shots/ | tee -a logs/files.log

# publish screenshots to a branch so the agent can view them
if [ -n "${GITHUB_TOKEN:-}" ]; then
  git config user.email "actions@github.com"
  git config user.name "github-actions"
  git remote set-url origin "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"
  git add -f shots/ logs/ || true
  git commit -m "ci: emulator screenshots [skip ci]" || true
  git push origin HEAD:refs/heads/ci-shots --force 2>&1 | tail -3
else
  say "- no GITHUB_TOKEN, screenshots stay in the artifact only"
fi
