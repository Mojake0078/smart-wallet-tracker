#!/bin/bash
# ينزّل حزمة ORA (base + splits) ويتأكد من حجمها قبل أي تثبيت.
set -euo pipefail

OUT=ora-recon/apk
mkdir -p "$OUT"

URL='https://drive.usercontent.google.com/download?id=1K9SnXR-TGU7-ZP5uax-Doe03jLT7U4L1&export=download&confirm=t'
EXPECTED=35158119

curl -sSL --retry 5 --retry-delay 5 -o "$OUT/ora.zip" "$URL"
size=$(stat -c %s "$OUT/ora.zip")
echo "downloaded $size bytes (expected $EXPECTED)"
sha256sum "$OUT/ora.zip" | tee ora-recon/ora-zip-sha256.txt
if [ "$size" != "$EXPECTED" ]; then
  echo "::error::size mismatch: got $size, expected $EXPECTED"
  exit 1
fi

cd "$OUT" && unzip -o -q ora.zip && cd - > /dev/null
ls -l "$OUT"
find "$OUT" -name '*.apk' | sort | tee ora-recon/apks.txt
