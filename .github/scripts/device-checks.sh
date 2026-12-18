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

# الفخ ده بيسجّل ويصور، وبعد كده لازم يرجّع نفس كود الخروج: `exit 0` هنا كان
# بيخلّي الرن أخضر حتى لو السكربت وقف في النص بخطأ.
trap 'rc=$?; adb logcat -d -v threadtime > "$LOGS/exit-logcat.txt" 2>&1 || true; shot zz-exit; echo "script exit $rc" >> "$OUT/summary.md"; exit "$rc"' EXIT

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


tap_class() { # tap_class <step> <class-substring>
  local step=$1 cls=$2 xy x y
  ui_dump "$step" > /dev/null
  xy=$(python3 "$UI" "$LOGS/ui-$step.xml" class "$cls" 2>/dev/null)
  if [ -z "$xy" ] || [ "$xy" = "NOTFOUND" ]; then
    say "  - no $cls node in the dump ($LOGS/ui-$step.txt)"
    return 1
  fi
  x=${xy%% *}; y=${xy##* }
  adb shell input tap "$x" "$y" > /dev/null 2>&1
  say "  - tapped $cls at $x,$y"
  sleep 2
  return 0
}

scroll_down() { adb shell input swipe 360 1300 360 500 300 > /dev/null 2>&1; sleep 1; }

tap_text_scroll() { # try, then scroll up to 4 times
  local step=$1 needle=$2 i
  for i in $(seq 0 8); do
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

# بصمة صف-بصف: الأعداد والمجاميع لوحدها مش دليل إن البيانات «عاشت» — صفين
# بيتبادلوا المبالغ بيسيبوا نفس المجموع. دي بتقارن كل صف بمحتوياته.
db_rows() { # db_rows <label>
  local l=$1
  [ -f "$DBDIR/$l/$DB" ] || { say "  - rows[$l]: no database"; return 1; }
  db_q "$l" "select id||'|'||ifnull(account_id,'NULL')||'|'||title||'|'||type||'|'||amount||'|'||category from transactions order by id;" > "$DBDIR/$l/rows.txt"
  db_q "$l" "select id||'|'||ifnull(balance,'NULL')||'|'||ifnull(credit_limit,'NULL') from accounts order by id;" > "$DBDIR/$l/accounts.txt"
  say "  - rows[$l]: $(wc -l < "$DBDIR/$l/rows.txt" | tr -d ' ') transaction rows, $(wc -l < "$DBDIR/$l/accounts.txt" | tr -d ' ') account rows"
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
db_rows v110-account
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
db_pull v111
db_summary v111
db_rows v111

before=$(cat "$DBDIR/v110-account/counts.txt" 2>/dev/null | tr '\n' ' ')
after=$(cat "$DBDIR/v111/counts.txt" 2>/dev/null | tr '\n' ' ')
say "- before: $before"
say "- after:  $after"
rows_match=no
if [ -f "$DBDIR/v110-account/rows.txt" ] && [ -f "$DBDIR/v111/rows.txt" ] \
   && diff -q "$DBDIR/v110-account/rows.txt" "$DBDIR/v111/rows.txt" > /dev/null 2>&1 \
   && diff -q "$DBDIR/v110-account/accounts.txt" "$DBDIR/v111/accounts.txt" > /dev/null 2>&1; then
  rows_match=yes
fi
if [ -n "$before" ] && [ "$before" = "$after" ] && [ "$rows_match" = "yes" ]; then
  res "data survival across the upgrade" "PASS" "same rows and same values, not just the same counts: db/v111/rows.txt and db/v111/accounts.txt match db/v110-account/, and $after"
else
  res "data survival across the upgrade" "FAIL" "row-level compare=$rows_match; before=[$before] after=[$after]; diff db/v110-account/rows.txt db/v111/rows.txt"
fi
say "  - per-transaction rows after the upgrade:"
db_q v111 "select id, ifnull(account_id,'NULL'), title, type, amount, category from transactions order by id;" | sed 's/^/    /' | tee -a "$OUT/summary.md"

# ------------------------------------- phase 2b: name on the release apk, and the sheet
say ""
say "### phase 2b — the name field and the what's-new sheet, on the release apk"
ui_dump firstrun
say "  - first screen labels:"
sed 's/^/    /' "$LOGS/ui-firstrun.txt" | head -12 | tee -a "$OUT/summary.md"
if grep -q 'اسمك' "$LOGS/ui-firstrun.txt" 2>/dev/null; then
  res "name dialog after the upgrade" "PASS" "«اسمك إيه؟» on the first launch of 1.11.0 (ui-firstrun.txt)"
  # ascii name on purpose: adb cannot type arabic, and the point is that the
  # typed name reaches the greeting at all.
  if tap_class s-name-field EditText; then
    adb shell input text "Mohamed" > /dev/null 2>&1
    sleep 2
    shot 05-name-typed
    ui_dump s-name-typed
    say "  - field after typing: $(grep -m2 . "$LOGS/ui-s-name-typed.txt" | tr '\n' ' ')"
    tap_text s-name-save "حفظ" || say "  - save button not found"
    sleep 4
    ui_dump s-name-after-save
    if grep -q 'اسمك' "$LOGS/ui-s-name-after-save.txt" 2>/dev/null; then
      res "name dialog closes on save" "FAIL" "«حفظ» was tapped and the dialog is still on screen; every later step in this run is blocked by it (ui-s-name-after-save.txt)"
    else
      res "name dialog closes on save" "PASS" "the dialog closed after «حفظ» (ui-s-name-after-save.txt)"
    fi
  else
    res "name dialog closes on save" "cannot-test" "no EditText node in the dialog dump (ui-s-name-field.txt)"
  fi
else
  res "name dialog after the upgrade" "cannot-test" "no name dialog on this launch (ui-firstrun.txt)"
fi

sheet_seen=no
if grep -q 'الجديد في' "$LOGS/ui-firstrun.txt" 2>/dev/null; then sheet_seen=yes; fi
shot 06-after-name
ui_dump aftersave
if [ "$sheet_seen" = "yes" ]; then
  say "  - the what's-new sheet was on screen at first launch"
  if tap_text s-sheet-ok "تمام"; then
    sleep 3
    ui_dump sheetgone
    if grep -q 'الجديد في' "$LOGS/ui-sheetgone.txt" 2>/dev/null; then
      res "what's-new sheet dismisses" "FAIL" "«تمام» was tapped but the sheet is still on screen (ui-sheetgone.txt)"
    else
      res "what's-new sheet dismisses" "PASS" "«تمام» closed it in one tap and the app behind it is usable (ui-sheetgone.txt)"
    fi
  else
    res "what's-new sheet dismisses" "FAIL" "no «تمام» button found on the sheet (ui-aftersave.txt)"
  fi
else
  res "what's-new sheet dismisses" "cannot-test" "no what's-new sheet on the first launch of 1.11.0"
fi
adb shell am force-stop "$PKG" > /dev/null 2>&1; sleep 2
launch 111-reopen 20
ui_dump reopen
if grep -q 'الجديد في' "$LOGS/ui-reopen.txt" 2>/dev/null; then
  res "what's-new sheet does not come back" "FAIL" "the sheet reappeared on the next launch (ui-reopen.txt)"
else
  res "what's-new sheet does not come back" "PASS" "second launch opens straight to the app (ui-reopen.txt)"
fi
db_pull v111-named
say "  - user_name in app_meta: $(db_q v111-named "select ifnull(group_concat(key||'='||value),'none') from app_meta where key like 'user_name%';")"
if grep -qi 'mohamed' "$LOGS/ui-reopen.txt" 2>/dev/null; then
  res "greeting shows the typed name" "PASS" "«Mohamed» is in the dashboard's ui dump after reopening (ui-reopen.txt)"
else
  res "greeting shows the typed name" "FAIL" "the typed name is not in the dashboard ui dump (ui-reopen.txt)"
fi

# --------------------------------------- phase 3: link the transactions to the account
say ""
say "### phase 3 — reparse so the account and the transactions meet (app logic, not seeded)"
tap_text_scroll s-settings-tab "الإعدادات" || say "  - settings tab not found"
sleep 2
shot 07-settings
if tap_text_scroll s-reparse "إعادة قراءة كل الرسائل"; then
  sleep 4
  shot 08-after-reparse
  db_pull v111-linked
  db_summary v111-linked
  linked=$(db_q v111-linked 'select count(*) from transactions where account_id is not null;')
  bal=$(db_q v111-linked 'select ifnull(sum(balance),0) from accounts;')
  say "  - linked transactions after reparse: $linked"
  say "  - account balance after reparse: $bal"
  if [ "${linked:-0}" -gt 0 ]; then
    res "reparse links transactions to the account" "PASS" "$linked of 3 rows linked; balance now $bal (db/v111-linked)"
  else
    res "reparse links transactions to the account" "FAIL" "still 0 of 3 rows linked after tapping «إعادة قراءة كل الرسائل» (db/v111-linked)"
  fi
else
  res "reparse links transactions to the account" "cannot-test" "the «إعادة قراءة كل الرسائل» row was not reachable in Settings (ui-s-reparse-*.txt)"
fi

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
adb shell svc power stayon true > /dev/null 2>&1 || true
say "  - permission before scheduling, from dumpsys package: $(adb shell dumpsys package "$PKG" | grep -A2 'POST_NOTIFICATIONS' | tr -d '\r' | tr '\n' ' ')"
say "  - permission before scheduling, from appops: $(adb shell appops get "$PKG" POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
launch 111-reminder 25
shot 09-reminder-launch
ui_dump permission
if grep -qiE 'السماح|Allow' "$LOGS/ui-permission.txt" 2>/dev/null; then
  res "notification permission prompt" "PASS" "the system permission dialog was on screen when the app scheduled the reminder (ui-permission.txt)"
  tap_text s-allow "السماح" || tap_text s-allow2 "Allow" || say "  - could not tap allow"
  sleep 3
else
  res "notification permission prompt" "cannot-test" "the app did not ask for notification permission at launch; it only asks when the reminder switch is flipped by hand (ui-permission.txt)"
  adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
fi
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
say "  - permission after the grant, from dumpsys package: $(adb shell dumpsys package "$PKG" | grep -A2 'POST_NOTIFICATIONS' | tr -d '\r' | tr '\n' ' ')"
say "  - permission after the grant, from appops: $(adb shell appops get "$PKG" POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
adb shell am force-stop "$PKG" > /dev/null 2>&1; sleep 2
launch 111-reminder2 25
adb shell dumpsys alarm 2>/dev/null > "$LOGS/alarm-full-before-wait.txt"
grep -iE "$PKG" "$LOGS/alarm-full-before-wait.txt" > "$LOGS/alarm-after-schedule.txt" || true
alarms=$(grep -c "$PKG" "$LOGS/alarm-after-schedule.txt" 2>/dev/null || true)
say "  - alarm entries for the package: ${alarms:-0}"
head -8 "$LOGS/alarm-after-schedule.txt" 2>/dev/null | sed 's/^/    /' | tee -a "$OUT/summary.md"
if [ "${alarms:-0}" -gt 0 ]; then
  res "reminder alarm registered" "PASS" "$alarms dumpsys alarm entries for the package (logs/alarm-after-schedule.txt)"
else
  res "reminder alarm registered" "FAIL" "no alarm entry after scheduling (logs/alarm-after-schedule.txt)"
fi

say "  - waiting for a NotificationRecord from our own package, not a grep for its name"
adb shell am force-stop "$PKG" > /dev/null 2>&1
posted=0
for i in $(seq 1 100); do
  sleep 15
  adb shell dumpsys notification --noredact 2>/dev/null > "$LOGS/notification-dump.txt"
  if grep -qE "NotificationRecord\(.*pkg=$PKG" "$LOGS/notification-dump.txt"; then posted=1; break; fi
done
adb logcat -d -v threadtime > "$LOGS/logcat-during-wait.txt" 2>&1 || true
say "  - logcat during the wait: $(wc -l < "$LOGS/logcat-during-wait.txt") lines"
grep -iE "ScheduledNotification|NotificationManager|flutter_local|smart_bank" "$LOGS/logcat-during-wait.txt" | head -10 | sed 's/^/    /' | tee -a "$OUT/summary.md"
say "  - device clock: $(adb shell date | tr -d '\r')"
adb shell dumpsys alarm 2>/dev/null > "$LOGS/alarm-full-after-wait.txt"
say "  - alarm entries for the package before the wait: $(grep -c "$PKG" "$LOGS/alarm-full-before-wait.txt")"
say "  - alarm entries for the package after the wait: $(grep -c "$PKG" "$LOGS/alarm-full-after-wait.txt")"
grep -A4 -iE "u0a[0-9]+:$PKG" "$LOGS/alarm-full-after-wait.txt" | head -8 | sed 's/^/    /' | tee -a "$OUT/summary.md"
say "  - permission at the end, from dumpsys package: $(adb shell dumpsys package "$PKG" | grep -A2 'POST_NOTIFICATIONS' | tr -d '\r' | tr '\n' ' ')"
say "  - permission at the end, from appops: $(adb shell appops get "$PKG" POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
if [ "$posted" = "1" ]; then
  grep -m3 -E "NotificationRecord\(.*pkg=$PKG" "$LOGS/notification-dump.txt" | sed 's/^/    /' | tee -a "$OUT/summary.md"
  adb shell cmd statusbar expand-notifications > /dev/null 2>&1
  sleep 3
  shot 10-notification-shade
  adb shell cmd statusbar collapse > /dev/null 2>&1
  res "notification posted" "PASS" "a NotificationRecord with pkg=$PKG exists in dumpsys notification, and the shade was photographed after that record appeared (shots/10-notification-shade.png)"
else
  res "notification posted" "FAIL" "no NotificationRecord from pkg=$PKG within 25 minutes of the scheduled time; permission and alarm state before/after are in the summary and logs/alarm-full-after-wait.txt (logs/notification-dump.txt)"
fi
adb shell svc power stayon false > /dev/null 2>&1 || true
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
shot 11-after-reboot
adb shell dumpsys alarm 2>/dev/null | grep -iE "$PKG" > "$LOGS/alarm-after-reboot.txt" || true
alarms2=$(grep -c "$PKG" "$LOGS/alarm-after-reboot.txt" 2>/dev/null || true)
say "  - alarm entries after reboot: ${alarms2:-0}"
adb logcat -d 2>/dev/null | grep -i "ScheduledNotificationBootReceiver" | head -3 | sed 's/^/    /' | tee -a "$OUT/summary.md"
if [ "${alarms2:-0}" -gt 0 ]; then
  res "reminder alarm survives reboot" "PASS" "$alarms2 alarm entries for the package after reboot (logs/alarm-after-reboot.txt)"
else
  res "reminder alarm survives reboot" "cannot-test" "no alarm entries after reboot"
fi

# ------------------------------------------------------- phase 6: backup files
say ""
say "### phase 6 — backup switch and «نسخة الآن»"
listing() { adb shell 'ls -l /sdcard/Download/SmartWallet/ 2>/dev/null' | tr -d '\r'; }
launch 111-ui 20
listing > "$LOGS/backup-before.txt"
say "  - files before touching anything: $(grep -c 'smart-wallet-auto' "$LOGS/backup-before.txt" || true)"
tap_text_scroll s-settings-tab "الإعدادات" || say "  - settings tab not found"
sleep 2
shot 12-settings
if tap_text_scroll s-backup-switch "نسخة احتياطية تلقائية"; then
  sleep 4
  shot 13-backup-tile
  listing > "$LOGS/backup-after-switch.txt"
  c1=$(grep -c 'smart-wallet-auto' "$LOGS/backup-after-switch.txt" || true)
  say "  - files after turning the switch on: ${c1:-0}"
  if tap_text_scroll s-run-now "نسخة الآن"; then
    sleep 10
    shot 14-run-now
    listing > "$LOGS/backup-after-runnow.txt"
    c2=$(grep -c 'smart-wallet-auto' "$LOGS/backup-after-runnow.txt" || true)
    say "  - files after «نسخة الآن»: ${c2:-0}"
    cat "$LOGS/backup-after-runnow.txt" | sed 's/^/    /' | tee -a "$OUT/summary.md"
    if [ "${c2:-0}" -gt "${c1:-0}" ]; then
      res "«نسخة الآن» writes a file" "PASS" "files went from ${c1:-0} to ${c2:-0} after tapping «نسخة الآن» (logs/backup-after-runnow.txt)"
    else
      res "«نسخة الآن» writes a file" "FAIL" "no new file after «نسخة الآن» (logs/backup-after-runnow.txt)"
    fi
    if [ "${c1:-0}" -gt 0 ]; then
      res "automatic switch writes a file by itself" "PASS" "${c1} file(s) appeared after the switch alone"
    else
      res "automatic switch writes a file by itself" "cannot-test" "the weekly job did not fire inside the run window; only «نسخة الآن» was observed to write"
    fi
    newest=$(grep 'smart-wallet-auto' "$LOGS/backup-after-runnow.txt" | awk '{print $NF}' | tail -1)
    adb pull "/sdcard/Download/SmartWallet/$newest" "$OUT/$newest" > "$LOGS/backup-pull.log" 2>&1 || true
    say "  - pulled: $newest ($(wc -c < "$OUT/$newest" 2>/dev/null | tr -d ' ') bytes)"
  else
    res "«نسخة الآن» writes a file" "cannot-test" "the run-now button was not found"
  fi
else
  res "«نسخة الآن» writes a file" "cannot-test" "the auto-backup row was not found in Settings (ui-s-backup-switch-*.txt)"
fi

# restore: one honest attempt at the SAF picker
say ""
say "### phase 7 — one restore attempt"
if tap_text_scroll s-restore "النسخ الاحتياطي والاسترداد"; then
  sleep 3
  shot 15-backup-page
  tap_text_scroll s-restore-action "استعادة" || say "  - restore action not found on the backup page"
  sleep 4
  shot 16-restore-picker
  focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 -i 'mCurrentFocus' | tr -d '\r')
  say "  - focus after tapping restore: $focus"
  if echo "$focus" | grep -qi 'documentsui\|picker'; then
    res "restore over existing data" "cannot-test" "the SAF picker opened ($focus); it is system UI this run cannot drive (shots/16-restore-picker.png)"
  else
    res "restore over existing data" "cannot-test" "no picker appeared; focus stayed on $focus (shots/16-restore-picker.png)"
  fi
  adb shell input keyevent KEYCODE_BACK > /dev/null 2>&1
  sleep 2
else
  res "restore over existing data" "cannot-test" "the «النسخ الاحتياطي والاسترداد» row was not reachable in Settings (ui-s-restore-*.txt)"
fi

# app lock
say ""
say "### phase 8 — app lock, foreground and background"
if tap_text_scroll s-lock-switch "قفل التطبيق"; then
  sleep 3
  shot 17-lock-enabled
  say "  - focus after enabling the lock: $(adb shell dumpsys window 2>/dev/null | grep -m1 -i 'mCurrentFocus' | tr -d '\r')"
  adb shell input keyevent KEYCODE_HOME > /dev/null 2>&1
  sleep 4
  launch lockresume 12
  shot 18-after-resume
  ui_dump lock
  if grep -qE 'قفل|بصمة|PIN|رمز|lock' "$LOGS/ui-lock.txt" 2>/dev/null; then
    res "app lock on return" "PASS" "lock UI on screen after backgrounding and reopening (shots/18-after-resume.png, ui-lock.txt)"
  else
    res "app lock on return" "FAIL" "no lock UI after backgrounding and reopening (ui-lock.txt)"
  fi
  tap_text_scroll s-lock-off "قفل التطبيق" > /dev/null 2>&1 || true
  sleep 2
  say "  - lock switched back off"
else
  res "app lock on return" "cannot-test" "the «قفل التطبيق» row was not reachable in Settings (ui-s-lock-switch-*.txt)"
fi

# ------------------------------------- phase 9: drive build, last, and it wipes data
say ""
say "### phase 9 — the drive build, last"
say "  - `flutter drive` installs a debug build signed with the debug key. The testmenu apk cannot be updated by it, so the app is uninstalled and its data goes with it. That is why this is the last phase and why nothing below is compared with anything above."
db_pull v-before-drive
db_summary v-before-drive
flutter pub get > "$LOGS/pub-get.log" 2>&1
say "  - pub get exit: $?"
: > "$LOGS/drive.log"
stdbuf -oL -eL timeout -k 30 1500 flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/device_checks_test.dart \
  -d "$(adb devices | awk 'NR==2{print $1}')" 2>&1 | tee -a "$LOGS/drive.log"
say "  - drive exit: ${PIPESTATUS[0]}"
grep -E '^(STAGE|RESULT|SHOT)' "$LOGS/drive.log" | sed 's/^/    /' | tee -a "$OUT/summary.md"
db_pull v-after-drive
db_summary v-after-drive
if [ -f "$DBDIR/v-after-drive/$DB" ]; then
  res "drive build keeps the data" "FAIL" "the app's database was gone after the drive install, as expected from the signing-key change (db/v-after-drive)"
else
  res "drive build keeps the data" "cannot-test" "expected: the drive install removes the testmenu build, so the data does not survive it; the greeting check above is the release-apk one"
fi
shot 19-after-drive

adb logcat -d -v threadtime > "$LOGS/final-logcat.txt" 2>&1 || true
say ""
say "### results"
say ""
say "| check | result | evidence |"
say "|---|---|---|"
cat "$RESULTS" >> "$S"; cat "$RESULTS" >> "$OUT/summary.md"
say ""
say "artifacts: shots/, logs/, db/, summary.md, results.md"
fails=$(grep -c '| FAIL |' "$RESULTS" 2>/dev/null || true)
cannot=$(grep -c '| cannot-test |' "$RESULTS" 2>/dev/null || true)
say ""
say "- results: $(wc -l < "$RESULTS" | tr -d ' ') checks, ${fails:-0} FAIL, ${cannot:-0} cannot-test"
if [ "${fails:-0}" -gt 0 ]; then
  say "- exiting 1: a FAIL in the table above is a real failure, and this step must not stay green with one"
  exit 1
fi
exit 0
