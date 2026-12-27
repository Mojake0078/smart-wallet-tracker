#!/bin/sh
# بيثبّت hooks الريبو في النسخة الحالية، وبيضبط هوية الكوميت المحايدة.
set -e
cd "$(dirname "$0")/.."
git config core.hooksPath .githooks
git config user.name "Smart Wallet"
git config user.email "Mojake0078@users.noreply.github.com"
echo "hooks: $(git config core.hooksPath)"
echo "identity: $(git config user.name) <$(git config user.email)>"
