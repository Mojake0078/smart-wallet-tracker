#!/bin/bash
# Proves what the SMS receiver does when the app is not running, and what the
# OS does after a deliberate force-stop. Every case is measured by reading the
# app's own database, not by trusting a log line.
set -uo pipefail
PKG=com.example.smart_bank_tracker_egypt
DBPATH=databases/smart_wallet_egypt_approved.db
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

say() { echo "$*" >> "$S"; echo "$*"; }

rows_with_amount() {
  adb shell "run-as $PKG cat $DBPATH" > /tmp/bg.db 2>/dev/null || true
  python3 - "$1" <<'PY'
import sqlite3, sys
amount = float(sys.argv[1])
try:
    con = sqlite3.connect('/tmp/bg.db')
    n = con.execute('select count(*) from transactions where amount = ?', (amount,)).fetchone()[0]
    print(n)
except Exception as exc:
    print('ERR:%s' % exc)
PY
}

send_sms() {
  adb emu sms send 01012345678 "$1" > /dev/null 2>&1 || true
}

say ""
say "**background sms**"
adb shell pm grant $PKG android.permission.RECEIVE_SMS >> logs/grant.log 2>&1 || true

# A: killed from the recents list. Not a force-stop, so the app is not in the
#    stopped state and the OS is free to start it for the broadcast.
adb shell am kill $PKG >> logs/background-sms.log 2>&1 || true
sleep 3
say "- A pid after am kill: $(adb shell pidof $PKG | tr -d '\r' | sed 's/^$/none/')"
send_sms "CIB: تم خصم مبلغ 111.11 EGP من بطاقتك المنتهية بـ 6520 لدى CARREFOUR. الرصيد المتاح 4750.00 EGP"
sleep 25
say "- A rows with amount 111.11: $(rows_with_amount 111.11)"

# B: deliberate force-stop. Android puts the app in the stopped state and
#    withholds broadcasts until the user opens it again.
adb shell am force-stop $PKG >> logs/background-sms.log 2>&1 || true
sleep 3
send_sms "CIB: تم خصم مبلغ 222.22 EGP من بطاقتك المنتهية بـ 6520 لدى CARREFOUR. الرصيد المتاح 4750.00 EGP"
sleep 25
say "- B rows with amount 222.22 (0 expected: OS withholds broadcasts): $(rows_with_amount 222.22)"

# C: opening the app once clears the stopped state; delivery must resume.
adb shell am start -W -n $PKG/.MainActivity >> logs/background-sms.log 2>&1 || true
sleep 10
adb shell am kill $PKG >> logs/background-sms.log 2>&1 || true
sleep 3
send_sms "CIB: تم خصم مبلغ 333.33 EGP من بطاقتك المنتهية بـ 6520 لدى CARREFOUR. الرصيد المتاح 4750.00 EGP"
sleep 25
say "- C rows with amount 333.33 after opening the app once: $(rows_with_amount 333.33)"
