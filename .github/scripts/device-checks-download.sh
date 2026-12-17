#!/bin/bash
# ينزّل الـAPK المنشور (1.11.0) والـ1.10.0 اللي قبله، ويتأكد من البصمة.
#
# الـAPK اللي بنختبره هو اللي المستخدم نزّله بالظبط: نفس الملف من الـrelease،
# ونفس sha256 اللي اتسجل وقت النشر. مفيش بناء جديد هنا.
set -euo pipefail

OUT=device-checks/apk
mkdir -p "$OUT"

TAG_111=test-menu-1.11.0-1011000
TAG_110=test-menu-1.10.0-1010000
ASSET_111=smart-wallet-TESTMENU-9def05c.apk
ASSET_110=smart-wallet-TESTMENU-f52517a.apk
SHA_111=d833bfbc0a4f2e5522b87d6fd4bd17fa310b81b3f66ab9b75a00d09096890b0f

BASE=https://github.com/Mojake0078/smart-wallet-tracker/releases/download

echo "downloading $ASSET_111 from $TAG_111"
curl -sSL --retry 5 --retry-delay 3 -o "$OUT/$ASSET_111" "$BASE/$TAG_111/$ASSET_111"
echo "downloading $ASSET_110 from $TAG_110"
curl -sSL --retry 5 --retry-delay 3 -o "$OUT/$ASSET_110" "$BASE/$TAG_110/$ASSET_110"

ls -l "$OUT"
got=$(sha256sum "$OUT/$ASSET_111" | cut -d' ' -f1)
echo "1.11.0 sha256: $got"
if [ "$got" != "$SHA_111" ]; then
  echo "::error::1.11.0 sha256 mismatch: got $got, expected $SHA_111"
  exit 1
fi
echo "1.11.0 sha256 verified against the published digest"
sha256sum "$OUT"/*.apk | tee device-checks/apk-sha256.txt
