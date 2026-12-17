#!/bin/bash
# يمشي جوّا ORA وبيصوّر المشي نفسه، مش بس الشاشات.
#
# الهدف: إحساس التنقّل. بنسجّل الشاشة بالـscreenrecord وبعدها بنستخرج من الفيديو
# لحظات التغيير (scene score لكل فريم) فتبقى مدّة الانتقال رقم مش انطباع.
set -uo pipefail

OUT=ora-recon
SHOTS=$OUT/shots
UI=$OUT/ui
LOGS=$OUT/logs
VID=$OUT/video
APKDIR=$OUT/apk
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

rm -rf "$SHOTS" "$UI" "$LOGS" "$VID"; mkdir -p "$SHOTS" "$UI" "$LOGS" "$VID"
: > "$OUT/index.md"
say() { echo "$*" >> "$S"; echo "$*" >> "$OUT/index.md"; echo "$*"; }
trap 'adb shell rm -f /sdcard/walk.mp4 2>/dev/null; adb logcat -d > "$LOGS/final-logcat.txt" 2>&1 || true' EXIT

adb wait-for-device
for s in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $s 1 || true; done
adb root > "$LOGS/adb-root.log" 2>&1 || true
sleep 3; adb wait-for-device
adb shell svc power stayon true > /dev/null 2>&1 || true

say "## ORA: the walk, recorded"
say ""
say "- device: Android $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r')) $(adb shell getprop ro.product.cpu.abi | tr -d '\r')"
say "- note: animations are left ON for this run (the previous ones disabled them), because the transitions are the thing being measured"

mapfile -t APKS < <(find "$APKDIR" -name '*.apk' | sort)
base=""; splits=()
for a in "${APKS[@]}"; do case "$(basename "$a")" in base.apk) base="$a" ;; *) splits+=("$a") ;; esac; done
adb install-multiple -r "$base" "${splits[@]}" > "$LOGS/install.log" 2>&1
say "- install-multiple: $(tail -1 "$LOGS/install.log")"
grep -q Success "$LOGS/install.log" || { say "**install failed**"; exit 0; }
PKG=$(adb shell pm list packages -3 | sed 's/package://' | tr -d '\r' | head -1)
say "- package: $PKG $(adb shell dumpsys package "$PKG" | grep -m1 versionName | tr -d '\r')"
for p in POST_NOTIFICATIONS READ_SMS RECEIVE_SMS; do adb shell pm grant "$PKG" android.permission.$p > /dev/null 2>&1 || true; done

dump_ui() {
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb shell cat /sdcard/ui.xml > "$UI/$1.xml" 2>/dev/null || true
  python3 .github/scripts/ui.py "$UI/$1.xml" list > "$UI/$1.txt" 2>/dev/null || true
}
tap_xy() { adb shell input tap "$1" "$2" > /dev/null 2>&1; }
tap_label() {
  local tag=$1 needle=$2 xy x y
  dump_ui "$tag"
  xy=$(python3 .github/scripts/ui.py "$UI/$tag.xml" "$needle" 2>/dev/null)
  [ -z "$xy" ] || [ "$xy" = "NOTFOUND" ] && return 1
  x=${xy%% *}; y=${xy##* }
  tap_xy "$x" "$y"; return 0
}
shot() { local t; t=$(printf '%02d' "$1"); adb exec-out screencap -p > "$SHOTS/$t-$2.png" 2>/dev/null || true; echo "$t-$2"; }

adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > "$LOGS/launch.log" 2>&1
sleep 20
say ""
say "### onboarding"
dump_ui on1
grep -m8 . "$UI/on1.txt" | sed 's/^/    /' >> "$OUT/index.md"
say "- $(shot 1 onboarding)"

# get past onboarding: the app opens on a 3-page carousel, then a landing screen
for i in 1 2 3; do
  if tap_label "skip-$i" "Skip" || tap_label "skip-ar-$i" "تخطي"; then
    say "- tapped skip on the carousel (page $i)"
    sleep 3
    break
  fi
  if tap_label "next-$i" "Next"; then
    say "- carousel page $i → next"
    sleep 3
    continue
  fi
  break
done
tap_label on2 "Try ORA with sample data" || tap_label on2b "جرّب أورا ببيانات تجريبية" || tap_label on2c "Get started" || say "- no sample-data entry found after the carousel (ui/on1.txt)"
sleep 4
dump_ui after-onboarding
grep -m8 . "$UI/after-onboarding.txt" | sed 's/^/    /' >> "$OUT/index.md"
sleep 10
dump_ui home1
say "- $(shot 2 home-after-onboarding)"
grep -m12 . "$UI/home1.txt" | sed 's/^/    /' >> "$OUT/index.md"

# ---- the walk, recorded
dismiss_anr || true
ensure_app
say "- foreground before recording: $(foreground)"
adb shell screenrecord --time-limit 240 --bit-rate 6000000 --size 720x1560 /sdcard/walk.mp4 > "$LOGS/screenrecord.log" 2>&1 &
REC=$!
sleep 3

step=3
# bottom bar: labels in the lowest band of the screen
mapfile -t TABS < <(awk -F'@' '{split($2,a,","); if (a[2]+0 > 2150) print $1}' "$UI/home1.txt" | sed 's/  *$//' | head -6)
say ""
say "### the walk"
say "- bottom bar labels found: $(printf '«%s» ' "${TABS[@]}")"
for label in "${TABS[@]}"; do
  [ -z "$label" ] && continue
  tap_label "tab-$(echo "$label" | tr ' ' '_')" "$label" || continue
  sleep 4
  say "- $(shot $step "tab") — tab «$label»"
  step=$((step+1))
  dump_ui "tab-$(echo "$label" | tr ' ' '_')-open"
done

# back to the first tab, then open the first card-like row and scroll a list
tap_xy 540 2290; sleep 3
dump_ui home2
FIRST_ROW=$(awk -F'@' '{split($2,a,","); if (a[2]+0 > 700 && a[2]+0 < 1600) print $1"|"$2}' "$UI/home2.txt" | head -1)
say "- opening the first row on the home screen: $FIRST_ROW"
x=$(echo "$FIRST_ROW" | awk -F'@' '{print $2}' | cut -d, -f1)
y=$(echo "$FIRST_ROW" | awk -F'@' '{print $2}' | cut -d, -f2)
if [ -n "${x:-}" ] && [ -n "${y:-}" ]; then
  tap_xy "$x" "$y"; sleep 4; dismiss_anr || true
  say "- $(shot $step card-detail)"; step=$((step+1))
  adb shell input swipe 540 1800 540 900 400 > /dev/null 2>&1; sleep 3
  say "- $(shot $step sheet-scrolled)"; step=$((step+1))
  adb shell input keyevent KEYCODE_BACK > /dev/null 2>&1; sleep 3
  say "- $(shot $step after-back)"; step=$((step+1))
fi

# scroll a list, then a deliberate slow swipe to show the sheet rising
adb shell input swipe 540 1700 540 800 600 > /dev/null 2>&1; sleep 2
adb shell input swipe 540 1700 540 800 600 > /dev/null 2>&1; sleep 2
say "- $(shot $step after-list-scroll)"; step=$((step+1))
adb shell input keyevent KEYCODE_BACK > /dev/null 2>&1; sleep 2
adb shell input swipe 540 2100 540 1200 900 > /dev/null 2>&1; sleep 3
say "- $(shot $step slow-swipe)"; step=$((step+1))

sleep 2
adb shell pkill -INT screenrecord > /dev/null 2>&1 || kill -INT "$REC" 2>/dev/null || true
sleep 4
adb pull /sdcard/walk.mp4 "$VID/walk.mp4" > "$LOGS/pull-video.log" 2>&1 || true
say "- video: $VID/walk.mp4 ($(stat -c %s "$VID/walk.mp4" 2>/dev/null || echo 0) bytes)"

# ---- measure the transitions from the video itself
if [ -s "$VID/walk.mp4" ] && command -v ffmpeg > /dev/null 2>&1; then
  ffmpeg -hide_banner -i "$VID/walk.mp4" -vf "select='gte(scene,0)',metadata=print:file=$LOGS/scenes.txt" -f null - > "$LOGS/ffmpeg.log" 2>&1 || true
  say ""
  say "### frame changes (scene score per frame, from the recording)"
  python3 - "$LOGS/scenes.txt" "$VID" <<'PY' >> "$OUT/index.md"
import re, sys, statistics
path, viddir = sys.argv[1], sys.argv[2]
rows = []
t = None
for line in open(path, encoding='utf-8', errors='replace'):
    m = re.search(r'pts_time:([0-9.]+)', line)
    if m:
        t = float(m.group(1)); continue
    m = re.search(r'lavfi.scene_score=([0-9.]+)', line)
    if m and t is not None:
        rows.append((t, float(m.group(1))))
if not rows:
    print('- no scene scores parsed')
    sys.exit()
deltas = [d for _, d in rows]
med = statistics.median(deltas) if deltas else 0
thr = max(med * 4, 0.02)
bursts = []
start = None
prev = None
for t, d in rows:
    if d > thr:
        if start is None:
            start = t
        prev = t
    else:
        if start is not None and prev is not None:
            bursts.append((start, prev))
            start = None
if start is not None:
    bursts.append((start, prev))
print(f'- frames analysed: {len(rows)}, median scene score {med:.4f}, threshold {thr:.4f}')
print(f'- transitions found: {len(bursts)}')
for i, (a, b) in enumerate(bursts[:12], 1):
    print(f'  {i}. {a:.2f}s → {b:.2f}s  ({(b - a) * 1000:.0f} ms of movement)')
PY
fi

say ""
say "- screens: $(ls "$SHOTS" | wc -l | tr -d ' '), ui dumps: $(ls "$UI" | wc -l | tr -d ' ')"
exit 0
