#!/bin/bash
# Bench-only: two 1000-message runs back to back on one device, one session.
set -uo pipefail
mkdir -p shots logs manual-report
PKG=com.example.smart_bank_tracker_egypt
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
say() { echo "$*" >> "$S"; echo "$*"; }

publish() {
  grep -aE 'BENCH_' logs/drive.log > manual-report/bench.txt 2>/dev/null || true
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    git config user.email "actions@github.com"
    git config user.name "github-actions"
    git remote set-url origin "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" 2>/dev/null || true
    git add -f manual-report/ 2>/dev/null || true
    git commit -m "ci: bench numbers [skip ci]" > /dev/null 2>&1 || true
    git push origin HEAD:refs/heads/ci-bench-shots --force 2>&1 | tail -2
  fi
}
trap 'publish; exit 0' EXIT

adb wait-for-device
adb shell settings put global window_animation_scale 0 || true
adb shell settings put global transition_animation_scale 0 || true
adb shell settings put global animator_duration_scale 0 || true
adb install -r build/app/outputs/flutter-apk/app-debug.apk > logs/install.log 2>&1 || true
adb shell pm grant "$PKG" android.permission.READ_SMS || true
adb shell pm grant "$PKG" android.permission.RECEIVE_SMS || true
DEV=$(adb devices | awk 'NR==2{print $1}')
say "- device: $(adb shell getprop ro.build.version.release | tr -d '\r') on $DEV"
: > logs/drive.log
stdbuf -oL -eL timeout -k 30 1200 flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/manual_bench_test.dart \
  -d "$DEV" --no-pub --verbose 2>&1 | tee -a logs/drive.log
say "- drive exit: ${PIPESTATUS[0]}"
grep -a "BENCH_" logs/drive.log | sed 's/.*BENCH_/BENCH_/' >> "$S" || true
publish
exit 0
