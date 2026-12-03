#!/usr/bin/env bash
# Builds Ka7 for Android into dist/, one APK per processor (a single APK for
# all of them would be about 3 times bigger):
#   Ka7-<version>-arm64-v8a.apk    almost every phone since 2017
#   Ka7-<version>-armeabi-v7a.apk  older 32-bit phones
#   Ka7-<version>-x86_64.apk       emulators, Chromebooks
# and one for the stores (APKPure, Uptodown), which update the app
# themselves (KA7_DISTRIBUTION=store: never asks GitHub):
#   Ka7-<version>-store.apk        arm64-v8a + armeabi-v7a + x86_64 in one
#                                  file, versionCode 9000 + build, above
#                                  the GitHub APKs (1000 × ABI + build).
#                                  x86_64 for emulators (KA-32): there the
#                                  ARM code runs translated, and the player
#                                  crashed and yt-dlp did not start.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
version=$(sed -n 's/^version: \([0-9.]*\).*/\1/p' app/pubspec.yaml)
build=$(sed -n 's/^version: [0-9.]*+\([0-9]*\)$/\1/p' app/pubspec.yaml)

# Our small ffmpeg (ticket 001), instead of the 37 MB one of
# youtubedl-android: built once, then reused.
if [[ ! -f app/android/app/src/main/jniLibs/arm64-v8a/libffmpeg.so ]]; then
  tool/android/build_ffmpeg.sh
fi

(cd app && fvm flutter build apk --release --split-per-abi \
  --dart-define=KA7_VERSION="$version")
mkdir -p dist
for abi in arm64-v8a armeabi-v7a x86_64; do
  cp "app/build/app/outputs/flutter-apk/app-$abi-release.apk" \
    "dist/Ka7-$version-$abi.apk"
  echo "   dist/Ka7-$version-$abi.apk $(du -h "dist/Ka7-$version-$abi.apk" | cut -f1)"
done

(cd app && KA7_ANDROID_ABIS=arm64-v8a,armeabi-v7a,x86_64 fvm flutter build apk --release \
  --target-platform android-arm,android-arm64,android-x64 \
  --build-number $((9000 + build)) \
  --dart-define=KA7_VERSION="$version" \
  --dart-define=KA7_DISTRIBUTION=store)
cp app/build/app/outputs/flutter-apk/app-release.apk "dist/Ka7-$version-store.apk"
echo "   dist/Ka7-$version-store.apk $(du -h "dist/Ka7-$version-store.apk" | cut -f1)"
tool/android/check_store_apk.sh "dist/Ka7-$version-store.apk"
