#!/bin/bash
# This branch runs the manual checklist suite. The workflow already built the
# release APK; the debug APK is built here because the checklist needs the
# kDebugMode-only tools (the 14-scenario simulator and the 1000-message test).
set -uo pipefail
mkdir -p shots logs manual-report
echo "- building debug APK"
flutter build apk --debug 2>&1 | tail -5
ls -l build/app/outputs/flutter-apk/ || true
bash .github/scripts/manual-steps.sh
exit 0
