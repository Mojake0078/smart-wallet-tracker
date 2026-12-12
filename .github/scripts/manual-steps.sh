#!/bin/bash
# Runs the manual checklist suites on the Android emulator, keeps one screenshot
# per test, and publishes the shots plus the RESULT lines to ci-manual-shots.
set -uo pipefail
mkdir -p shots logs manual-report
PKG=com.example.smart_bank_tracker_egypt
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
say() { echo "$*" >> "$S"; echo "$*"; }

publish() {
  grep -aE 'RESULT_T|SHOT_OK|SCREENSHOT_FAILED|CONVERT_SURFACE_FAILED|UI_ADD_FAILED' logs/drive*.log > manual-report/results.txt 2>/dev/null || true
  grep -aE 'SmartWalletSmsReceiver|Unable to persist|SQLITE_FULL|ENOSPC' logs/logcat*.txt > manual-report/storage-log.txt 2>/dev/null || true
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    git config user.email "actions@github.com"
    git config user.name "github-actions"
    git remote set-url origin "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" 2>/dev/null || true
    git add -f shots/ manual-report/ 2>/dev/null || true
    git commit -m "ci: manual checklist screenshots [skip ci]" > /dev/null 2>&1 || true
    git push origin HEAD:refs/heads/ci-manual-shots --force 2>&1 | tail -2
  else
    say "- no GITHUB_TOKEN, shots stay in the artifact only"
  fi
}

trap 'rc=$?; say "- manual script exit: $rc"; mkdir -p logs shots; adb logcat -d -v threadtime 2>/dev/null | tail -n 8000 > logs/logcat-exit.txt || true; publish; exit "$rc"' EXIT

adb wait-for-device
adb shell settings put global window_animation_scale 0 || true
adb shell settings put global transition_animation_scale 0 || true
adb shell settings put global animator_duration_scale 0 || true
say "- device: $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"

inbox_rows() { adb shell content query --uri content://sms/inbox 2>/dev/null | grep -c 'address=' || true; }

# ---------- items 2 and 35: the release build must not show the dev icons ----------
say "## Release build check (items 2, 35)"
adb install -r build/app/outputs/flutter-apk/app-release.apk > logs/release-install.log 2>&1 || true
adb logcat -c || true
adb shell am start -W -n "$PKG/.MainActivity" > logs/release-start.log 2>&1 || true
sleep 14
adb exec-out screencap -p > shots/t02-release-appbar.png 2>/dev/null || true
say "- release pid: $(adb shell pidof "$PKG" 2>/dev/null | tr -d '\r')"
say "- release screenshot bytes: $(wc -c < shots/t02-release-appbar.png 2>/dev/null || echo 0)"
adb shell am force-stop "$PKG" || true

# ---------- debug build: five SMS at once from five senders, app closed ----------
say ""
say "## Debug build, five SMS while the app is closed (items 30, 31, 39, 42)"
adb install -r build/app/outputs/flutter-apk/app-debug.apk > logs/debug-install.log 2>&1 || true
tail -2 logs/debug-install.log >> "$S"
adb shell pm grant "$PKG" android.permission.READ_SMS > logs/grant.log 2>&1 || true
adb shell pm grant "$PKG" android.permission.RECEIVE_SMS >> logs/grant.log 2>&1 || true
adb shell cmd notification allow_listener "$PKG/notification.listener.service.NotificationListener" >> logs/grant.log 2>&1 || true
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS > /dev/null 2>&1 || true

adb emu sms send 01012345678 "CIB: تم خصم مبلغ 380.00 EGP من بطاقتك المنتهية بـ 6520 لدى CARREFOUR EGYPT بتاريخ 11/12/2026. الرصيد المتاح 49370.00 EGP" 2>&1 | tee logs/sms.log || true
adb emu sms send 01098765432 "NBE: تم خصم مبلغ 1250.00 جم من حسابك رقم ***4512 لدى UBER EGYPT. رصيدك المتاح 17200.00 جم" 2>&1 | tee -a logs/sms.log || true
adb emu sms send 01011112222 "BM: تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء بتاريخ 11/12/2026. رصيدك المتاح 13560.00 جنيه مصري" 2>&1 | tee -a logs/sms.log || true
adb emu sms send 01022223333 "QNB: Purchase of EGP 350.00 on card ***3321 at TALABAT EGYPT on 11/12/2026 21:05. Avl Bal: EGP 11010.00." 2>&1 | tee -a logs/sms.log || true
adb emu sms send 01033334444 "InstaPay: You have received an Instant Transfer of EGP 3000.00 from sara.m@instapay to your account ***4512 on 11/12/2026." 2>&1 | tee -a logs/sms.log || true

deadline=$((SECONDS + 120)); count=0
while : ; do
  count=$(inbox_rows); count=${count:-0}
  [ "$count" -ge 5 ] && break
  if [ "$SECONDS" -ge "$deadline" ]; then
    say "- SMS DELIVERY: only $count of 5 rows in content://sms/inbox after 120s"
    break
  fi
  sleep 3
done
say "- inbox rows after injection: $count"

# ---------- item 19: old messages already sitting in the inbox ----------
OLD=$(( ($(date +%s) - 400 * 86400) * 1000 ))
adb shell content insert --uri content://sms/inbox \
  --bind address:s:CIB \
  --bind body:s:'Debit Alert: EGP 99.00 on card ***6520 at OLD SHOP on 01-JAN-2025. Available credit limit is EGP 100.00.' \
  --bind date:l:$OLD --bind read:i:1 > logs/old-insert.log 2>&1 || true
adb shell content insert --uri content://sms/inbox \
  --bind address:s:NBE \
  --bind body:s:'Debit Alert: EGP 77.00 on account ***4512 at OLD STORE on 02-JAN-2025. Available balance EGP 50.00.' \
  --bind date:l:$OLD --bind read:i:1 >> logs/old-insert.log 2>&1 || true
say "- inbox rows after old-message insert: $(inbox_rows)"

# ---------- run 1: the checklist suite ----------
(cd android && ./gradlew --stop) > /dev/null 2>&1 || true
pkill -f GradleDaemon > /dev/null 2>&1 || true
sleep 2
DEV=$(adb devices | awk 'NR==2{print $1}')
grant_sms() {
  adb shell pm grant "$PKG" android.permission.READ_SMS > /dev/null 2>&1 || true
  adb shell pm grant "$PKG" android.permission.RECEIVE_SMS > /dev/null 2>&1 || true
}

for PART_ID in a b c d e; do
  grant_sms
  say ""
  say "## Manual checklist part $PART_ID on $DEV"
  : > "logs/drive-$PART_ID.log"
  stdbuf -oL -eL timeout -k 30 900 flutter drive \
    --driver=test_driver/integration_test.dart \
    --target=integration_test/manual_checklist_test.dart \
    --dart-define=PART=$PART_ID \
    -d "$DEV" --no-pub --verbose 2>&1 | tee -a "logs/drive-$PART_ID.log"
  say "- drive $PART_ID exit: ${PIPESTATUS[0]}"
  # A hung drive leaves the app process stuck on the device and poisons the
  # next drive, so kill it before moving on.
  adb shell am force-stop "$PKG" > /dev/null 2>&1 || true
  sleep 2
  # Publish after every part so a later hang cannot hide results that already exist.
  publish
done

# ---------- item 5/9: a real 360dp screen, set at the device level ----------
say ""
say "## 360dp layout sweep (items 5, 9)"
grant_sms
adb shell wm size 945x2160 || true   # 945/2.625 = 360dp at the pixel_6 density
say "- wm size/density: $(adb shell wm size | tr -d '\r') $(adb shell wm density | tr -d '\r')"
: > logs/drive3.log
stdbuf -oL -eL timeout -k 30 900 flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/manual_layout_test.dart \
  -d "$DEV" --no-pub --verbose 2>&1 | tee -a logs/drive3.log
say "- drive 3 exit: ${PIPESTATUS[0]}"
adb shell wm size reset || true

# ---------- item 6b: the status line with the network really off ----------
say ""
say "## Offline line (item 6b)"
grant_sms
adb shell svc wifi disable || true
adb shell svc data disable || true
adb shell cmd connectivity airplane-mode enable || true
adb shell am force-stop "$PKG" > /dev/null 2>&1 || true
sleep 4
say "- network: $(adb shell dumpsys connectivity 2>/dev/null | grep -m1 -i 'Active default network' || echo unknown)"
: > logs/drive-f.log
stdbuf -oL -eL timeout -k 30 900 flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/manual_checklist_test.dart \
  --dart-define=PART=f \
  -d "$DEV" --no-pub --verbose 2>&1 | tee -a logs/drive-f.log
say "- drive f exit: ${PIPESTATUS[0]}"
adb shell cmd connectivity airplane-mode disable || true
adb shell svc wifi enable || true
adb shell svc data enable || true
publish

say ""
say "**results**"
say '```'
cat manual-report/results.txt 2>/dev/null >> "$S"
say '```'
say "**screenshots**"
ls -l shots/ >> "$S" 2>&1 || true

publish
exit 0
