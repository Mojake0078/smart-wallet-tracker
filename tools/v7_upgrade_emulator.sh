#!/bin/bash
# بوابة v7 — البند ٦: ترقية على جهاز فوق 1.3.0.
#
# بيتشغّل جوه reactivecircus/android-emulator-runner بعد ما الـworkflow يبني
# الـAPK بتاع 1.3.0 (من التاج) والـAPK المدموج. الفشل اللي بيتلقط هنا
# (`no such column` أو رصيد اتحرك) مابيظهرش في أي اختبار بيفتح قاعدة جديدة،
# لأنه محتاج ملف قاعدة موجود من الإصدار اللي فات.
#
# المسار ده محفوظ في الملف مش في YAML عشان يتقرأ ويتعدّل ويتشاف في الريبو.
set -euxo pipefail

mkdir -p logs/upgrade
PKG=com.example.smart_bank_tracker_egypt
DB=smart_wallet_egypt_approved.db

# ١. 1.3.0 على الجهاز، وتشغيله مرة عشان ينشئ قاعدته بنفسه.
adb install -r old-1.3.0.apk
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 || true
sleep 30
adb shell am force-stop "$PKG"

# ٢. القاعدة اللي 1.3.0 عملها: لازم تكون v6 على الجهاز فعلاً.
adb shell "run-as $PKG ls -l databases" | tee logs/upgrade/old-databases.txt
adb shell "run-as $PKG cat databases/$DB" > logs/upgrade/on-device-v6.db
python3 tools/v7_upgrade_check.py old logs/upgrade/on-device-v6.db

# ٣. بيانات معروفة: فيكستشر متولّد من كود 1.3.0 نفسه، بأرصدة معروفة.
adb push test/fixtures/db_v6_full.db /data/local/tmp/db_v6_full.db
adb shell "run-as $PKG rm -f databases/$DB-wal databases/$DB-shm" || true
adb shell "run-as $PKG cp /data/local/tmp/db_v6_full.db databases/$DB"
adb shell "run-as $PKG cat databases/$DB" > logs/upgrade/before-upgrade.db

# ٤. المدموج فوقه، من غير إزالة البيانات.
adb install -r new-v7.apk
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 || true
sleep 45
adb shell am force-stop "$PKG"
adb shell "run-as $PKG cat databases/$DB" > logs/upgrade/after-upgrade.db
adb logcat -d -v threadtime > logs/upgrade/logcat.txt || true

# ٥. الأرصدة والصفوف زي ما هي، والملف بقى v7، ومفيش عمود ناقص.
python3 tools/v7_upgrade_check.py compare \
  logs/upgrade/before-upgrade.db logs/upgrade/after-upgrade.db

# ٦. التطبيق مافتحش على شاشة فاضية ومفيش عمود ناقص في اللوج.
if grep -qiE "no such column|Can't downgrade database" logs/upgrade/logcat.txt; then
  echo "FAIL: schema error in logcat"
  grep -iE "no such column|Can't downgrade database" logs/upgrade/logcat.txt | head -20
  exit 1
fi
adb shell "run-as $PKG ls -l databases" | tee -a logs/upgrade/after-databases.txt
