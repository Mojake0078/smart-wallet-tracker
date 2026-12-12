#!/bin/bash
# Three scenarios for the balance fix, driven through the app's own screens.
#
# s1 needs the bank message to arrive while the app is closed, so the seed
# drive runs first, the app is force-stopped, the SMS is injected into the
# system inbox, and the next drive only launches the app: the startup catch-up
# is the path under test.
set -uo pipefail
PKG=com.example.smart_bank_tracker_egypt
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
say() { echo "$*" >> "$S"; echo "$*"; }
DEV=$(adb devices | awk 'NR==2{print $1}')

say ""
say "## balance fix on the running app (3 scenarios)"
say "- device: $DEV"

drive() {
  local sc="$1"
  : > "logs/balance-$sc.log"
  say "- scenario $sc"
  stdbuf -oL -eL timeout -k 30 600 flutter drive \
    --driver=test_driver/integration_test.dart \
    --target=integration_test/manual_balance_fix_test.dart \
    --dart-define=SCENARIO="$sc" \
    -d "$DEV" --no-pub --verbose 2>&1 | tee -a "logs/balance-$sc.log"
  say "- scenario $sc exit: ${PIPESTATUS[0]}"
  adb shell pm grant "$PKG" android.permission.READ_SMS > /dev/null 2>&1 || true
  adb shell pm grant "$PKG" android.permission.RECEIVE_SMS > /dev/null 2>&1 || true
  adb shell am force-stop "$PKG" > /dev/null 2>&1 || true
  sleep 2
}

inbox_rows() { adb shell content query --uri content://sms/inbox 2>/dev/null | grep -c 'address=' || true; }

# Start from an empty inbox so the only message the startup catch-up can see
# in s1 is the masked one.
say "- inbox clear: $(adb shell content delete --uri content://sms/inbox --where '1=1' 2>&1 | tr -d '\r')"
say "- inbox rows after clear: $(adb shell content query --uri content://sms/inbox 2>/dev/null | grep -c 'address=' || echo 0)"

drive seed

# The message his bank sends: the account printed masked, a 10,000 transfer out.
before=$(inbox_rows); before=${before:-0}
adb emu sms send 01012345678 "بنك الإمارات دبي الوطني: تم خصم مبلغ 10,000.00 جنيه من حسابك 101XX58XXX01 بتحويل صادر بتاريخ 12/12/2026." 2>&1 | tee logs/balance-sms.log || true
deadline=$((SECONDS + 60))
while : ; do
  now=$(inbox_rows); now=${now:-0}
  [ "$now" -gt "$before" ] && break
  if [ "$SECONDS" -ge "$deadline" ]; then
    say "- SMS DID NOT LAND in the inbox ($before -> $now): scenario s1 cannot say anything about the app"
    break
  fi
  sleep 3
done
say "- inbox rows: $before -> $(inbox_rows)"

drive s1
drive s2
drive s3

say ""
say "**balance results**"
say '```'
grep -haE 'RESULT_S|SHOT_OK|SCREENSHOT_FAILED|CONVERT_SURFACE_FAILED' logs/balance-*.log > manual-balance-results.txt 2>/dev/null || true
cat manual-balance-results.txt >> "$S" 2>/dev/null || echo "(none)" >> "$S"
say '```'
say "**balance screenshots**"
ls -l shots/ | grep -E 's1-|s2-|s3-' >> "$S" 2>&1 || true
