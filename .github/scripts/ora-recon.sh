#!/bin/bash
# يمشي على ORA ويصوّر كل شاشة نوصلها من غير حساب.
#
# مافيش أي محاولة لتسجيل دخول ولا لدفع: لو الشاشة الأولى بتطلب حساب، بنصوّرها
# وبنقول كده في سطر واحد وبنقف. كل حاجة بتتصوّر من غير أي تعديل على الملفات.
set -uo pipefail

OUT=ora-recon
SHOTS=$OUT/shots
UI=$OUT/ui
LOGS=$OUT/logs
APKDIR=$OUT/apk
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

mkdir -p "$SHOTS" "$UI" "$LOGS"
: > "$OUT/index.md"

say() { echo "$*" >> "$S"; echo "$*" >> "$OUT/index.md"; echo "$*"; }

trap 'adb logcat -d -v threadtime > "$LOGS/final-logcat.txt" 2>&1 || true; echo "exit" >> "$OUT/index.md"' EXIT

step=0
shot() { # shot <name>
  adb exec-out screencap -p > "$SHOTS/$1.png" 2>/dev/null || true
  local n; n=$(wc -c < "$SHOTS/$1.png" 2>/dev/null | tr -d ' ')
  echo "- $1.png (${n:-0} bytes)" >> "$OUT/index.md"
}

dump_ui() { # dump_ui <tag>
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb shell cat /sdcard/ui.xml > "$UI/$1.xml" 2>/dev/null || true
  python3 .github/scripts/ui.py "$UI/$1.xml" list > "$UI/$1.txt" 2>/dev/null || true
  wc -l < "$UI/$1.txt" 2>/dev/null | tr -d ' '
}

tap_label() { # tap_label <tag> <needle>
  local tag=$1 needle=$2 xy x y
  dump_ui "$tag" > /dev/null
  xy=$(python3 .github/scripts/ui.py "$UI/$tag.xml" "$needle" 2>/dev/null)
  if [ -z "$xy" ] || [ "$xy" = "NOTFOUND" ]; then return 1; fi
  x=${xy%% *}; y=${xy##* }
  adb shell input tap "$x" "$y" > /dev/null 2>&1
  sleep 3
  return 0
}

adb wait-for-device
for s in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $s 0 || true; done
adb root > "$LOGS/adb-root.log" 2>&1 || true
sleep 3; adb wait-for-device

say "## ORA on the emulator"
say ""
say "- device: Android $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r')) $(adb shell getprop ro.product.cpu.abi | tr -d '\r')"
say "- bundle: $(sha256sum "$APKDIR/ora.zip" | cut -d' ' -f1) ($(stat -c %s "$APKDIR/ora.zip") bytes)"

mapfile -t APKS < <(find "$APKDIR" -name '*.apk' | sort)
say "- apks: $(printf '%s ' "${APKS[@]##*/}")"
base=""
splits=()
for a in "${APKS[@]}"; do
  case "$(basename "$a")" in
    base.apk) base="$a" ;;
    *) splits+=("$a") ;;
  esac
done
say "- install: adb install-multiple base + ${#splits[@]} splits"
adb install-multiple -r "$base" "${splits[@]}" > "$LOGS/install.log" 2>&1
say "- install result: $(tail -2 "$LOGS/install.log" | tr '\n' ' ')"
if ! grep -q Success "$LOGS/install.log"; then
  say ""
  say "**install failed** — the splits did not install on this image, so nothing below was reached."
  exit 0
fi

PKG=$(adb shell pm list packages -3 | sed 's/package://' | tr -d '\r' | head -1)
say "- package: $PKG"
adb logcat -c || true
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > "$LOGS/launch.log" 2>&1
sleep 25

step=$((step+1)); tag=$(printf '%02d' $step)
shot "$tag-first-screen"
n=$(dump_ui "$tag-first")
say ""
say "### screens"
say ""
say "- $tag — first screen, $n labels (ui/$tag-first.txt)"
grep -m8 . "$UI/$tag-first.txt" | sed 's/^/    /' >> "$OUT/index.md"

# If the first screen is a login wall, say so and stop after photographing it.
if grep -qiE 'sign in|log in|login|تسجيل الدخول|إنشاء حساب|انشئ حساب|دخول' "$UI/$tag-first.txt" 2>/dev/null; then
  say ""
  say "**a login wall appears before anything usable** — this is what it shows (shots/$tag-first-screen.png). Nothing further was reached without an account."
fi

# Walk whatever is reachable: tap each distinct label once, screenshot after.
: > "$LOGS/tapped.txt"
maxsteps=26
attempt=0
while [ $step -lt $maxsteps ] && [ $attempt -lt 120 ]; do
  attempt=$((attempt+1))
  n=$(dump_ui "scan-$attempt")
  label=$(grep -viE '^\s*$' "$UI/scan-$attempt.txt" 2>/dev/null \
    | grep -viE 'status bar|navigation bar|back|رجوع' \
    | while IFS= read -r line; do
        text=${line%%  @*}
        if ! grep -qxF "$text" "$LOGS/tapped.txt" 2>/dev/null; then echo "$text"; break; fi
      done)
  if [ -z "$label" ]; then
    adb shell input swipe 360 1400 360 500 300 > /dev/null 2>&1
    sleep 2
    dump_ui "scroll-$attempt" > /dev/null
    label=$(grep -viE '^\s*$' "$UI/scroll-$attempt.txt" 2>/dev/null \
      | grep -viE 'status bar|navigation bar' \
      | while IFS= read -r line; do
          text=${line%%  @*}
          if ! grep -qxF "$text" "$LOGS/tapped.txt" 2>/dev/null; then echo "$text"; break; fi
        done)
    [ -z "$label" ] && break
  fi
  echo "$label" >> "$LOGS/tapped.txt"
  if tap_label "tap-$attempt" "$label"; then
    step=$((step+1)); tag=$(printf '%02d' $step)
    shot "$tag-tap"
    dump_ui "$tag-tap" > /dev/null
    say "- $tag — after tapping «$label» (ui/$tag-tap.txt, shots/$tag-tap.png)"
    adb shell input keyevent KEYCODE_BACK > /dev/null 2>&1
    sleep 2
  fi
done

adb shell dumpsys activity activities 2>/dev/null | grep -m3 -i 'mResumedActivity\|topResumedActivity' >> "$OUT/index.md" || true
say ""
say "### what the app asked for"
adb shell dumpsys package "$PKG" 2>/dev/null | grep -E 'versionName|versionCode|granted=true' | head -12 >> "$OUT/index.md" || true
adb logcat -d 2>/dev/null | grep -iE "$PKG|FATAL|AndroidRuntime" | tail -20 >> "$LOGS/app-logcat-tail.txt" || true
say ""
say "screens: $(ls "$SHOTS" | wc -l | tr -d ' '), ui dumps: $(ls "$UI" | wc -l | tr -d ' ')"
exit 0
