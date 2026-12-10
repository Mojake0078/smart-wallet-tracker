#!/bin/bash
set -uo pipefail
mkdir -p shots logs
APK=build/app/outputs/flutter-apk/app-release.apk
echo "== apk =="
ls -l "$APK"
adb wait-for-device
adb shell settings put global window_animation_scale 0 || true
adb shell settings put global transition_animation_scale 0 || true
adb shell settings put global animator_duration_scale 0 || true
adb install -r "$APK" 2>&1 | tee logs/install.log
echo "== grant sms permission =="
adb shell pm grant com.example.smart_bank_tracker_egypt android.permission.READ_SMS 2>&1 | tee logs/grant.log || true
echo "== launch =="
adb shell am start -n com.example.smart_bank_tracker_egypt/.MainActivity 2>&1 | tee logs/launch.log
sleep 8
adb exec-out screencap -p > shots/00-launch.png
adb shell uiautomator dump /sdcard/ui0.xml > /dev/null 2>&1 || true
adb pull /sdcard/ui0.xml logs/ui0.xml > /dev/null 2>&1 || true
echo "== ui0 (first 40 lines) =="
head -c 3000 logs/ui0.xml || true
adb shell wm size | tee logs/wm-size.log
