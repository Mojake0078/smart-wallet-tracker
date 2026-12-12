#!/usr/bin/env bash
# Builds the two APKs the v7 upgrade gate installs.
#   tag    : the 1.3.0 release tag, built with the SDK 1.3.0 actually shipped with (3.24.5)
#   merged : the branch under test, built with the SDK it asks for (Dart ^3.12 -> 3.50.3)
set -euxo pipefail
mode="$1"
case "$mode" in
  tag)
    git fetch --depth=1 origin refs/tags/1.3.0
    git worktree add /tmp/v130 FETCH_HEAD
    cd /tmp/v130
    flutter --version
    flutter pub get
    flutter build apk --release
    cp build/app/outputs/flutter-apk/app-release.apk "$GITHUB_WORKSPACE/old-1.3.0.apk"
    sha256sum "$GITHUB_WORKSPACE/old-1.3.0.apk"
    ;;
  merged)
    flutter --version
    flutter pub get
    flutter build apk --release
    cp build/app/outputs/flutter-apk/app-release.apk "$GITHUB_WORKSPACE/new-v7.apk"
    sha256sum "$GITHUB_WORKSPACE/new-v7.apk"
    ;;
  *)
    echo "usage: $0 tag|merged" >&2
    exit 2
    ;;
esac
