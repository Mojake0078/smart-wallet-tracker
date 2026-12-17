#!/usr/bin/env bash
# بوابة مسار استقبال الرسايل: التحليل + اختبارات المسار.
#
# سكربت واحد بيتنادى من البوابة الرئيسية (tool/verify.sh) بسطر واحد، عشان
# البوابة تفضل مكان واحد للتحقق. السكربت ده مالوش أي أثر جانبي: بيقرا،
# بيشغّل، وبيرجّع كود خروج.
#
#   tool/verify.sh  ->  tool/repair_ingest_suite.sh
#
# بيفشل لو:
#   - flutter analyze طلّع أي error أو warning (info مسموح، زي ما هو متبع).
#   - أي اختبار في ملفات المسار فشل.
#
# ملاحظة: الاختبارات دي بتشتغل على جهاز المطوّر/CI من غير محاكي. اللي محتاج
# محاكي أو جهاز (Kotlin/Robolectric وتوصيل بث SMS حقيقي) مش هنا.
set -uo pipefail

cd "$(dirname "$0")/.." || exit 2

FILES=(
  test/sms_inbox_test.dart
  test/sms_inbox_drain_test.dart
  test/sms_permission_test.dart
  test/sms_access_flow_test.dart
  test/inbox_backlog_test.dart
  test/inbox_lifecycle_test.dart
  test/inbox_events_test.dart
  test/inbox_poll_test.dart
  test/inbox_poll_dispose_test.dart
  test/financial_integrity_test.dart
  test/repair_ingest_test.dart
  test/repair_ingest_ui_test.dart
)

echo "=== INGEST GATE: analyze ==="
ANALYZE_LOG="$(mktemp)"
flutter analyze lib/ > "$ANALYZE_LOG" 2>&1
# `flutter analyze` بيرجّع كود فشل لو فيه حتى info، والمسموح هنا info بس.
# الفشل الحقيقي هو وجود error/warning، أو إن التحليل نفسه ماوصلش لسطر نتيجة.
BLOCKING=$(grep -cE '^\s*(error|warning) •' "$ANALYZE_LOG")
SUMMARY=$(grep -cE 'issues found|No issues found' "$ANALYZE_LOG")
if [ "$BLOCKING" -ne 0 ] || [ "$SUMMARY" -eq 0 ]; then
  grep -E '^\s*(error|warning) •' "$ANALYZE_LOG" | head -50
  echo "INGEST GATE: FAIL (analyze: $BLOCKING blocking issue(s))"
  rm -f "$ANALYZE_LOG"
  exit 1
fi
rm -f "$ANALYZE_LOG"
echo "INGEST GATE: analyze clean (no errors, no warnings)"

echo "=== INGEST GATE: suite ==="
if ! flutter test "${FILES[@]}" --reporter compact; then
  echo "INGEST GATE: FAIL (suite)"
  exit 1
fi
echo "INGEST GATE: PASS"
