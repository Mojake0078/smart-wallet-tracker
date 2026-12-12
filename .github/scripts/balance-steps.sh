#!/bin/bash
# Five scenarios for the balance fix, driven through the app's own screens.
#
# The messages are real: each scenario starts its drive, and a background
# sender injects the bank SMS with `adb emu sms send` once the app is up. The
# app's own receiver, durable queue and importer do the rest.
set -uo pipefail
PKG=com.example.smart_bank_tracker_egypt
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
say() { echo "$*" >> "$S"; echo "$*"; }
DEV=$(adb devices | awk 'NR==2{print $1}')

say ""
say "## balance fix on the running app (5 scenarios)"
say "- device: $DEV"

inbox_rows() { adb shell content query --uri content://sms/inbox 2>/dev/null | grep -c 'address=' || true; }

clear_inbox() {
  adb shell content delete --uri content://sms/inbox --where '1=1' > /dev/null 2>&1 || true
  say "- inbox cleared, rows now: $(inbox_rows)"
}

drive() {
  local sc="$1"
  : > "logs/balance-$sc.log"
  say "- scenario $sc"
  stdbuf -oL -eL timeout -k 30 900 flutter drive \
    --driver=test_driver/integration_test.dart \
    --target=integration_test/manual_balance_fix_test.dart \
    --dart-define=SCENARIO="$sc" \
    -d "$DEV" --no-pub --verbose 2>&1 | tee -a "logs/balance-$sc.log"
  say "- scenario $sc exit: ${PIPESTATUS[0]}"
  adb shell pm grant "$PKG" android.permission.READ_SMS > /dev/null 2>&1 || true
  adb shell pm grant "$PKG" android.permission.RECEIVE_SMS > /dev/null 2>&1 || true
}

send() { adb emu sms send "$1" "$2" >> logs/balance-sms.log 2>&1 || true; }

EDB_MSG="بنك الإمارات دبي الوطني: تم خصم مبلغ 10,000.00 جنيه من حسابك 101XX58XXX01 بتحويل صادر بتاريخ 12/12/2026."
CIB_MSG="CIB: تم خصم مبلغ 1,000.00 EGP من بطاقتك المنتهية بـ 6520 لدى CARREFOUR بتاريخ 12/12/2026."
BM_MSG="BM: تم خصم مبلغ 640.00 جنيه مصري من حسابك 1234XXXXXXX3091 سداد فاتورة كهرباء بتاريخ 12/12/2026."
IPA_MSG="InstaPay: You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 12/12/2026."

# ---------- 1: the masked account number ----------
clear_inbox
( sleep 50; send 01012345678 "$EDB_MSG" ) &
drive s1
wait

# ---------- 4: the same message twice, then once more after a restart ----------
clear_inbox
( sleep 50; send 01012345678 "$CIB_MSG"; sleep 6; send 01012345678 "$CIB_MSG"; sleep 60; send 01012345678 "$CIB_MSG" ) &
drive s4
wait

# ---------- 5: four banks' formats in one batch ----------
clear_inbox
( sleep 50; send 01012345678 "$EDB_MSG"; sleep 3; send 01098765432 "$BM_MSG"; sleep 3; send 01011112222 "$CIB_MSG"; sleep 3; send 01022223333 "$IPA_MSG" ) &
drive s5
wait

# ---------- 2 and 3: the sheet and the balance field ----------
drive s2
drive s3

say ""
say "**balance results**"
say '```'
grep -haE 'RESULT_S|SHOT_OK|SCREENSHOT_FAILED|CONVERT_SURFACE_FAILED|INBOX_QUERY_FAILED' logs/balance-*.log > manual-balance-results.txt 2>/dev/null || true
cat manual-balance-results.txt >> "$S" 2>/dev/null || echo "(none)" >> "$S"
say '```'
say "**balance screenshots**"
ls -l shots/ | grep -E 's1-|s2-|s3-|s4-|s5-' >> "$S" 2>&1 || true
