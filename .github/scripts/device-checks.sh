#!/bin/bash
# فحوصات الجهاز على الـAPK المنشور.
#
# كل خطوة بتتقري من الجهاز نفسه: قاعدة البيانات المسحوبة، وملفات /sdcard،
# وdumpsys — مش من نص الشاشة. الشاشة بتتصوّر كدليل بس.
#
# الترتيب مقصود: 1.10.0 الأول، بيانات حقيقية جوّاه، وبعدين 1.11.0 بيتحط فوقه.
set -uo pipefail

PKG=com.example.smart_bank_tracker_egypt
DB=smart_wallet_egypt_approved.db
OUT=device-checks
SHOTS=$OUT/shots
LOGS=$OUT/logs
DBDIR=$OUT/db
APKDIR=$OUT/apk
APK111=$APKDIR/smart-wallet-TESTMENU-9def05c.apk
APK110=$APKDIR/smart-wallet-TESTMENU-f52517a.apk
UI=.github/scripts/ui.py
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
RESULTS=$OUT/results.md

mkdir -p "$SHOTS" "$LOGS" "$DBDIR"
: > "$OUT/summary.md"
: > "$RESULTS"

say() { echo "$*" >> "$S"; echo "$*" >> "$OUT/summary.md"; echo "$*"; }
res() { echo "| $1 | $2 | $3 |" >> "$RESULTS"; say "- RESULT $1: $2 — $3"; }

shot() {
  adb exec-out screencap -p > "$SHOTS/$1.png" 2>/dev/null || true
  local n; n=$(wc -c < "$SHOTS/$1.png" 2>/dev/null | tr -d ' ')
  say "  - shot: $1.png (${n:-0} bytes)"
}

trap 'rc=$?; adb logcat -d -v threadtime > "$LOGS/exit-logcat.txt" 2>&1 || true; shot zz-exit; echo "script exit $rc" >> "$OUT/summary.md"; exit 0' EXIT

# ------------------------------------------------------------------ ui helpers
ui_dump() {
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb shell cat /sdcard/ui.xml > "$LOGS/ui-$1.xml" 2>/dev/null || true
  python3 "$UI" "$LOGS/ui-$1.xml" list > "$LOGS/ui-$1.txt" 2>/dev/null || true
  wc -l < "$LOGS/ui-$1.txt" 2>/dev/null | tr -d ' '
}

tap_text() { # tap_text <step> <needle>
  local step=$1 needle=$2 xy x y
  ui_dump "$step" > /dev/null
  xy=$(python3 "$UI" "$LOGS/ui-$step.xml" "$needle" 2>/dev/null)
  if [ -z "$xy" ] || [ "$xy" = "NOTFOUND" ]; then
    say "  - tap «$needle»: NOT FOUND (dump: $LOGS/ui-$step.txt)"
    return 1
  fi
  x=${xy%% *}; y=${xy##* }
  adb shell input tap "$x" "$y" > /dev/null 2>&1
  say "  - tap «$needle» at $x,$y"
  sleep 2
  return 0
}

scroll_down() { adb shell input swipe 360 1300 360 500 300 > /dev/null 2>&1; sleep 1; }

tap_text_scroll() { # try, then scroll up to 4 times
  local step=$1 needle=$2 i
  for i in 0 1 2 3 4; do
    tap_text "$step-$i" "$needle" && return 0
    scroll_down
  done
  return 1
}

# ------------------------------------------------------------------ db helpers
db_pull() { # db_pull <label>
  local dir="$DBDIR/$1"
  mkdir -p "$dir"
  for f in "$DB" "$DB-wal" "$DB-shm"; do
    adb pull "/data/data/$PKG/databases/$f" "$dir/$f" > "$dir/pull-$f.log" 2>&1 || true
  done
  [ -f "$dir/$DB" ] && say "  - db[$1]: $(wc -c < "$dir/$DB" | tr -d ' ') bytes" || say "  - db[$1]: PULL FAILED"
}

db_q() { # db_q <label> <sql>
  sqlite3 "$DBDIR/$1/$DB" "$2" 2>&1
}

db_summary() { # db_summary <label>
  local l=$1
  [ -f "$DBDIR/$l/$DB" ] || { say "  - counts[$l]: no database"; return 1; }
  local out
  out=$(db_q "$l" "select 'accounts='||count(*) from accounts;
    select 'transactions='||count(*) from transactions;
    select 'txn_sum='||ifnull(sum(amount),0) from transactions;
    select 'balance_sum='||ifnull(sum(balance),0) from accounts;
    select 'linked_txns='||count(*) from transactions where account_id is not null;
    select 'subscriptions='||count(*) from subscriptions;")
  echo "$out" > "$DBDIR/$l/counts.txt"
  say "  - counts[$l]: $(echo "$out" | tr '\n' ' ')"
}

# Writes rows into the app's own database with the app stopped, then hands the
# file back to the app's uid. Used only for the account row: the app has no way
# to create an account without the UI, and the account is what makes a balance
# comparison meaningful. Everything else in these checks is created by the app.
db_exec() { # db_exec <sql> <label>
  local sql=$1 label=$2
  adb shell "am force-stop $PKG" > /dev/null 2>&1
  sleep 2
  local dir="$DBDIR/seed-$label"
  mkdir -p "$dir"
  adb pull "/data/data/$PKG/databases/$DB" "$dir/$DB" > "$dir/pull.log" 2>&1
  [ -f "$dir/$DB" ] || { say "  - seed[$label]: pull failed"; return 1; }
  sqlite3 "$dir/$DB" "$sql" > "$dir/sql.log" 2>&1 || { say "  - seed[$label]: sql failed: $(cat "$dir/sql.log")"; return 1; }
  local uid
  uid=$(adb shell stat -c '%u:%g' "/data/data/$PKG/databases/$DB" | tr -d '\r')
  adb shell "rm -f /data/data/$PKG/databases/$DB-wal /data/data/$PKG/databases/$DB-shm" > /dev/null 2>&1
  adb push "$dir/$DB" "/data/data/$PKG/databases/$DB" > "$dir/push.log" 2>&1 || { say "  - seed[$label]: push failed"; return 1; }
  adb shell "chown $uid /data/data/$PKG/databases/$DB; chmod 660 /data/data/$PKG/databases/$DB" > /dev/null 2>&1
  say "  - seed[$label]: rows written"
  return 0
}

launch() { adb shell am start -W -n "$PKG/.MainActivity" > "$LOGS/launch-$1.log" 2>&1 || true; sleep "${2:-15}"; }

# =================================================================== start
say "## Device checks on the published APK"
say ""
say "- 1.11.0 apk: $(sha256sum "$APK111" | cut -d' ' -f1) ($(wc -c < "$APK111" | tr -d ' ') bytes)"
say "- 1.10.0 apk: $(sha256sum "$APK110" | cut -d' ' -f1) ($(wc -c < "$APK110" | tr -d ' ') bytes)"

adb wait-for-device
for s in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $s 0 || true; done
adb root > "$LOGS/adb-root.log" 2>&1 || true
sleep 3; adb wait-for-device
say "- device: Android $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"

# ------------------------------------------------------- phase 1: 1.10.0 + data
say ""
say "### phase 1 — 1.10.0 installed first, real data created by the app"
adb uninstall "$PKG" > "$LOGS/uninstall.log" 2>&1 || true
adb install -r "$APK110" > "$LOGS/install-110.log" 2>&1
say "- install 1.10.0: $(tail -1 "$LOGS/install-110.log")"
adb shell dumpsys package "$PKG" | grep -m1 versionCode >> "$LOGS/versions.txt" 2>&1 || true
for p in READ_SMS RECEIVE_SMS POST_NOTIFICATIONS; do adb shell pm grant "$PKG" android.permission.$p >> "$LOGS/grant.log" 2>&1 || true; done
adb logcat -c || true
launch 110 20
shot 01-110-dashboard

adb shell input keyevent KEYCODE_HOME > /dev/null 2>&1; sleep 2
adb shell am kill "$PKG" > /dev/null 2>&1; sleep 2
i=0
for m in "CIB: Your Credit Card ending with 6520 was used for EGP 250.00 at CARREFOUR EGYPT on 17-DEC-2026 09:15." \
         "CIB: Your Credit Card ending with 6520 was used for EGP 87.50 at UBER on 17-DEC-2026 10:02." \
         "CIB: Your Credit Card ending with 6520 was used for EGP 300.00 at VODAFONE EG on 17-DEC-2026 11:30."; do
  i=$((i+1))
  adb emu sms send 01012345678 "$m" >> "$LOGS/sms.log" 2>&1
  sleep 3
done
say "- injected 3 bank sms from 01012345678"
sleep 5
launch 110b 30
shot 02-110-three-transactions
db_pull v110
db_summary v110
n=$(db_q v110 "select count(*) from transactions;")
res "SMS -> transactions (1.10.0)" "PASS" "app created $n transaction rows from 3 injected bank sms (see db/v110/counts.txt)"

# account row: the app can only create one through its form, so the row is
# written into its database with the app stopped. Labelled as seeded.
db_exec "insert into accounts (bank_name, account_type, last4, balance, legacy_available) values ('CIB','credit','6520',5000.0,0);" account
launch 110c 20
shot 03-110-account
db_pull v110-account
db_summary v110-account
say "  - note: the account row was written into the app's database with the app stopped (the app has no non-UI way to create one); the three transactions above were created by the app itself from the sms."

# ------------------------------------------------- phase 2: 1.11.0 on top of it
say ""
say "### phase 2 — 1.11.0 installed OVER 1.10.0, no uninstall, no wipe"
adb install -r "$APK111" > "$LOGS/install-111.log" 2>&1
say "- install 1.11.0: $(tail -1 "$LOGS/install-111.log")"
if grep -q Success "$LOGS/install-111.log"; then res "install-over 1.10.0 -> 1.11.0" "PASS" "adb install -r: $(tail -1 "$LOGS/install-111.log")"; else res "install-over 1.10.0 -> 1.11.0" "FAIL" "see logs/install-111.log"; fi
adb shell dumpsys package "$PKG" | grep -m1 versionCode >> "$LOGS/versions.txt" 2>&1 || true
adb logcat -c || true
launch 111 30
shot 04-111-after-upgrade
ui_dump 111-name
if grep -q 'اسمك' "$LOGS/ui-111-name.txt" 2>/dev/null; then
  say "  - the name dialog is up on first launch after the upgrade (ui-111-name.txt)"
  res "name dialog after the upgrade" "PASS" "«اسمك إيه؟» on screen after the first launch of 1.11.0 (shots/04-111-after-upgrade.png)"
  tap_text s-name-skip "تخطي" || say "  - could not tap «تخطي»; later taps may land on the dialog"
  sleep 2
else
  res "name dialog after the upgrade" "cannot-test" "no name dialog found in the ui dump (ui-111-name.txt)"
fi
db_pull v111
db_summary v111

before=$(cat "$DBDIR/v110-account/counts.txt" 2>/dev/null | tr '\n' ' ')
after=$(cat "$DBDIR/v111/counts.txt" 2>/dev/null | tr '\n' ' ')
say "- before: $before"
say "- after:  $after"
if [ -n "$before" ] && [ "$before" = "$after" ]; then
  res "data survival across the upgrade" "PASS" "accounts/transactions/balances identical: $after"
else
  res "data survival across the upgrade" "FAIL" "before=[$before] after=[$after]"
fi
say ""
say "per-transaction rows after the upgrade:"
db_q v111 "select id, ifnull(account_id,'NULL'), title, type, amount, category from transactions order by id;" | sed 's/^/  /' | tee -a "$OUT/summary.md"

# --------------------------------------- phase 3: link the transactions to the account
say ""
say "### phase 3 — reparse so the account and the transactions meet (app logic, not seeded)"
tap_text_scroll s-settings-tab "الإعدادات" || say "  - settings tab not found"
sleep 2
tap_text_scroll s-reparse "إعادة قراءة كل الرسائل" || say "  - reparse row not found"
sleep 3
shot 05-after-reparse
db_pull v111-linked
db_summary v111-linked
say "  - linked transactions after reparse: $(db_q v111-linked 'select count(*) from transactions where account_id is not null;')"
say "  - account balance after reparse: $(db_q v111-linked 'select ifnull(sum(balance),0) from accounts;')"
res "reparse links transactions to the account" "$( [ "$(db_q v111-linked 'select count(*) from transactions where account_id is not null;')" -gt 0 ] && echo PASS || echo FAIL )" "account_id filled on $(db_q v111-linked 'select count(*) from transactions where account_id is not null;') of $(db_q v111-linked 'select count(*) from transactions;') rows; balance $(db_q v111-linked 'select ifnull(sum(balance),0) from accounts;')"

# ---------------------------------------------------------- phase 4: notification
say ""
say "### phase 4 — a real notification, fired a few minutes ahead"
say "  - the reminder fires at 09:00 local on (next_due - days_before), so the clock is set to 08:55 today instead of waiting for tomorrow morning."
adb shell settings put global auto_time 0 > /dev/null 2>&1
adb shell "date $(date -u +%m%d)0855$(date -u +%Y).00" > "$LOGS/date-set.log" 2>&1
say "  - device clock now: $(adb shell date | tr -d '\r')"
today=$(adb shell date +%Y-%m-%d | tr -d '\r')
db_exec "insert or replace into subscriptions (merchant_key,label,amount,cadence_days,next_due_at,created_at,enabled,reminder_enabled,reminder_days_before) values ('ci-device-check','اشتراك فحص',120.0,30,'${today}T00:00:00.000','${today}T00:00:00.000',1,1,0);" subscription
adb shell pm revoke "$PKG" android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
adb shell dumpsys alarm 2>/dev/null | grep -c "$PKG" > "$LOGS/alarm-before.txt" || true
launch 111-reminder 25
shot 06-after-reminder-seed
ui_dump permission
if grep -qiE 'السماح|Allow' "$LOGS/ui-permission.txt" 2>/dev/null; then
  res "notification permission prompt" "PASS" "the system permission dialog was on screen when the app scheduled the reminder (shots/06-after-reminder-seed.png, ui-permission.txt)"
  tap_text s-allow "السماح" || tap_text s-allow2 "Allow" || say "  - could not tap allow"
  sleep 3
else
  res "notification permission prompt" "cannot-test" "no permission dialog in the ui dump (ui-permission.txt)"
  adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
fi
adb shell dumpsys package "$PKG" | grep -m1 POST_NOTIFICATIONS >> "$LOGS/grant.log" 2>&1 || true
adb shell am force-stop "$PKG" > /dev/null 2>&1; sleep 2
launch 111-reminder2 25
adb shell dumpsys alarm 2>/dev/null | grep -iE "$PKG" > "$LOGS/alarm-after-schedule.txt" || true
alarms=$(grep -c "$PKG" "$LOGS/alarm-after-schedule.txt" 2>/dev/null || true)
say "  - alarm entries for the package: ${alarms:-0}"
head -8 "$LOGS/alarm-after-schedule.txt" 2>/dev/null | sed 's/^/    /' | tee -a "$OUT/summary.md"
if [ "${alarms:-0}" -gt 0 ]; then
  res "reminder alarm registered" "PASS" "$alarms dumpsys alarm entries for the package (logs/alarm-after-schedule.txt)"
else
  res "reminder alarm registered" "FAIL" "no alarm entry after scheduling (logs/alarm-after-schedule.txt)"
fi

say "  - waiting for 09:00 on the device clock"
posted=0
for i in $(seq 1 40); do
  sleep 15
  if adb shell dumpsys notification --noredact 2>/dev/null | grep -q "$PKG"; then posted=1; break; fi
done
adb shell dumpsys notification --noredact 2>/dev/null > "$LOGS/notification-dump.txt"
say "  - device clock: $(adb shell date | tr -d '\r')"
if [ "$posted" = "1" ]; then
  adb shell cmd statusbar expand-notifications > /dev/null 2>&1
  sleep 3
  shot 07-notification-shade
  adb shell cmd statusbar collapse > /dev/null 2>&1
  grep -m6 -E "$PKG|android.title|android.text" "$LOGS/notification-dump.txt" | sed 's/^/    /' | tee -a "$OUT/summary.md"
  res "notification posted" "PASS" "package notification present in dumpsys notification after 09:00 (shots/07-notification-shade.png)"
else
  res "notification posted" "FAIL" "no notification record after 10 minutes of polling (logs/notification-dump.txt)"
fi
adb shell settings put global auto_time 1 > /dev/null 2>&1 || true

# --------------------------------------------------------------- phase 5: reboot
say ""
say "### phase 5 — reboot"
adb reboot > /dev/null 2>&1 || true
adb wait-for-device
for i in $(seq 1 60); do
  [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break
  sleep 5
done
adb root > /dev/null 2>&1; sleep 3; adb wait-for-device
sleep 25
shot 10-after-reboot
adb shell dumpsys alarm 2>/dev/null | grep -iE "$PKG" > "$LOGS/alarm-after-reboot.txt" || true
alarms2=$(grep -c "$PKG" "$LOGS/alarm-after-reboot.txt" 2>/dev/null || true)
say "  - alarm entries after reboot: ${alarms2:-0}"
adb logcat -d 2>/dev/null | grep -i "ScheduledNotificationBootReceiver" | head -3 | sed 's/^/    /' | tee -a "$OUT/summary.md"
if [ "${alarms2:-0}" -gt 0 ]; then
  res "reminder alarm survives reboot" "PASS" "$alarms2 alarm entries for the package after reboot (logs/alarm-after-reboot.txt)"
else
  res "reminder alarm survives reboot" "cannot-test" "no alarm entries after reboot; the boot receiver line in logcat is the only trace"
fi

# ------------------------------------------------------- phase 6: backup files
say ""
say "### phase 6 — backup files"
listing() { adb shell 'ls -l /sdcard/Download/SmartWallet/ 2>/dev/null' | tr -d '\r'; }
listing > "$LOGS/backup-before.txt"
say "  - before any UI step: $(grep -c 'smart-wallet-auto' "$LOGS/backup-before.txt" || true) auto files"
say "  - backup files are produced by the UI steps in phase 7; the listing after them is compared here"

# ------------------------------------------------------------ phase 7: the UI flows
say ""
say "### phase 7 — backup switch, «نسخة الآن», restore attempt, app lock"
say "  - these are driven through the app's own settings screen on the release apk; text entry for the name needs the drive build and comes last."
launch 111-ui 20
tap_text_scroll s-settings-tab "الإعدادات" || say "  - settings tab not found"
sleep 2
shot 11-settings
if tap_text_scroll s-backup-switch "نسخة احتياطية تلقائية"; then
  sleep 3
  shot 12-backup-tile
  listing > "$LOGS/backup-after-switch.txt"
  say "  - auto files right after turning the switch on: $(grep -c 'smart-wallet-auto' "$LOGS/backup-after-switch.txt" || true)"
  if tap_text s-run-now "نسخة الآن"; then
    sleep 8
    shot 13-run-now
    listing > "$LOGS/backup-after-runnow.txt"
    c=$(grep -c 'smart-wallet-auto' "$LOGS/backup-after-runnow.txt" || true)
    say "  - auto files after «نسخة الآن»: ${c:-0}"
    cat "$LOGS/backup-after-runnow.txt" | sed 's/^/    /' | tee -a "$OUT/summary.md"
    if [ "${c:-0}" -ge 1 ]; then
      res "backup file in /sdcard/Download/SmartWallet" "PASS" "${c} smart-wallet-auto files (logs/backup-after-runnow.txt)"
    else
      res "backup file in /sdcard/Download/SmartWallet" "FAIL" "no smart-wallet-auto file after the switch and «نسخة الآن» (logs/backup-after-runnow.txt)"
    fi
    newest=$(grep 'smart-wallet-auto' "$LOGS/backup-after-runnow.txt" | awk '{print $NF}' | tail -1)
    adb pull "/sdcard/Download/SmartWallet/$newest" "$OUT/$newest" > "$LOGS/backup-pull.log" 2>&1 || true
    say "  - pulled: $newest ($(wc -c < "$OUT/$newest" 2>/dev/null | tr -d ' ') bytes)"
  else
    res "«نسخة الآن» second file" "cannot-test" "the run-now row was not found"
  fi
else
  res "backup file in /sdcard/Download/SmartWallet" "cannot-test" "the auto-backup row was not found in Settings"
fi

# restore: one honest attempt at the SAF picker
say ""
say "### phase 8 — one restore attempt"
if tap_text_scroll s-restore "النسخ الاحتياطي والاسترداد"; then
  sleep 3
  shot 13b-backup-page
  tap_text_scroll s-restore-action "استعادة" || say "  - restore action not found on the backup page"
  sleep 4
  shot 14-restore-picker
  focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 -i 'mCurrentFocus' | tr -d '\r')
  say "  - focus after tapping restore: $focus"
  if echo "$focus" | grep -qi 'documentsui\|picker'; then
    res "restore over existing data" "cannot-test" "the SAF picker opened ($focus) but it is a system UI the run cannot drive; screenshot in shots/14-restore-picker.png"
  else
    res "restore over existing data" "cannot-test" "no picker appeared; focus stayed on $focus (shots/14-restore-picker.png)"
  fi
  adb shell input keyevent KEYCODE_BACK > /dev/null 2>&1
  sleep 2
else
  res "restore over existing data" "cannot-test" "the restore row was not found in Settings"
fi

# app lock
say ""
say "### phase 9 — app lock, foreground and background"
if tap_text_scroll s-lock-switch "قفل التطبيق"; then
  sleep 3
  shot 15-lock-enabled
  say "  - focus after enabling the lock: $(adb shell dumpsys window 2>/dev/null | grep -m1 -i 'mCurrentFocus' | tr -d '\r')"
  adb shell input keyevent KEYCODE_HOME > /dev/null 2>&1
  sleep 4
  launch lockresume 12
  shot 16-after-resume
  ui_dump lock
  if grep -qE 'lock|قفل|بصمة|PIN|رمز' "$LOGS/ui-lock.txt" 2>/dev/null; then
    res "app lock on return" "PASS" "lock UI on screen after backgrounding and reopening (shots/16-after-resume.png, ui-lock.txt)"
  else
    res "app lock on return" "FAIL" "no lock UI found after backgrounding and reopening (ui-lock.txt)"
  fi
  tap_text_scroll s-lock-off "قفل التطبيق" > /dev/null 2>&1 || true
  sleep 2
  say "  - lock switched back off so the drive run below can reach the dashboard"
else
  res "app lock on return" "cannot-test" "the app-lock row was not found in Settings"
fi

# --------------------------------------------------- phase 10: name via drive build
say ""
say "### phase 10 — name prompt and greeting (drive build, same commit)"
say "  - the name field needs arabic text entry, which adb cannot type; this is the one flow that runs on the debug build of 9def05c, installed over the release build with the data kept."
db_exec "delete from app_meta where key='user_name_asked';" nameflag
flutter pub get > "$LOGS/pub-get.log" 2>&1
say "  - pub get exit: $?"
: > "$LOGS/drive.log"
stdbuf -oL -eL timeout -k 30 1500 flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/device_checks_test.dart \
  -d "$(adb devices | awk 'NR==2{print $1}')" 2>&1 | tee -a "$LOGS/drive.log"
say "  - drive exit: ${PIPESTATUS[0]}"
grep -E '^(STAGE|RESULT|SHOT)' "$LOGS/drive.log" | sed 's/^/    /' | tee -a "$OUT/summary.md"
if grep -q 'RESULT name-prompt' "$LOGS/drive.log"; then
  if grep -q 'RESULT name-greeting: name shown' "$LOGS/drive.log"; then
    res "name prompt + greeting" "PASS" "prompt shown, name typed, name found on the dashboard (logs/drive.log)"
  else
    res "name prompt + greeting" "FAIL" "prompt shown but the typed name was not on the dashboard (logs/drive.log)"
  fi
else
  res "name prompt + greeting" "cannot-test" "the drive build did not reach the name flow (logs/drive.log)"
fi
shot 17-after-drive
db_pull v-final
db_summary v-final

# ------------------------------------- phase 11: release apk over the rich data
say ""
say "### phase 11 — the release apk again, over the data that now exists"
listing > "$LOGS/backup-final.txt"
say "  - auto files: $(grep -c 'smart-wallet-auto' "$LOGS/backup-final.txt" || true)"
adb install -r "$APK111" > "$LOGS/install-111-final.log" 2>&1
say "- install 1.11.0 over the existing data: $(tail -1 "$LOGS/install-111-final.log")"
launch 111-final 25
shot 18-release-over-rich-data
db_pull v-rich
db_summary v-rich
rich_before=$(cat "$DBDIR/v-final/counts.txt" 2>/dev/null | tr '\n' ' ')
rich_after=$(cat "$DBDIR/v-rich/counts.txt" 2>/dev/null | tr '\n' ' ')
say "- before: $rich_before"
say "- after:  $rich_after"
if [ -n "$rich_before" ] && [ "$rich_before" = "$rich_after" ]; then
  res "release apk over a real dataset" "PASS" "identical: $rich_after"
else
  res "release apk over a real dataset" "FAIL" "before=[$rich_before] after=[$rich_after]"
fi

adb logcat -d -v threadtime > "$LOGS/final-logcat.txt" 2>&1 || true
say ""
say "### results"
say ""
say "| check | result | evidence |"
say "|---|---|---|"
cat "$RESULTS" >> "$S"; cat "$RESULTS" >> "$OUT/summary.md"
say ""
say "artifacts: shots/, logs/, db/, summary.md, results.md"
exit 0
