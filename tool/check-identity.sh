#!/usr/bin/env bash
# فحص هوية الكوميتات: ممنوع أي كوميت بإيميل شخصي في تاريخ الريبو.
#
# قاعدة واحدة في ملف واحد، وتلات أبواب بتنادي عليه:
#   .githooks/pre-commit   قبل ما الكوميت يتكوّن        → --self
#   .githooks/pre-push     قبل ما الدفعة تسيب الجهاز     → --rev
#   .github/workflows/     بعد الدفع، شبكة أمان          → --rev / --all
#
#   ./tool/check-identity.sh                      # كل الـrefs
#   ./tool/check-identity.sh --rev A..B           # كوميتات المدى
#   ./tool/check-identity.sh --rev <sha> --not --remotes
#   ./tool/check-identity.sh --email someone@example.com
#   ./tool/check-identity.sh --self               # هوية الكوميت القادم فعليًا
#
# الخروج: 0 نضيف، 1 فيه إيميل شخصي، 64 استخدام غلط.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DENY="$ROOT/tool/personal-emails.txt"
ALLOW="$ROOT/tool/identity-allow.txt"

# نطاقات بريد شخصية: العنوان فيها شخصي بطبيعته مهما كان الاسم، فمش محتاج
# يتسجل في قائمة المنع الأول.
PERSONAL_DOMAINS='(^|@)(gmail\.com|googlemail\.com|yahoo\.[a-z.]+|hotmail\.[a-z.]+|outlook\.[a-z.]+|live\.com|icloud\.com|me\.com|proton\.me|protonmail\.com|aol\.com|gmx\.[a-z.]+|mail\.ru|yandex\.[a-z.]+)$'

low() { printf '%s' "$1" | tr 'A-Z' 'a-z'; }

# في ملف السماح = بيعدّي (بإضافة صريحة، لقرار المستخدم).
in_allow() {
  local e="$1" line
  [ -f "$ALLOW" ] || return 1
  while IFS= read -r line; do
    case "$line" in ''|'#'*) continue ;; esac
    [ "$(low "$line")" = "$e" ] && return 0
  done < "$ALLOW"
  return 1
}

# بيطبع سبب الرفض ويرجع 0 لو العنوان ممنوع، ويرجع 1 لو نضيف.
blocked_reason() {
  local e bad
  e="$(low "${1:-}")"
  [ -n "$e" ] || return 1
  in_allow "$e" && return 1
  if [ -f "$DENY" ]; then
    while IFS= read -r bad; do
      case "$bad" in ''|'#'*) continue ;; esac
      if [ "$e" = "$(low "$bad")" ]; then
        printf 'في قائمة المنع'
        return 0
      fi
    done < "$DENY"
  fi
  if printf '%s' "$e" | grep -Eq "$PERSONAL_DOMAINS"; then
    printf 'نطاق بريد شخصي'
    return 0
  fi
  return 1
}

# stdin: "sha ae ce" لكل كوميت. بيطبع السطور المخالفة، ويرجع 1 لو فيه مخالفة.
scan() {
  local sha ae ce who why bad=0 last
  while read -r sha ae ce; do
    [ -n "${sha:-}" ] || continue
    last=""
    for who in "$ae" "$ce"; do
      # نفس العنوان في المؤلف والملتزم: يتفحص مرة واحدة، والسطر ما يتكررش.
      [ "$who" = "$last" ] && continue
      last="$who"
      if why="$(blocked_reason "$who")"; then
        printf '  %s  %s  — %s\n' "${sha:0:10}" "$who" "$why"
        bad=1
      fi
    done
  done
  return "$bad"
}

report_bad() {
  cat <<'MSG'

الهوية المطلوبة لكل كوميت: Smart Wallet <Mojake0078@users.noreply.github.com>
الإصلاح للكوميت الجاي: ./tool/fix-agent-identity.sh
كوميت قديم بالإيميل الشخصي ما بيتصلحش بالـconfig: محتاج إعادة كتابة للتاريخ
(git filter-branch / filter-repo) ودفع قسري، وده قرار المستخدم مش خطوة تلقائية.
MSG
}

verdict() {  # verdict <عدد الكوميتات> <سطور المخالفات>
  local n="$1" bad="$2"
  if [ -z "$bad" ]; then
    printf 'check-identity: نضيف (%s كوميت).\n' "$n"
    return 0
  fi
  printf 'check-identity: %s كوميت اتفحص، فيهم إيميل شخصي:\n' "$n"
  printf '%s\n' "$bad"
  report_bad
  return 1
}

MODE="${1:---all}"
case "$MODE" in
  --rev)
    shift
    [ "$#" -gt 0 ] || { echo "check-identity: --rev محتاج مدى أو SHA" >&2; exit 64; }
    if ! out="$(git log --format='%H %ae %ce' "$@" 2>/dev/null)"; then
      # مدى مش موجود محليًا (فرع جديد أو دفعة قسرية): بنفحص كل اللي مش على ريموت.
      echo "check-identity: المدى ($*) مش موجود محليًا، بيفحص اللي مش على أي ريموت" >&2
      base="${1##*..}"
      out="$(git log --format='%H %ae %ce' "$base" --not --remotes 2>/dev/null)" || out=""
    fi
    n="$(printf '%s\n' "$out" | grep -c . || true)"
    bad="$(printf '%s\n' "$out" | scan)" || { verdict "$n" "$bad"; exit 1; }
    verdict "$n" ""
    ;;
  --all|"")
    out="$(git log --all --format='%H %ae %ce' 2>/dev/null)" || out=""
    n="$(printf '%s\n' "$out" | grep -c . || true)"
    bad="$(printf '%s\n' "$out" | scan)" || { verdict "$n" "$bad"; exit 1; }
    verdict "$n" ""
    ;;
  --email)
    [ -n "${2:-}" ] || { echo "check-identity: --email محتاج عنوان" >&2; exit 64; }
    if why="$(blocked_reason "$2")"; then
      printf 'check-identity: %s ممنوع — %s\n' "$2" "$why"
      report_bad
      exit 1
    fi
    printf 'check-identity: %s نضيف.\n' "$2"
    ;;
  --self)
    a="$(git var GIT_AUTHOR_IDENT 2>/dev/null || true)"
    c="$(git var GIT_COMMITTER_IDENT 2>/dev/null || true)"
    ae="$(printf '%s' "$a" | sed -n 's/.*<\(.*\)>.*/\1/p')"
    ce="$(printf '%s' "$c" | sed -n 's/.*<\(.*\)>.*/\1/p')"
    case "${GIT_AUTHOR_EMAIL:-}" in '') ;; *) echo "تحذير: GIT_AUTHOR_EMAIL مضبوط في البيئة ($GIT_AUTHOR_EMAIL) وبيغلب git config." ;; esac
    case "${GIT_COMMITTER_EMAIL:-}" in '') ;; *) echo "تحذير: GIT_COMMITTER_EMAIL مضبوط في البيئة ($GIT_COMMITTER_EMAIL) وبيغلب git config." ;; esac
    bad=""
    for who in "$ae" "$ce"; do
      if why="$(blocked_reason "$who")"; then
        bad="${bad}  $who  — $why"$'\n'
      fi
    done
    if [ -n "$bad" ]; then
      printf 'check-identity: الكوميت الجاي هيتكتب بإيميل شخصي:\n%s' "$bad"
      report_bad
      exit 1
    fi
    printf 'check-identity: الهوية نضيفة — %s\n' "${a% * *}"
    ;;
  -h|--help)
    sed -n '2,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    ;;
  *)
    echo "check-identity: استخدام غير معروف: $MODE" >&2
    exit 64
    ;;
esac
