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
  "full test suite"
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
  'cd android && ok=0; for a in 1 2 3; do JAVA_HOME="$VERIFY_JAVA21" ./gradlew :app:testDebugUnitTest --no-daemon $ROBOLECTRIC_FLAGS && { ok=1; break; }; if [ "$a" -lt 3 ]; then echo "gradle attempt $a failed — retrying; a download error (Maven 429) shows up as a failing classMethod too"; sleep $((a*45)); else echo "gradle attempt $a failed — LAST attempt: this is a real failure, not a retry"; fi; done; [ "$ok" = 1 ]'
  'cd android && ok=0; for a in 1 2 3; do JAVA_HOME="$VERIFY_JAVA21" ./gradlew testDebugUnitTest --no-daemon --continue -x :flutter_plugin_android_lifecycle:testDebugUnitTest $ROBOLECTRIC_FLAGS && { ok=1; break; }; if [ "$a" -lt 3 ]; then echo "gradle attempt $a failed — retrying; a download error (Maven 429) shows up as a failing classMethod too"; sleep $((a*45)); else echo "gradle attempt $a failed — LAST attempt: this is a real failure, not a retry"; fi; done; [ "$ok" = 1 ]'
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
    # CI pins one Flutter; a local run on another version is not the same gate.
    echo "verify: flutter is $have, CI pins $FLUTTER_PIN" >&2
    echo "verify: run CI's version:" >&2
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
  # Robolectric بينزّل حزم android-all من Maven Central في كل رن، وMaven بيرد
  # 429 على IPs الـrunners المشتركة (وقع مرتين على main في ٢٥ ديسمبر ٢٠٢٦،
  # والـretry التلاتة في الخطوة مش نافع لأنه rate limit على الـIP مش على الطلب).
  # الـworkflow بيكاش ~/.m2/repository/org/robolectric، ولما الكاش يرجع hit
  # بيمرّر ROBOLECTRIC_OFFLINE=true ومجلد مسطّح فيه نفس الحزم، فبنشغّل
  # Robolectric منه على طول من غير شبكة.
  #
  # الشرط: الحزم لازم تكون موجودة فعلاً. offline بحزمة ناقصة بيفشل الاختبارات
  # بدل ما يصلّحها، فلو أي حزمة مش موجودة بنرجع للتنزيل العادي (اللي بيشتغل
  # لما Maven ما يكونش بيرد 429).
  ROBOLECTRIC_FLAGS=""
  if [ "${ROBOLECTRIC_OFFLINE:-false}" = "true" ] && [ -n "${ROBOLECTRIC_JARS_DIR:-}" ]; then
    missing=0
    for jar in android-all-instrumented-11-robolectric-6757853-i7.jar \
               android-all-instrumented-16-robolectric-13921718-2-i7.jar; do
      [ -f "$ROBOLECTRIC_JARS_DIR/$jar" ] || missing=1
    done
    if [ "$missing" -eq 0 ]; then
      ROBOLECTRIC_FLAGS="-Drobolectric.offline=true -Drobolectric.dependency.dir=$ROBOLECTRIC_JARS_DIR"
      echo "verify: robolectric offline from $ROBOLECTRIC_JARS_DIR"
    else
      echo "verify: robolectric cache is incomplete, downloading as usual" >&2
    fi
  fi
  export ROBOLECTRIC_FLAGS
  if [ -z "${VERIFY_JAVA21}" ]; then
    # Robolectric with SDK 36 needs JDK 21; the Dart steps need 17. A run that
    # cannot switch is not a run that passed the android gates.
    BLOCKED_REASON+=("VERIFY_JAVA21 is not set: the android steps need a JDK 21 path (the Dart steps stay on 17)")
  fi
}
preflight

if [ "${#BLOCKED_REASON[@]}" -gt 0 ] && [ "$MODE" != "ci" ]; then
  printf 'verify: blocked before the first step:\n' >&2
  printf '  - %s\n' "${BLOCKED_REASON[@]}" >&2
fi

# ----------------------------------------------------------------- the runner
# VERIFY_LOG_DIR (CI sets it under runner.temp) keeps the per-step logs so the
# workflow can upload them as an artifact when a gate fails; without it the
# logs are a temp dir removed on exit, exactly as before.
if [ -n "${VERIFY_LOG_DIR:-}" ]; then
  LOGDIR="$VERIFY_LOG_DIR"
  mkdir -p "$LOGDIR"
else
  LOGDIR="$(mktemp -d)"
  trap 'rm -rf "$LOGDIR"' EXIT
fi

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

# Diagnostics: name the failing gates and tests where they can be read
# without admin log access — the run's Step Summary and error annotations.
# This only reports; the exit code above is unchanged.
for i in "${!STEP_TITLE[@]}"; do
  if [ "${VERDICT[$i]}" != "PASS" ]; then
    printf '::error title=verify gate failed::%s (%s)\n' "${STEP_TITLE[$i]}" "${STEP_ID[$i]}"
  fi
done
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    printf '## verify: NOT GREEN (%d of %d steps did not pass)\n\n' "$failed" "${#STEP_TITLE[@]}"
    for i in "${!STEP_TITLE[@]}"; do
      printf -- '- %s (%s): **%s**\n' "${STEP_TITLE[$i]}" "${STEP_ID[$i]}" "${VERDICT[$i]}"
    done
    if [ "${#BLOCKED_REASON[@]}" -gt 0 ]; then
      printf '\nblocked:\n'
      printf -- '- %s\n' "${BLOCKED_REASON[@]}"
    fi
    for i in "${!STEP_TITLE[@]}"; do
      if [ "${VERDICT[$i]}" != "PASS" ] && [ -n "${DETAIL[$i]}" ]; then
        printf '\nnamed in %s:\n' "${STEP_TITLE[$i]}"
        printf -- '- `%s`\n' ${DETAIL[$i]}
      fi
    done
    printf '\n### failing tests (reporter [E] lines)\n\n```\n'
    grep -h -F '[E]' "$LOGDIR"/*.log 2>/dev/null | head -50
    printf '```\n'
  } >> "$GITHUB_STEP_SUMMARY"
fi
exit 1
