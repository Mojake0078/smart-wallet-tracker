#!/bin/bash
set -uo pipefail
mkdir -p shots logs
APK=build/app/outputs/flutter-apk/app-release.apk
PKG=com.example.smart_bank_tracker_egypt
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

say() { echo "$*" >> "$S"; echo "$*"; }

say "## Emulator run"
say ""
say "- apk: $(wc -c < "$APK" | tr -d ' ') bytes"
say "- apk sha256: $(sha256sum "$APK" | cut -d' ' -f1)"
adb wait-for-device
adb shell settings put global window_animation_scale 0 || true
adb shell settings put global transition_animation_scale 0 || true
adb shell settings put global animator_duration_scale 0 || true
say "- device: $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"
say "- focus at start: $(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)"

# clear any leftover system dialogs and pre-grant the SMS permission
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS > /dev/null 2>&1 || true
adb shell pm grant $PKG android.permission.READ_SMS 2>&1 | tee -a logs/grant.log || true

# put one real bank sms in the device inbox before the tests
adb emu sms send 01012345678 "CIB: تم خصم مبلغ 250.00 EGP من بطاقتك المنتهية بـ 6520 لدى CARREFOUR. الرصيد المتاح 4750.00 EGP" 2>&1 | tee logs/sms.log || true
sleep 6
adb shell content query --uri content://sms/inbox 2>&1 | tail -3 | tee -a logs/inbox.log || true
say "- inbox rows: $(adb shell content query --uri content://sms/inbox 2>/dev/null | wc -l | tr -d ' ')"

DEV=$(adb devices | awk 'NR==2{print $1}')
say "- drive target device: $DEV"

# the whole test run happens inside the app process, driven by WidgetTester
flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/app_test.dart \
  -d "$DEV" \
  --no-pub 2>&1 | tee logs/drive.log

say ""
say "**flutter drive log tail**"
say '```'
tail -60 logs/drive.log >> "$S"
say '```'

say ""
say "**result lines**"
say '```'
grep -E 'RESULT_1000|RESULT_14|SYNC_BEFORE|SYNC_AFTER|SCREENSHOT_FAILED|CONVERT_SURFACE_FAILED' logs/drive.log >> "$S" || echo "(none)" >> "$S"
say '```'

say ""
say "**screenshots**"
say '```'
ls -l shots/ >> "$S" 2>&1 || echo "(no shots)" >> "$S"
say '```'

if [ -n "${GITHUB_TOKEN:-}" ]; then
  git config user.email "actions@github.com"
  git config user.name "github-actions"
  git remote set-url origin "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"
  git add -f shots/ logs/ || true
  git commit -m "ci: integration test screenshots [skip ci]" || true
  git push origin HEAD:refs/heads/ci-shots --force 2>&1 | tail -3
else
  say "- no GITHUB_TOKEN, screenshots stay in the artifact only"
fi
