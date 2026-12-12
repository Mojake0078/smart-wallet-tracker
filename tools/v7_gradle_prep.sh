#!/usr/bin/env bash
# Puts a Gradle 8.14 wrapper and local.properties into a checkout's android/.
# Same recipe emulator-ubuntu.yml uses, and that is the environment 1.3.0 was
# built and tested in. Without it Gradle picks up whatever wrapper the tree
# carries, and :flutter_sms_inbox fails to configure.
set -euxo pipefail
dir="${1:?usage: $0 <repo-dir>}"
cd "$RUNNER_TEMP" && rm -rf wrapgen && mkdir -p wrapgen && cd wrapgen
echo "rootProject.name = 'wrapgen'" > settings.gradle
gradle wrapper --gradle-version 8.14 --distribution-type bin
mkdir -p "$dir/android"
cp -r gradlew gradlew.bat gradle "$dir/android/"
chmod +x "$dir/android/gradlew"
echo "flutter.sdk=$FLUTTER_ROOT" > "$dir/android/local.properties"
echo "sdk.dir=$ANDROID_HOME" >> "$dir/android/local.properties"
