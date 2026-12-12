#!/usr/bin/env bash
# The two APKs the v7 upgrade gate installs.
#   shipped : the exact 1.3.0 binary from the release, verified by sha256.
#             Downloading it beats rebuilding the tag: the gate then upgrades
#             the bytes the user actually has, not a fresh build of the same
#             commit by the same SDK.
#   merged  : the branch under test, built in the environment the suite uses.
set -euxo pipefail
mode="$1"
SHIPPED_SHA=e7d47a69d8745849a6a6574a18d3142ada9673bc45583362ee2e3452012eed5a
SHIPPED_URL=https://github.com/Mojake0078/smart-wallet-tracker/releases/download/1.3.0/app-release.apk
case "$mode" in
  shipped)
    curl -fsSL -o "$GITHUB_WORKSPACE/old-1.3.0.apk" "$SHIPPED_URL"
    ls -l "$GITHUB_WORKSPACE/old-1.3.0.apk"
    got=$(sha256sum "$GITHUB_WORKSPACE/old-1.3.0.apk" | cut -d' ' -f1)
    echo "shipped sha256: $got"
    if [ "$got" != "$SHIPPED_SHA" ]; then
      echo "FAIL: the release asset is not the delivered 1.3.0 build" >&2
      exit 1
    fi
    ;;
  merged)
    bash tools/v7_gradle_prep.sh "$GITHUB_WORKSPACE"
    flutter --version
    flutter pub get
    flutter build apk --release
    cp build/app/outputs/flutter-apk/app-release.apk "$GITHUB_WORKSPACE/new-v7.apk"
    sha256sum "$GITHUB_WORKSPACE/new-v7.apk"
    ;;
  *)
    echo "usage: $0 shipped|merged" >&2
    exit 2
    ;;
esac
