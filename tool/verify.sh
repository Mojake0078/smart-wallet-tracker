#!/usr/bin/env bash
# مسار واحد للتحقق — One verification path.
#
# The steps below are CI's gates: the same commands, in the same order, with the
# same settings (flutter 3.50.3, `--no-fatal-infos lib/`, `--reporter expanded`,
# `--enforce-lockfile`, `--no-daemon`). The workflow calls this script, so a gate
# cannot exist in one place and not the other.
#
# The android steps run under a JDK 21 window (Robolectric with SDK 36) while the
# Dart steps stay on 17: VERIFY_JAVA21 is the path the android steps use, and a
# run without it is BLOCKED, never green.
#
#   ./tool/verify.sh            # كل خطوات CI التي لا تحتاج محاكيًا
#   ./tool/verify.sh --list     # what runs, in order
#   ./tool/verify.sh --only N   # one step, while iterating (never prints GREEN)
#   ./tool/verify.sh --ci       # the workflow's entry point
#
# GREEN is printed only when every declared step ran and passed. A step that
# could not run is BLOCKED and the command is not green: a run that proves half
# the gates is not a green run, it is half a run.
set -uo pipefail

FLUTTER_PIN="3.50.3"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

MODE="local"
ONLY=""
for arg in "$@"; do
  case "$arg" in
    --list)   MODE="list" ;;
    --ci)     MODE="ci" ;;
    --only=*) ONLY="${arg#--only=}" ;;
    -h|--help) MODE="help" ;;
    *) echo "verify: unknown argument: $arg" >&2; exit 64 ;;
  esac
done

# ---------------------------------------------------------------- the steps
# id | title | command
# The list is the single source of truth for both this script and CI.
STEP_ID=(pubget analyze focus-bank focus-integrity focus-migration focus-parser suite android-app android-modules)
STEP_TITLE=(
  "pub get"
  "analyze lib/"
  "focused: bank formats"
  "focused: financial integrity"
  "focused: database migration"
  "focused: parser accuracy"
  "full test suite (includes every golden and capture)"
  "android: app unit tests"
  "android: every module's unit tests"
)
STEP_CMD=(
  "flutter pub get --enforce-lockfile"
  "flutter analyze --no-fatal-infos lib/"
  "flutter test test/bank_formats_test.dart --reporter expanded"
  "flutter test test/financial_integrity_test.dart --reporter expanded"
  "flutter test test/database_migration_test.dart --reporter expanded"
  "flutter test test/parser_accuracy_test.dart --reporter expanded"
  "flutter test --reporter expanded"
  'cd android && ok=0; for a in 1 2 3; do JAVA_HOME="$VERIFY_JAVA21" ./gradlew :app:testDebugUnitTest --no-daemon && { ok=1; break; }; echo "gradle attempt $a failed"; sleep $((a*45)); done; [ "$ok" = 1 ]'
  'cd android && JAVA_HOME="$VERIFY_JAVA21" ./gradlew testDebugUnitTest --no-daemon --continue -x :flutter_plugin_android_lifecycle:testDebugUnitTest'
)

if [ "$MODE" = "help" ]; then
  sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 0
fi

if [ "$MODE" = "list" ]; then
  printf 'flutter pin: %s\n\n' "$FLUTTER_PIN"
  for i in "${!STEP_ID[@]}"; do
    printf '%d  %-8s  %s\n     %s\n' "$((i + 1))" "${STEP_ID[$i]}" "${STEP_TITLE[$i]}" "${STEP_CMD[$i]}"
  done
  exit 0
fi

# ------------------------------------------------------------- the preflight
# A precondition that is not met is not a pass and not a failure of the change:
# it is BLOCKED, and it stops the run from claiming green.
BLOCKED_REASON=()

preflight() {
  if ! command -v flutter >/dev/null 2>&1; then
    echo "verify: flutter is not on PATH" >&2
    exit 2
  fi
  local have
  have="$(flutter --version 2>/dev/null | awk 'NR==1{print $2}')"
  if [ "$have" != "$FLUTTER_PIN" ]; then
    # Golden bytes come from the engine, so a different Flutter is a different
    # comparison. CI pins 3.24.5; a local run on anything else cannot claim it.
    echo "verify: flutter is $have, CI pins $FLUTTER_PIN" >&2
    echo "verify: captures compare pixels rendered by the engine; run CI's version:" >&2
    echo "        git clone -b $FLUTTER_PIN --depth 1 https://github.com/flutter/flutter.git \$HOME/flutter-$FLUTTER_PIN" >&2
    exit 2
  fi
  if [ ! -x android/gradlew ]; then
    BLOCKED_REASON+=("android/gradlew is missing: CI generates it (gradle wrapper --gradle-version 8.14)")
  fi
  if [ -z "${ANDROID_HOME:-}${ANDROID_SDK_ROOT:-}" ] && [ ! -f android/local.properties ]; then
    BLOCKED_REASON+=("no Android SDK: set ANDROID_HOME or write android/local.properties (CI does)")
  fi
  export VERIFY_JAVA21="${VERIFY_JAVA21:-}"
  if [ -z "${VERIFY_JAVA21}" ]; then
    # Robolectric with SDK 36 needs JDK 21; the Dart steps need 17. A run that
    # cannot switch is not a run that passed the android gates.
    BLOCKED_REASON+=("VERIFY_JAVA21 is not set: the android steps need a JDK 21 path (the Dart steps stay on 17)")
  fi
  if [ "$(uname -s)" != "Linux" ]; then
    # CI renders on ubuntu. Another host renders the same widgets with another
    # rasteriser, so the pixel comparison is not the same comparison.
    BLOCKED_REASON+=("captures compare pixels rendered on ubuntu; this host is $(uname -s)")
  fi
}
preflight

if [ "${#BLOCKED_REASON[@]}" -gt 0 ] && [ "$MODE" != "ci" ]; then
  printf 'verify: blocked before the first step:\n' >&2
  printf '  - %s\n' "${BLOCKED_REASON[@]}" >&2
fi

# ----------------------------------------------------------------- the runner
LOGDIR="$(mktemp -d)"
trap 'rm -rf "$LOGDIR"' EXIT

VERDICT=()
DETAIL=()
FAILED_STEPS=()

# Files named in a failure, so the report points at a file instead of a wall of
# test output. Only paths that exist in the tree are printed.
named_files() {  # named_files <log>
  {
    # analyzer: only the error/warning lines, not the infos around them
    grep -E '^ *(error|warning) • ' "$1" 2>/dev/null \
      | grep -Eo '(lib|test|android|tool)/[A-Za-z0-9_./-]+\.(dart|kt|java)(:[0-9]+(:[0-9]+)?)?'
    # the tests that actually failed: the reporter marks each with [E] and
    # prints the command that reruns exactly that one. Listing every test file
    # the log mentions is not a name, it is the alphabet.
    grep -F '[E]' "$1" 2>/dev/null \
      | grep -Eo '/[A-Za-z0-9_./-]*test/[A-Za-z0-9_./-]+_test\.dart'
    grep -Eo 'dart test /[A-Za-z0-9_./-]+_test\.dart' "$1" 2>/dev/null | sed 's|^dart test ||'
    # the reference capture the failure disagreed with, in either wording
    grep -Eo 'golden image "[^"]+\.png"' "$1" 2>/dev/null | sed 's|^golden image "||; s|"$||'
    grep -Eo 'Golden "[^"]+\.png"' "$1" 2>/dev/null | sed 's|^Golden "||; s|"$||'
  } | sed 's/:[0-9]*:[0-9]*$//' | sort -u \
    | while read -r f; do
        case "$f" in
          /*) [ -e "$f" ] && echo "${f#"$PWD"/}" ;;
          *) if [ -e "$f" ]; then echo "$f"; elif [ -e "test/$f" ]; then echo "test/$f"; fi ;;
        esac
      done \
    | head -20
}

run_step() {  # run_step <index>
  local i="$1" id="${STEP_ID[$1]}" log="$LOGDIR/$1.log" rc
  printf '\n===== %d/%d  %s\n' "$((i + 1))" "${#STEP_ID[@]}" "${STEP_TITLE[$i]}"
  printf '$ %s\n' "${STEP_CMD[$i]}"
  bash -c "${STEP_CMD[$i]}" 2>&1 | tee "$log"
  rc="${PIPESTATUS[0]}"
  if [ "$rc" -eq 0 ]; then
    VERDICT[$i]="PASS"
    DETAIL[$i]=""
  else
    VERDICT[$i]="FAIL"
    local files
    files="$(named_files "$log")"
    DETAIL[$i]="$files"
    FAILED_STEPS+=("${STEP_TITLE[$i]}")
    if [ -n "$files" ]; then
      printf '\nverify: %s failed, in:\n' "$id"
      printf '  %s\n' $files
    fi
  fi
}

if [ -n "$ONLY" ]; then
  # A single step is for iterating, never for a verdict: it prints PARTIAL.
  idx=$((ONLY - 1))
  if [ "$idx" -lt 0 ] || [ "$idx" -ge "${#STEP_ID[@]}" ]; then
    echo "verify: --only takes 1..${#STEP_ID[@]}" >&2
    exit 64
  fi
  run_step "$idx"
  printf '\nPARTIAL: one step ran (%s). Not a verdict; the full run is ./tool/verify.sh\n' "${STEP_TITLE[$idx]}"
  [ "${VERDICT[$idx]}" = "PASS" ] || exit 1
  exit 0
fi

for i in "${!STEP_ID[@]}"; do
  run_step "$i"
done

# ------------------------------------------------------------- the captures
# The suite compares every reference capture itself (test/shot_helper.dart).
# These two checks make the comparison's own preconditions visible: a baseline
# that was silently written is not a comparison, and a reference that vanished
# is a shot that stopped being checked.
CAPTURE_NOTE=""
if [ -d test/failures ]; then
  new_baselines="$(find test/failures -name '*_newBaseline.png' 2>/dev/null | wc -l | tr -d ' ')"
  if [ "$new_baselines" != "0" ]; then
    CAPTURE_NOTE="$new_baselines new baseline(s) were written to test/failures instead of being compared"
  fi
fi
refs="$(find test/shots test/goldens -name '*.png' 2>/dev/null | wc -l | tr -d ' ')"
[ "$refs" -gt 0 ] || CAPTURE_NOTE="${CAPTURE_NOTE:+$CAPTURE_NOTE; }no reference captures found under test/shots or test/goldens"

# أساس اللقطات بيتولد على main، والفرع بياخده زي ما هو.
#
# فرع اتفرّع من نقطة قديمة بيجي معاه نسخته من test/shots، والصور دي مرسومة على
# الثيم والخطوط اللي كانت وقتها. لما بتنزل على الفرع الجديد، كل اختبار لقطة
# بيقارن رسم جديد بأساس قديم: 38 لقطة حمرا والرئيسية بفرق 78%، ومفيش حاجة في
# الكود اتغيرت. الفحص ده بيمنع النمط ده مرة واحدة: أي صورة موجودة على main
# لازم تكون **مطابقة بايت ببايت** هنا. الصور الجديدة (اللي مش على main) مسموحة
# — دي بتاعة الميزة نفسها.
#
# إعادة تثبيت أساس موجود بتحصل على main بعد الدمج (بعد رندر CI)، مش على الفرع.
SHOT_DRIFT=""
if git rev-parse --git-dir >/dev/null 2>&1; then
  # الشيك أوت في CI بيجيب الفرع لوحده (depth 1)، فـ`git fetch origin main`
  # بيسيب FETCH_HEAD ومابيعملش ref/remotes/origin/main. الـrefspec الصريح
  # بيعمل المرجع، وإلا الفحص يبقى BLOCKED على طول.
  git fetch --quiet --depth=1 origin '+refs/heads/main:refs/remotes/origin/main' >/dev/null 2>&1 || true
  if git rev-parse --verify --quiet origin/main >/dev/null 2>&1; then
    # المقارنة بين **كوميت الفرع** وmain، مش بين main والشجرة: اختبار لقطة
    # بيكتب أساس من نفسه (autoUpdate) بيسيب الملف متغيّر في الشجرة، وكان
    # بيطلع كأن الفرع غيّر صورة — والملف في الكوميت أصلاً زي main بالظبط.
    while IFS= read -r shot; do
      [ -n "$shot" ] || continue
      git cat-file -e "origin/main:$shot" 2>/dev/null || continue
      SHOT_DRIFT="${SHOT_DRIFT:+$SHOT_DRIFT }$shot"
    done <<SHOTLIST
$(git diff --name-only origin/main...HEAD -- test/shots test/goldens 2>/dev/null)
SHOTLIST
  elif [ "${CI:-}" = "true" ]; then
    BLOCKED_REASON+=("captures: origin/main unavailable, baselines could not be compared")
  fi
fi
if [ -n "$SHOT_DRIFT" ]; then
  VERDICT+=("FAIL")
  DETAIL+=("$SHOT_DRIFT")
  STEP_TITLE+=("captures: baselines match main")
  FAILED_STEPS+=("captures: baselines match main")
fi

# لقطة اتكتبت فوق أساسها وهي شغالة: الاختبار ده بيكتب الصورة بدل ما يقارنها،
# فأي تغيير في الشكل بيعدي من غير ما حد يشوفه. الملف هنا متغيّر في الشجرة بعد
# ما الـsuite خلص، والكوميت مش فيه التغيير ده.
SHOT_REWRITTEN=""
SHOT_REWRITTEN="$(git status --porcelain -- test/shots test/goldens 2>/dev/null | awk '$1=="M" || $1=="MM" {print $2}' | tr '\n' ' ')"
if [ -n "${SHOT_REWRITTEN// /}" ]; then
  VERDICT+=("FAIL")
  DETAIL+=("$SHOT_REWRITTEN")
  STEP_TITLE+=("captures: no baseline rewritten in place")
  FAILED_STEPS+=("captures: no baseline rewritten in place")
fi
if [ -n "$CAPTURE_NOTE" ]; then
  VERDICT+=("FAIL")
  DETAIL+=("$CAPTURE_NOTE")
  STEP_TITLE+=("captures: references intact")
  FAILED_STEPS+=("captures: references intact")
fi

# ------------------------------------------------------------------ the verdict
printf '\n===== result\n'
failed=0
for i in "${!STEP_TITLE[@]}"; do
  printf '  %-58s %s\n' "${STEP_TITLE[$i]}" "${VERDICT[$i]}"
  [ "${VERDICT[$i]}" = "PASS" ] || failed=$((failed + 1))
done

if [ "$failed" -eq 0 ] && [ "${#BLOCKED_REASON[@]}" -eq 0 ]; then
  printf '\nGREEN: all %d steps ran and passed, on flutter %s.\n' "${#STEP_TITLE[@]}" "$FLUTTER_PIN"
  exit 0
fi

printf '\nNOT GREEN: %d of %d steps did not pass.\n' "$failed" "${#STEP_TITLE[@]}"
if [ "${#BLOCKED_REASON[@]}" -gt 0 ]; then
  printf 'blocked:\n'
  printf '  - %s\n' "${BLOCKED_REASON[@]}"
fi
for i in "${!STEP_TITLE[@]}"; do
  if [ "${VERDICT[$i]}" != "PASS" ] && [ -n "${DETAIL[$i]}" ]; then
    printf 'named in %s:\n' "${STEP_TITLE[$i]}"
    printf '  %s\n' ${DETAIL[$i]}
  fi
done
exit 1
