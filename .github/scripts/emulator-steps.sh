#!/bin/bash
set -uo pipefail
mkdir -p shots logs
APK=build/app/outputs/flutter-apk/app-release.apk
PKG=com.example.smart_bank_tracker_egypt
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

say() { echo "$*" >> "$S"; echo "$*"; }

# Preserve useful diagnostics even when a guarded step aborts early.
trap 'rc=$?; say "- emulator script exit: $rc"; mkdir -p logs shots; adb devices > logs/exit-devices.txt 2>&1 || true; adb exec-out screencap -p > shots/exit-screen.png 2>/dev/null || true; exit "$rc"' EXIT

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

# Install the APK before injecting SMS so SmsReceiver is registered when
# Android dispatches SMS_RECEIVED. Sending before installation silently tests
# only the system inbox query, not the app's durable native queue.
say "- pre-test install: $(basename "$APK")"
adb install -r "$APK" > logs/pretest-install.log 2>&1
cat logs/pretest-install.log >> "$S"
adb shell pm grant "$PKG" android.permission.READ_SMS 2>&1 | tee -a logs/grant.log || true
# SMS_RECEIVED is a separate dangerous permission from READ_SMS. Grant both
# so the manifest receiver can be exercised by the emulator's injected SMS.
adb shell pm grant "$PKG" android.permission.RECEIVE_SMS 2>&1 | tee -a logs/grant.log || true
adb shell dumpsys package "$PKG" | grep -E 'READ_SMS|RECEIVE_SMS' | tee -a logs/grant.log || true

# clear any leftover system dialogs
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS > /dev/null 2>&1 || true
# Notification access is optional and is requested only after an explicit
# user action. Pre-grant it here so notification handling can be exercised
# without an Android Settings screen interrupting the integration test.
LISTENER_COMPONENT="com.example.smart_bank_tracker_egypt/notification.listener.service.NotificationListener"
adb shell cmd notification allow_listener "$LISTENER_COMPONENT" >> logs/grant.log 2>&1 || true
adb shell settings get secure enabled_notification_listeners | tr -d '\\r' | tee -a logs/grant.log

# Inject a bank SMS only after the installed receiver can receive it.
adb emu sms send 01012345678 "CIB: تم خصم مبلغ 250.00 EGP من بطاقتك المنتهية بـ 6520 لدى CARREFOUR. الرصيد المتاح 4750.00 EGP" 2>&1 | tee logs/sms.log || true

# The console SMS command returns before Android has written the row, and the
# integration test asserts on what the app imported. Poll for the row so the
# test judges the app's import path instead of racing the harness. If the row
# never lands, fail here: a run where the SMS was never delivered says nothing
# about the app, and must not be reported as an app failure.
inbox_rows() { adb shell content query --uri content://sms/inbox 2>/dev/null | grep -c 'address=' 2>/dev/null || true; }
sms_start=$SECONDS
sms_deadline=$((sms_start + 60))
inbox_count=0
while : ; do
  inbox_count=$(inbox_rows); inbox_count=${inbox_count:-0}
  [ "$inbox_count" -gt 0 ] && break
  if [ "$SECONDS" -ge "$sms_deadline" ]; then
    say "- SMS DELIVERY FAILED: adb emu sms send returned the following but no row appeared in content://sms/inbox within 60s. The injected message was never delivered, so this run cannot judge the app import path."
    cat logs/sms.log >> "$S" 2>/dev/null || true
    adb shell content query --uri content://sms/inbox 2>&1 | tail -3 | tee -a logs/inbox.log || true
    exit 1
  fi
  sleep 3
done
say "- inbox wait: $((SECONDS - sms_start))s, rows=$inbox_count"
adb shell content query --uri content://sms/inbox 2>&1 | tail -3 | tee -a logs/inbox.log || true
say "- inbox rows: $inbox_count"

DEV=$(adb devices | awk 'NR==2{print $1}')
say "- drive target device: $DEV"

# The APK builds leave gradle daemons holding memory; the emulator needs it
# more, and an OOM here kills the device in the middle of the test.
(cd android && ./gradlew --stop) > /dev/null 2>&1 || true
pkill -f GradleDaemon > /dev/null 2>&1 || true
sleep 2

# Fail fast when the device is not up: otherwise flutter drive waits out its
# whole timeout on a dead emulator and the run looks like a slow test.
state=$(adb get-state 2>&1 | tr -d '\r')
boot=$(adb shell getprop sys.boot_completed 2>&1 | tr -d '\r')
if [ "$state" != "device" ] || [ "$boot" != "1" ]; then
  say "- ABORT before drive: adb state=$state boot_completed=$boot"
  adb devices >> "$S" 2>&1 || true
  exit 1
fi
say "- device ready before drive (state=$state boot=$boot)"

# Probe the app itself before spending the drive's 40-minute budget on it:
# flutter drive installs the APK and then waits silently for the VM service,
# so a launch crash looks exactly like a hang. Starting the activity here and
# reading the device log turns that into a fast, readable failure.
# The probe needs an APK on the device and flutter drive installs its own
# only later, so install the release APK the previous step built. Release and
# debug are signed with the same key, so the drive's install replaces it in
# place and keeps the granted SMS permission.
say "- launch probe: using APK installed before SMS injection"
say "- launch probe install: $(tail -1 logs/pretest-install.log)"
adb logcat -c > /dev/null 2>&1 || true
say "- launch probe: am start $PKG/.MainActivity"
adb shell am start -W -n "$PKG/.MainActivity" >> "$S" 2>&1 || true
sleep 12
probe_pid=$(adb shell pidof "$PKG" 2>/dev/null | tr -d '\r')
say "- launch probe: pid=${probe_pid:-none}"
if [ -z "$probe_pid" ]; then
  say "- ABORT: app did not stay up after launch"
  say '```'
  adb logcat -d -v threadtime 2>/dev/null | grep -aE "AndroidRuntime|FATAL|flutter|EGL|gralloc|ActivityManager" | tail -40 >> "$S" || true
  say '```'
  exit 1
fi

# Leave the package launched but with no process before injecting the SMS.
# Android delivers no implicit broadcast to a package in the stopped state,
# and a package stays in that state until it is launched once - a freshly
# installed app is. am force-stop would put it back into that state, so the
# process is backgrounded and killed instead: the SMS_RECEIVED broadcast then
# starts the receiver in a new process, which is the path the durable queue
# exists for.
adb shell input keyevent KEYCODE_HOME > /dev/null 2>&1 || true
sleep 2
adb shell am kill "$PKG" > /dev/null 2>&1 || true
sleep 2
say "- receiver target: pid after kill=$(adb shell pidof "$PKG" 2>/dev/null | tr -d '\r')"

# Inject the bank SMS only now: the receiver is registered, the package is out
# of the stopped state, and no process is running to drain the queue first.
adb emu sms send 01012345678 "CIB: تم خصم مبلغ 250.00 EGP من بطاقتك المنتهية بـ 6520 لدى CARREFOUR. الرصيد المتاح 4750.00 EGP" 2>&1 | tee logs/sms.log || true

# The console SMS command returns before Android has written the row, and the
# integration test asserts on what the app imported. Poll for the row so the
# test judges the app's import path instead of racing the harness. If the row
# never lands, fail here: a run where the SMS was never delivered says nothing
# about the app, and must not be reported as an app failure.
inbox_rows() { adb shell content query --uri content://sms/inbox 2>/dev/null | grep -c 'address=' 2>/dev/null || true; }
sms_start=$SECONDS
sms_deadline=$((sms_start + 60))
inbox_count=0
while : ; do
  inbox_count=$(inbox_rows); inbox_count=${inbox_count:-0}
  [ "$inbox_count" -gt 0 ] && break
  if [ "$SECONDS" -ge "$sms_deadline" ]; then
    say "- SMS DELIVERY FAILED: adb emu sms send returned the following but no row appeared in content://sms/inbox within 60s. The injected message was never delivered, so this run cannot judge the app import path."
    cat logs/sms.log >> "$S" 2>/dev/null || true
    adb shell content query --uri content://sms/inbox 2>&1 | tail -3 | tee -a logs/inbox.log || true
    exit 1
  fi
  sleep 3
done
say "- inbox wait: $((SECONDS - sms_start))s, rows=$inbox_count"
adb shell content query --uri content://sms/inbox 2>&1 | tail -3 | tee -a logs/inbox.log || true
say "- inbox rows: $inbox_count"
say "- receiver process after SMS: pid=$(adb shell pidof "$PKG" 2>/dev/null | tr -d '\r')"

DEV=$(adb devices | awk 'NR==2{print $1}')
say "- drive target device: $DEV"

# The APK builds leave gradle daemons holding memory; the emulator needs it
# more, and an OOM here kills the device in the middle of the test.
(cd android && ./gradlew --stop) > /dev/null 2>&1 || true
pkill -f GradleDaemon > /dev/null 2>&1 || true
sleep 2

# Fail fast when the device is not up: otherwise flutter drive waits out its
# whole timeout on a dead emulator and the run looks like a slow test.
state=$(adb get-state 2>&1 | tr -d '\r')
boot=$(adb shell getprop sys.boot_completed 2>&1 | tr -d '\r')
if [ "$state" != "device" ] || [ "$boot" != "1" ]; then
  say "- ABORT before drive: adb state=$state boot_completed=$boot"
  adb devices >> "$S" 2>&1 || true
  exit 1
fi
say "- device ready before drive (state=$state boot=$boot)"


# the whole test run happens inside the app process, driven by WidgetTester
# stdbuf keeps the drive output line-buffered so the CI log shows progress
# live instead of one block at the end; the timeout stops a stuck run from
# eating the whole job budget.
# flutter drive is the only route that delivers the test's screenshots (they
# travel through the driver's onScreenshot callback), but it also needs the
# tool's log reader to survive the attach, and that is what died in run 6.
# --verbose records the adb command and its error for next time.
# In-test screenshots work on a GPU-capable image (pixel_6 / API 34): the
# driver writes shots/0N-*.png. On an image without one (aosp_atd), the in-app
# takeScreenshot path fails with 'Could not copy the pixels, result was 3', so
# a slow host-side loop is kept as a fallback only. A 1s loop here produced
# 190 files / 91 MB per run, which is why it is not the default.
mkdir -p shots

# The release APK step above rewrites
# android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java and leaves the
# dev-dependency plugins out: flutter_tools filters them for release builds ("Filter out dev
# dependencies for release builds" in flutter_plugins.dart). `flutter drive --no-pub` does not
# regenerate it either (regeneratePlatformSpecificToolingIfApplicable returns early when
# shouldRunPub is false), so the driven debug build compiled a registrant without
# IntegrationTestPlugin: every call on plugins.flutter.io/integration_test came back
# MissingPluginException ("integration_test plugin was not detected"), which is why
# convertFlutterSurfaceToImage failed and no in-app screenshot was ever taken.
# Regenerate the tooling for a debug build and prove the plugin is back before the drive.
flutter pub get > logs/pub-get-before-drive.log 2>&1 || {
  say "- ABORT before drive: flutter pub get failed"
  tail -20 logs/pub-get-before-drive.log >> "$S" 2>/dev/null || true
  exit 1
}
REGISTRANT=android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java
if ! grep -q 'IntegrationTestPlugin' "$REGISTRANT"; then
  say "- ABORT before drive: $REGISTRANT has no IntegrationTestPlugin after pub get, so the screenshot channel would be missing"
  exit 1
fi
say "- registrant check: IntegrationTestPlugin is registered for the driven build"

say "- drive start: $(date -u +%H:%M:%S)"
: > logs/drive.log
stdbuf -oL -eL timeout -k 30 1500 flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/app_test.dart \
  -d "$DEV" \
  --no-pub --verbose 2>&1 | tee -a logs/drive.log
DRIVE_RC=${PIPESTATUS[0]}
FB_RC=125
say "- drive exit: $DRIVE_RC at $(date -u +%H:%M:%S)"

# Same tests, no driver: flutter test runs them through instrumentation, so
# the numbers arrive even when the debug connection does not. Screenshots do
# not, so a host-side screencap loop stands in for the callback.
if [ "$DRIVE_RC" -ne 0 ]; then
  say "- falling back to flutter test (numbers only)"
  mkdir -p shots
  ( while : ; do adb exec-out screencap -p > "shots/adb-$(date -u +%H%M%S).png" 2>/dev/null || true; sleep 10; done ) &
  CAP_PID=$!
  : > logs/fallback.log
  stdbuf -oL -eL timeout -k 30 1500 flutter test integration_test/app_test.dart \
    -d "$DEV" --no-pub 2>&1 | tee -a logs/fallback.log
  FB_RC=${PIPESTATUS[0]}
  kill "$CAP_PID" > /dev/null 2>&1 || true
  wait "$CAP_PID" 2>/dev/null || true
  say "- fallback exit: $FB_RC at $(date -u +%H:%M:%S)"
fi

# مصفوفة التصميم: أربع ثيمات × السبع شاشات (٢٨ لقطة)، بتتطلب من الـdispatch بس.
# الاسم في اللقطة بيقول الثيم والشاشة، ومجموع اللقطات بيتطبع عشان الرن
# الناقص يبان من غير ما حد يفتح الصور كلها.
MATRIX_RC=125
if [ "${CAPTURE_MATRIX:-false}" = "true" ]; then
  say "- matrix drive start: $(date -u +%H:%M:%S)"
  : > logs/drive-matrix.log
  stdbuf -oL -eL timeout -k 30 1500 flutter drive \
    --driver=test_driver/integration_test.dart \
    --target=integration_test/design_matrix_test.dart \
    -d "$DEV" --no-pub --verbose 2>&1 | tee -a logs/drive-matrix.log
  MATRIX_RC=${PIPESTATUS[0]}
  say "- matrix drive exit: $MATRIX_RC at $(date -u +%H:%M:%S)"
  say "- matrix shots: $(ls shots 2>/dev/null | grep -c '^matrix-' | tr -d ' ')"
fi

# بند ٣٠: تحقق الاستعادة على بيانات كبيرة (٢٠ ألف صف) على نفس الجهاز.
# تقرير مش بوابة: الرن ده بيقيس، والقرار في البوابة لسه زي ما هو لحد ما
# الأرقام تثبت. السطر اللي بيتقرا هو RESULT_RESTORE_LARGE.
say "- restore-large start: $(date -u +%H:%M:%S)"
: > logs/restore-large.log
stdbuf -oL -eL timeout -k 30 1200 flutter test integration_test/restore_large_test.dart \
  -d "$DEV" --no-pub 2>&1 | tee -a logs/restore-large.log
RL_RC=${PIPESTATUS[0]}
say "- restore-large exit: $RL_RC at $(date -u +%H:%M:%S)"
say "- restore-large line: $(grep -h 'RESULT_RESTORE_LARGE' logs/restore-large.log | tail -1 || echo '(none)')"

# كشف الحساب أثناء الاستيراد: نفس الاختبار اللي على الهوست، على جهاز فعلي.
# تقرير مش بوابة، والسطر اللي بيتقرا هو RESULT_STATEMENT_CONCURRENCY.
say "- statement-concurrency start: $(date -u +%H:%M:%S)"
: > logs/statement-concurrency.log
stdbuf -oL -eL timeout -k 30 300 flutter test integration_test/statement_concurrency_test.dart \
  -d "$DEV" --no-pub 2>&1 | tee -a logs/statement-concurrency.log
SC_RC=${PIPESTATUS[0]}
say "- statement-concurrency exit: $SC_RC at $(date -u +%H:%M:%S)"
say "- statement-concurrency line: $(grep -h 'RESULT_STATEMENT_CONCURRENCY' logs/statement-concurrency.log | tail -1 || echo '(none)')"

# استقبال SMS والتطبيق مقفول (بند: رسايل بتيجي والتطبيق مش شغال).
# بيسيب سطور «rows with amount …» في الملخص، مش بوابة.
say ""
say "**background sms**"
bash .github/scripts/background-sms-test.sh 2>&1 | tee -a logs/background-sms.log || true

say "- shots=$(ls shots | wc -l | tr -d ' ')"

# keep the device's own view of what happened: a crash or an OOM shows here
adb devices > logs/devices.txt 2>&1 || true
# مفيش logcat خام في المخرجات: اللي بيتحفظ هو سطور الحكم والأرقام بس.

say ""
say "**flutter drive log tail**"
say '```'
tail -60 logs/drive.log >> "$S"
say '```'

say ""
say "**result lines**"
say '```'
cat logs/drive.log logs/fallback.log logs/drive-matrix.log 2>/dev/null | grep -E 'RESULT_1000|RESULT_14|RESULT_RESTORE_LARGE|RESULT_STATEMENT_CONCURRENCY|SYNC_BEFORE|SYNC_AFTER|SCREENSHOT_FAILED|SHOT_OK|CONVERT_SURFACE_FAILED|STAGE' >> "$S" || echo "(none)" >> "$S"
say '```'

say ""
say "**screenshots**"
say '```'
ls -l shots/ >> "$S" 2>&1 || echo "(no shots)" >> "$S"
say '```'

# الرن ده مالوش صلاحية كتابة في الريبو، ومابيتكتبش أي ref من هنا.
# الصور واللوجات بتروح artifacts بس. لو حد رجّع توكن بالغلط، بنفشل بصوت
# عالي بدل ما ندفع force على فرع.
if [ -n "${GITHUB_TOKEN:-}" ]; then
  say "- FAILED: a GITHUB_TOKEN reached the emulator script; this workflow must run read-only"
  exit 1
else
  say "- read-only run: screenshots and logs stay in the artifact only"
fi

say ""
say "**verdict**"
say "- flutter drive (screenshots + assertions on device): exit $DRIVE_RC -> $([ "$DRIVE_RC" -eq 0 ] && echo PASS || echo FAIL)"
say "- fallback flutter test app_test (assertions only, no screenshots): exit $FB_RC -> $([ "$FB_RC" -eq 125 ] && echo NOT-RUN || ([ "$FB_RC" -eq 0 ] && echo PASS || echo FAIL))"
say "- restore-large: exit $RL_RC -> $([ "$RL_RC" -eq 0 ] && echo PASS || echo FAIL)"
say "- statement-concurrency: exit $SC_RC -> $([ "$SC_RC" -eq 0 ] && echo PASS || echo FAIL)"
if [ "${CAPTURE_MATRIX:-false}" = "true" ]; then
  say "- design matrix (four themes × seven screens): exit $MATRIX_RC -> $([ "$MATRIX_RC" -eq 0 ] && echo PASS || echo FAIL) — $(ls shots 2>/dev/null | grep -c '^matrix-' | tr -d ' ') shots"
fi
if [ "$DRIVE_RC" -eq 0 ]; then
  say "- device coverage path: flutter drive on the device (assertions + screenshots)"
elif [ "$FB_RC" -eq 0 ]; then
  say "- device coverage path: fallback flutter test on the device (assertions only, NO screenshots) — not the same as a drive pass"
else
  say "- device coverage path: none — no integration test executed on the device"
fi

# المصفوفة بوابة لما تتطلب: رن ناقص أو فاشل مايعديش على إنه أخضر. من غير
# السطر ده رن المصفوفة الأول طلع أخضر وهو فيه ١٠ لقطات من ٢١.
if [ "${CAPTURE_MATRIX:-false}" = "true" ] && [ "$MATRIX_RC" -ne 0 ]; then
  say "- FAILED: design matrix exited $MATRIX_RC — $(ls shots 2>/dev/null | grep -c '^matrix-' | tr -d ' ') of 28 shots"
  exit "$MATRIX_RC"
fi

# a red step is the point: a drive that died must not leave the job green
if [ "$DRIVE_RC" -ne 0 ] && [ "$FB_RC" -ne 0 ]; then
  say "- FAILED: flutter drive exited $DRIVE_RC and fallback flutter test exited $FB_RC"
  exit "$FB_RC"
fi
if [ "$DRIVE_RC" -ne 0 ] && [ "$FB_RC" -eq 0 ]; then
  say "- PASS: flutter drive transport failed, but fallback integration_test passed"
fi
