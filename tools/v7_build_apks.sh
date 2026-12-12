#!/usr/bin/env bash
# The two APKs the v7 upgrade gate installs.
#   shipped : the exact 1.3.0 binary from the release, verified by sha256.
#   merged  : the branch under test, built in the environment the suite uses.
#
# Both are then re-signed with one throwaway key generated inside this job.
# The release asset carries whatever debug key its own runner generated, and a
# build here carries a different one, so `adb install -r` refuses the second
# with INSTALL_FAILED_UPDATE_INCOMPATIBLE. The gate needs the merged build to
# land on top of the shipped app's data, so one key is used for both. That
# changes the signature and not the contents, and the shipped sha256 is
# asserted before any of it happens.
set -euxo pipefail
mode="$1"
SHIPPED_SHA=e7d47a69d8745849a6a6574a18d3142ada9673bc45583362ee2e3452012eed5a
SHIPPED_URL=https://github.com/Mojake0078/smart-wallet-tracker/releases/download/1.3.0/app-release.apk
KS="$RUNNER_TEMP/gate-keystore.jks"
KSPASS=gatepass
ALIAS=gate

apksigner_bin() {
  if command -v apksigner >/dev/null 2>&1; then command -v apksigner; return; fi
  ls -d "$ANDROID_HOME"/build-tools/*/apksigner | sort -V | tail -1
}

zipalign_bin() {
  if command -v zipalign >/dev/null 2>&1; then command -v zipalign; return; fi
  ls -d "$ANDROID_HOME"/build-tools/*/zipalign | sort -V | tail -1
}

resign() {
  src="$1"
  out="$2"
  if [ ! -f "$KS" ]; then
    keytool -genkeypair -keystore "$KS" -alias "$ALIAS" -keyalg RSA -keysize 2048 \
      -validity 10000 -storepass "$KSPASS" -keypass "$KSPASS" -dname "CN=v7 gate"
  fi
  # Drop the old v1 signature files, then align and sign with the gate key.
  python3 - "$src" "$RUNNER_TEMP/stripped.apk" <<'PY'
import sys
import zipfile

src, dst = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(src) as zin, zipfile.ZipFile(dst, 'w', zipfile.ZIP_DEFLATED) as zout:
    for item in zin.infolist():
        name = item.filename
        if name.startswith('META-INF/') and name.upper().endswith(('.RSA', '.DSA', '.EC', '.SF', '.MF')):
            continue
        zout.writestr(item, zin.read(name))
PY
  "$(zipalign_bin)" -f -p 4 "$RUNNER_TEMP/stripped.apk" "$RUNNER_TEMP/aligned.apk"
  "$(apksigner_bin)" sign --ks "$KS" --ks-pass "pass:$KSPASS" --key-pass "pass:$KSPASS" \
    --out "$out" "$RUNNER_TEMP/aligned.apk"
  "$(apksigner_bin)" verify --print-certs "$out" | head -4
}

case "$mode" in
  shipped)
    curl -fsSL -o "$RUNNER_TEMP/shipped.apk" "$SHIPPED_URL"
    ls -l "$RUNNER_TEMP/shipped.apk"
    got=$(sha256sum "$RUNNER_TEMP/shipped.apk" | cut -d' ' -f1)
    echo "shipped sha256: $got"
    if [ "$got" != "$SHIPPED_SHA" ]; then
      echo "FAIL: the release asset is not the delivered 1.3.0 build" >&2
      exit 1
    fi
    resign "$RUNNER_TEMP/shipped.apk" "$GITHUB_WORKSPACE/old-1.3.0.apk"
    ;;
  merged)
    bash tools/v7_gradle_prep.sh "$GITHUB_WORKSPACE"
    flutter --version
    flutter pub get
    flutter build apk --release
    resign build/app/outputs/flutter-apk/app-release.apk "$GITHUB_WORKSPACE/new-v7.apk"
    sha256sum "$GITHUB_WORKSPACE/new-v7.apk"
    ;;
  *)
    echo "usage: $0 shipped|merged" >&2
    exit 2
    ;;
esac
