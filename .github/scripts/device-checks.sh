#!/bin/bash
# فحوصات الجهاز على الـAPK المنشور.
#
# اللي بيتحاسب هنا حاجة واحدة: هل اللي المستخدم نزّله بيشتغل زي ما المفروض على
# تليفون حقيقي. فالترتيب مقصود: 1.10.0 بيتحط الأول وبيتعمل فيه بيانات حقيقية
# (رسالة بنك)، وبعدين 1.11.0 بيتحط فوقه — مش تثبيت نضيف — والبيانات بتتقري من
# قاعدة البيانات نفسها اللي بنسحبها من الجهاز، مش من الشاشة.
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
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

mkdir -p "$SHOTS" "$LOGS" "$DBDIR"
: > "$OUT/summary.md"

say() { echo "$*" >> "$S"; echo "$*" >> "$OUT/summary.md"; echo "$*"; }

shot() { # shot <name>
  adb exec-out screencap -p > "$SHOTS/$1.png" 2>/dev/null || true
  say "- shot: $SHOTS/$1.png ($(wc -c < "$SHOTS/$1.png" 2>/dev/null | tr -d ' ') bytes)"
}

trap 'rc=$?; say "- script exit: $rc"; adb logcat -d -v threadtime > "$LOGS/exit-logcat.txt" 2>&1 || true; shot exit-screen; exit "$rc"' EXIT

say "## Device checks on the published APK"
say ""
say "- note: ${NOTE:-none}"
say "- 1.11.0 apk: $(sha256sum "$APK111" | cut -d' ' -f1) ($(wc -c < "$APK111" | tr -d ' ') bytes)"
say "- 1.10.0 apk: $(sha256sum "$APK110" | cut -d' ' -f1) ($(wc -c < "$APK110" | tr -d ' ') bytes)"

adb wait-for-device
adb shell settings put global window_animation_scale 0 || true
adb shell settings put global transition_animation_scale 0 || true
adb shell settings put global animator_duration_scale 0 || true
adb root > "$LOGS/adb-root.log" 2>&1 || true
sleep 3
adb wait-for-device
say "- device: $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop getprop 2>/dev/null; adb shell getprop ro.build.version.sdk | tr -d '\r'))"

db_pull() { # db_pull <label>
  local label="$1"
  local dir="$DBDIR/$label"
  mkdir -p "$dir"
  adb shell "run-as $PKG ls databases 2>/dev/null" > "$dir/run-as-ls.txt" 2>&1 || true
  for f in "$DB" "$DB-wal" "$DB-shm"; do
    adb pull "/data/data/$PKG/databases/$f" "$dir/$f" > "$dir/pull-$f.log" 2>&1 || true
  done
  if [ -f "$dir/$DB" ]; then
    say "- db[$label]: $(wc -c < "$dir/$DB" | tr -d ' ') bytes pulled"
  else
    say "- db[$label]: PULL FAILED (see $dir)"
  fi
}

db_counts() { # db_counts <label> -> prints counts and appends to summary
  local label="$1"
  local db="$DBDIR/$label/$DB"
  [ -f "$db" ] || { say "- counts[$label]: no database"; return 1; }
  local out
  out=$(sqlite3 "$db" "select 'transactions='||count(*) from transactions; select 'accounts='||count(*) from accounts; select 'accounts_balance_sum='||ifnull(sum(balance),0) from accounts; select 'txn_amount_sum='||ifnull(sum(amount),0) from transactions;" 2>&1)
  echo "$out" > "$DBDIR/$label/counts.txt"
  say "- counts[$label]:"
  say '```'
  say "$out"
  say '```'
}

# ---------------------------------------------------------------- 1.10.0 first
say ""
say "### step 1 — 1.10.0 installed first, then real data"
adb uninstall "$PKG" > "$LOGS/uninstall-before.log" 2>&1 || true
adb install -r "$APK110" > "$LOGS/install-110.log" 2>&1
say "- install 1.10.0: $(tail -1 "$LOGS/install-110.log")"
adb shell pm grant "$PKG" android.permission.READ_SMS > "$LOGS/grant.log" 2>&1 || true
adb shell pm grant "$PKG" android.permission.RECEIVE_SMS >> "$LOGS/grant.log" 2>&1 || true
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS >> "$LOGS/grant.log" 2>&1 || true
adb logcat -c || true
adb shell am start -W -n "$PKG/.MainActivity" >> "$LOGS/start-110.log" 2>&1 || true
sleep 20
shot 01-installed-1.10.0
adb shell dumpsys package "$PKG" | grep -m1 versionCode >> "$LOGS/versions.txt" 2>&1 || true

adb shell input keyevent KEYCODE_HOME > /dev/null 2>&1 || true
sleep 2
adb shell am kill "$PKG" > /dev/null 2>&1 || true
sleep 2
adb emu sms send 01012345678 "CIB: Your Credit Card ending with 6520 was used for EGP 250.00 at CARREFOUR EGYPT on 17-DEC-2026 09:15. Available credit limit is EGP 4750.00." > "$LOGS/sms.log" 2>&1 || true
inbox_rows() { adb shell content query --uri content://sms/inbox 2>/dev/null | grep -c 'address=' 2>/dev/null || true; }
for i in $(seq 1 20); do
  n=$(inbox_rows); n=${n:-0}
  [ "$n" -gt 0 ] && break
  sleep 3
done
say "- inbox rows: ${n:-0}"
adb shell am start -W -n "$PKG/.MainActivity" >> "$LOGS/start-110b.log" 2>&1 || true
sleep 25
shot 02-1.10.0-after-sms
db_pull before-upgrade
db_counts before-upgrade

# ---------------------------------------------------------------- 1.11.0 on top
say ""
say "### step 2 — 1.11.0 installed OVER 1.10.0 (no uninstall, no data wipe)"
adb install -r "$APK111" > "$LOGS/install-111.log" 2>&1
say "- install 1.11.0: $(tail -1 "$LOGS/install-111.log")"
if grep -q 'Success' "$LOGS/install-111.log"; then
  say "- install-over: PASS (installer accepted the upgrade)"
else
  say "- install-over: FAIL — see $LOGS/install-111.log"
fi
adb shell dumpsys package "$PKG" | grep -m1 versionCode >> "$LOGS/versions.txt" 2>&1 || true
adb logcat -c || true
adb shell am start -W -n "$PKG/.MainActivity" >> "$LOGS/start-111.log" 2>&1 || true
sleep 25
shot 03-1.11.0-name-prompt
db_pull after-upgrade
db_counts after-upgrade

say ""
say "### step 2b — data survived?"
b=$(grep -E 'transactions=' "$DBDIR/before-upgrade/counts.txt" 2>/dev/null || echo '')
a=$(grep -E 'transactions=' "$DBDIR/after-upgrade/counts.txt" 2>/dev/null || echo '')
say "- before: ${b:-none}"
say "- after:  ${a:-none}"
if [ -n "$b" ] && [ "$b" = "$a" ]; then
  say "- data survival: PASS (same row counts before and after the upgrade)"
else
  say "- data survival: FAIL or unreadable — compare $DBDIR/before-upgrade with $DBDIR/after-upgrade"
fi

# ---------------------------------------------------------------- UI flows
say ""
say "### step 3 — UI flows (name prompt, backup, lock) on the same commit"
say "- note: these run through flutter drive, which installs a debug build of the same commit 9def05c over the release build (same package, same signing key, data kept). The install-over and data-survival evidence above is from the published release APK itself."
(cd android && ./gradlew --stop) > /dev/null 2>&1 || true
pkill -f GradleDaemon > /dev/null 2>&1 || true
sleep 2
: > "$LOGS/drive.log"
stdbuf -oL -eL timeout -k 30 1500 flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/device_checks_test.dart \
  -d "$(adb devices | awk 'NR==2{print $1}')" \
  --no-pub 2>&1 | tee -a "$LOGS/drive.log"
DRIVE_RC=${PIPESTATUS[0]}
say "- drive exit: $DRIVE_RC"
say '```'
tail -25 "$LOGS/drive.log" >> "$OUT/summary.md"
say '```'
shot 04-after-drive
db_pull after-drive
db_counts after-drive

# ---------------------------------------------------------------- backup files
say ""
say "### step 4 — backup files on the device"
ls_out=$(adb shell 'ls -l /sdcard/Download/SmartWallet/ 2>/dev/null' | tr -d '\r')
echo "$ls_out" > "$LOGS/backup-files.txt"
say '```'
say "${ls_out:-<no folder>}"
say '```'
count=$(echo "$ls_out" | grep -c 'smart-wallet-auto-.*\.json' || true)
say "- backup files found: ${count:-0}"
if [ "${count:-0}" -ge 1 ]; then
  adb shell 'ls -l /sdcard/Download/SmartWallet/' > "$OUT/backup-listing.txt" 2>&1 || true
  newest=$(echo "$ls_out" | grep 'smart-wallet-auto-' | awk '{print $NF}' | tail -1)
  adb pull "/sdcard/Download/SmartWallet/$newest" "$OUT/$newest" > "$LOGS/backup-pull.log" 2>&1 || true
  say "- pulled backup: $OUT/$newest ($(wc -c < "$OUT/$newest" 2>/dev/null | tr -d ' ') bytes)"
fi

# ---------------------------------------------------------------- notification
say ""
say "### step 5 — notification state"
adb shell dumpsys notification --noredact 2>/dev/null | grep -iE "$PKG|subscriptions" > "$LOGS/notification-dump.txt" || true
posted=$(grep -c 'NotificationRecord' "$LOGS/notification-dump.txt" 2>/dev/null || true)
say "- notification records mentioning the app: ${posted:-0}"
adb shell dumpsys alarm 2>/dev/null | grep -iE "$PKG" > "$LOGS/alarm-dump.txt" || true
alarms=$(grep -c "$PKG" "$LOGS/alarm-dump.txt" 2>/dev/null || true)
say "- alarm entries mentioning the app: ${alarms:-0}"
say '```'
head -12 "$LOGS/alarm-dump.txt" 2>/dev/null
say '```'

# ---------------------------------------------------------------- reboot
say ""
say "### step 6 — reboot, then look again"
adb reboot > /dev/null 2>&1 || true
adb wait-for-device
for i in $(seq 1 60); do
  b=$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$b" = "1" ] && break
  sleep 5
done
say "- rebooted, boot_completed=$(adb shell getprop sys.boot_completed | tr -d '\r')"
sleep 20
shot 05-after-reboot
adb shell dumpsys alarm 2>/dev/null | grep -iE "$PKG" > "$LOGS/alarm-after-reboot.txt" || true
alarms2=$(grep -c "$PKG" "$LOGS/alarm-after-reboot.txt" 2>/dev/null || true)
say "- alarm entries after reboot: ${alarms2:-0}"
say '```'
head -12 "$LOGS/alarm-after-reboot.txt" 2>/dev/null
say '```'

adb logcat -d -v threadtime > "$LOGS/final-logcat.txt" 2>&1 || true
say ""
say "### evidence"
say "- shots: $SHOTS"
say "- logs: $LOGS"
say "- databases: $DBDIR"
exit 0
