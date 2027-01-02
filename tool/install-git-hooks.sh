#!/bin/sh
# بيثبّت hooks الريبو في النسخة الحالية، وبيضبط هوية الكوميت المحايدة.
# نفس اللي بيعمله tool/fix-agent-identity.sh — ده الاسم القديم، وبيحوّل له
# عشان يبقى فيه مسار واحد بس للضبط والتحقق.
exec bash "$(dirname "$0")/fix-agent-identity.sh"
