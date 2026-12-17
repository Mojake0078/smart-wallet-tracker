#!/bin/bash
# Trims the uploaded log bundle: a full logcat is tens of megabytes of system
# noise, and the crash dumps repeat the same stack. Keep only lines from the
# app itself, plus the last 200 lines before every FATAL / ANR block, and cap
# what is left. Files under 256 KB are left alone.
#
# Usage: bash .github/scripts/trim-logs.sh [dir]   (default: logs)
set -uo pipefail

DIR=${1:-logs}
PKG=${APP_PACKAGE:-com.example.smart_bank_tracker_egypt}
S="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

say() { echo "$*" >> "$S"; echo "$*"; }

[ -d "$DIR" ] || { say "- trim: no $DIR directory"; exit 0; }

before=$(du -sk "$DIR" | cut -f1)
tmp=$(mktemp -d)
for f in "$DIR"/*; do
  [ -f "$f" ] || continue
  size=$(wc -c < "$f" | tr -d ' ')
  [ "$size" -lt 262144 ] && continue

  out="$tmp/$(basename "$f")"
  {
    grep -aE "$PKG|flutter|Flutter|Dart|FATAL|ANR in|E/AndroidRuntime" "$f" | tail -n 4000
    awk -v keep=200 '
      { buf[NR] = $0 }
      /FATAL EXCEPTION|ANR in |E\/AndroidRuntime/ {
        print "----- context before line " NR " -----"
        for (i = NR - keep; i <= NR; i++) if (i > 0) print buf[i]
      }
    ' "$f" | tail -n 2000
  } 2>/dev/null | head -c 1000000 > "$out"

  if [ -s "$out" ]; then
    mv "$out" "$f"
  else
    : > "$f"
  fi
done

after=$(du -sk "$DIR" | cut -f1)
say ""
say "**log bundle after trim**"
say '```'
say "logs: ${before} KB -> ${after} KB"
ls -l "$DIR" >> "$S" 2>&1 || true
say '```'
rm -rf "$tmp"
