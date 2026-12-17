#!/bin/bash
# يمشي على ORA ويصوّر كل شاشة نوصلها من غير حساب.
#
# النسخة الأولى ضاعت من التطبيق: بعد ما دُس على عنصر من غير التطبيق، الرن كمّل
# يدوّر في اللانشر. النسخة دي بتتأكد بعد كل دوسة إن ORA هي اللي في المقدمة،
# ولو خرجت بترجّعها. وبتدور على «جرّب أورا ببيانات تجريبية» الأول، لأن ده الطريق
# الوحيد لشاشات من غير حساب.
set -uo pipefail

OUT=ora-recon
SHOTS=$OUT/shots
UI=$OUT/ui
LOGS=$OUT/logs
APKDIR=$OUT/apk
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

rm -rf "$SHOTS" "$UI" "$LOGS"
mkdir -p "$SHOTS" "$UI" "$LOGS"
: > "$OUT/index.md"

say() { echo "$*" >> "$S"; echo "$*" >> "$OUT/index.md"; echo "$*"; }
trap 'adb logcat -d -v threadtime > "$LOGS/final-logcat.txt" 2>&1 || true' EXIT

adb wait-for-device
for s in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $s 0 || true; done
adb root > "$LOGS/adb-root.log" 2>&1 || true
sleep 3; adb wait-for-device
adb shell svc power stayon true > /dev/null 2>&1 || true

say "## ORA on the emulator"
say ""
say "- device: Android $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r')) $(adb shell getprop ro.product.cpu.abi | tr -d '\r')"
say "- bundle sha256: $(sha256sum "$APKDIR/ora.zip" | cut -d' ' -f1) ($(stat -c %s "$APKDIR/ora.zip") bytes)"

mapfile -t APKS < <(find "$APKDIR" -name '*.apk' | sort)
base=""; splits=()
for a in "${APKS[@]}"; do case "$(basename "$a")" in base.apk) base="$a" ;; *) splits+=("$a") ;; esac; done
adb install-multiple -r "$base" "${splits[@]}" > "$LOGS/install.log" 2>&1
say "- install-multiple base + ${#splits[@]} splits: $(tail -1 "$LOGS/install.log")"
if ! grep -q Success "$LOGS/install.log"; then say ""; say "**install failed**"; exit 0; fi

PKG=$(adb shell pm list packages -3 | sed 's/package://' | tr -d '\r' | head -1)
say "- package: $PKG"
say "- versionName: $(adb shell dumpsys package "$PKG" | grep -m1 versionName | tr -d '\r' | xargs)"

foreground() { adb shell dumpsys activity activities 2>/dev/null | grep -m1 -oE 'u0 [^ ]+/[^ ]+' | head -1; }
ensure_app() {
  if ! foreground | grep -q "$PKG"; then
    say "  - left the app; bringing it back"
    adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
    sleep 8
  fi
}
dump_ui() {
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb shell cat /sdcard/ui.xml > "$UI/$1.xml" 2>/dev/null || true
  python3 .github/scripts/ui.py "$UI/$1.xml" list > "$UI/$1.txt" 2>/dev/null || true
}
n=0
shot() { n=$((n+1)); local tag; tag=$(printf '%02d' $n); adb exec-out screencap -p > "$SHOTS/$tag-$1.png" 2>/dev/null || true; echo "$tag-$1" ; }
tap_label() { # tap_label <tag> <needle>
  local tag=$1 needle=$2 xy x y
  dump_ui "$tag"
  xy=$(python3 .github/scripts/ui.py "$UI/$tag.xml" "$needle" 2>/dev/null)
  [ -z "$xy" ] || [ "$xy" = "NOTFOUND" ] && return 1
  x=${xy%% *}; y=${xy##* }
  adb shell input tap "$x" "$y" > /dev/null 2>&1
  sleep 3
  ensure_app
  return 0
}

adb logcat -c || true
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS > /dev/null 2>&1 || true
adb shell pm grant "$PKG" android.permission.READ_SMS > /dev/null 2>&1 || true
adb shell pm grant "$PKG" android.permission.RECEIVE_SMS > /dev/null 2>&1 || true
say "- permissions granted up front so the system dialog does not sit in front of the onboarding"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > "$LOGS/launch.log" 2>&1
sleep 22

say ""
say "### screens"
say ""

dump_ui s01
tag=$(shot first-screen)
say "- $tag — first screen ($(head -3 "$UI/s01.txt" | tr '\n' ' '))"
grep -m6 . "$UI/s01.txt" | sed 's/^/    /' >> "$OUT/index.md"

if grep -qi 'Allow ORA' "$UI/s01.txt" 2>/dev/null; then
  tap_label s01b "Allow" || tap_label s01c "Don’t allow" || true
  sleep 2
  tag=$(shot after-allow)
  say "- $tag — after allowing notifications"
  dump_ui s02
fi

# the demo-data entry is the only way in without an account
if tap_label s03 "Try ORA with sample data" || tap_label s03a "جرّب أورا ببيانات تجريبية"; then
  sleep 6
  tag=$(shot demo-data)
  say "- $tag — after «جرّب أورا ببيانات تجريبية»"
  dump_ui s04
  grep -m10 . "$UI/s04.txt" | sed 's/^/    /' >> "$OUT/index.md"
else
  say "- no demo-data button found on this screen (ui/s03.txt)"
  if tap_label s03b "Get started" || tap_label s03c "ابدأ"; then
    sleep 5
    tag=$(shot after-start)
    say "- $tag — after «ابدأ»"
    dump_ui s04
    grep -m10 . "$UI/s04.txt" | sed 's/^/    /' >> "$OUT/index.md"
  fi
fi

# visit each bottom-bar / tab label once
for label in "Home" "Transactions" "Activity" "Accounts" "Budget" "Budgets" "Subscriptions" "Analytics" "Reports" "Commitments" "Cards" "Goals" "Net worth" "Settings" "Profile" "الرئيسية" "المعاملات" "الحسابات" "الميزانية" "الاشتراكات" "التحليلات" "الإعدادات"; do
  if tap_label "tab-$label" "$label"; then
    sleep 4
    t=$(shot "tab")
    say "- $t — tab «$label» (foreground: $(foreground))"
    dump_ui "tab-$label-done"
    grep -m8 . "$UI/tab-$label-done.txt" | sed 's/^/    /' >> "$OUT/index.md"
    adb shell input keyevent KEYCODE_BACK > /dev/null 2>&1
    sleep 2
    ensure_app
  fi
done

say ""
say "- foreground at the end: $(foreground)"
adb logcat -d 2>/dev/null | grep -iE "$PKG|FATAL|AndroidRuntime" | tail -15 >> "$LOGS/app-logcat-tail.txt" || true
say "- screens: $(ls "$SHOTS" | wc -l | tr -d ' ')"
exit 0
