#!/usr/bin/env bash
# بيضبط هوية الكوميت في النسخة الحالية على الهوية المحايدة بتاعة الريبو،
# وبيثبّت الـhooks. أي وكيل بيدفع على الريبو ده بيشغّله مرة واحدة قبل أول كوميت:
#
#   ./tool/fix-agent-identity.sh
#
# ليه سكربت مش أمر واحد: الإيميل الشخصي بيتسرّب من مكانين — git config،
# أو متغيرات GIT_AUTHOR_EMAIL/GIT_COMMITTER_EMAIL اللي بتغلب الـconfig.
# السكربت بيضبط الأول وبيبلّغ عن التاني، وبيتحقق بالهوية الفعلية في الآخر.
set -uo pipefail

NAME="Smart Wallet"
MAIL="Mojake0078@users.noreply.github.com"

cd "$(dirname "$0")/.." || exit 1

git config user.name "$NAME"
git config user.email "$MAIL"
git config core.hooksPath .githooks
chmod +x .githooks/pre-commit .githooks/pre-push 2>/dev/null || true

echo "config:  $(git config user.name) <$(git config user.email)>"
echo "hooks:   $(git config core.hooksPath)"

warn=0
for v in GIT_AUTHOR_EMAIL GIT_COMMITTER_EMAIL GIT_AUTHOR_NAME GIT_COMMITTER_NAME; do
  case "$v" in
    GIT_AUTHOR_EMAIL)   val="${GIT_AUTHOR_EMAIL:-}" ;;
    GIT_COMMITTER_EMAIL) val="${GIT_COMMITTER_EMAIL:-}" ;;
    GIT_AUTHOR_NAME)    val="${GIT_AUTHOR_NAME:-}" ;;
    *)                  val="${GIT_COMMITTER_NAME:-}" ;;
  esac
  if [ -n "$val" ]; then
    echo "خطر: $v مضبوط في البيئة ($val) وبيغلب git config." >&2
    warn=1
  fi
done
if [ "$warn" -ne 0 ]; then
  echo "شيله من الجلسة قبل الكوميت:  unset GIT_AUTHOR_EMAIL GIT_COMMITTER_EMAIL GIT_AUTHOR_NAME GIT_COMMITTER_NAME" >&2
fi

# التحقق بالهوية الفعلية اللي git هيستخدمها، مش بالـconfig اللي كتبناه.
bash tool/check-identity.sh --self
