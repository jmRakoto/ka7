#!/usr/bin/env bash
# Checks the store APK (dist/Ka7-<version>-store.apk) before it is sent to
# APKPure or Uptodown:
# - versionCode = 9000 + build number of app/pubspec.yaml, above every
#   GitHub APK (1000 × ABI + build), so it installs over them;
# - native code for arm64-v8a, armeabi-v7a and x86_64 (emulators: the ARM
#   code translated there crashed the player, KA-32);
# - Android 7.1 minimum (sdkVersion 25): on 7.0 the yt-dlp update cannot
#   be downloaded (Let's Encrypt root unknown there), so nothing can be
#   downloaded (KA-34);
# - signed with the release key, the same certificate as the GitHub APKs
#   (otherwise Android refuses to install it over them).
# Usage: tool/android/check_store_apk.sh <store.apk> [<github.apk>]
set -euo pipefail
cd "$(dirname "$0")/../.."

apk=${1:?usage: check_store_apk.sh <store.apk> [<github.apk>]}
version=$(sed -n 's/^version: \([0-9.]*\).*/\1/p' app/pubspec.yaml)
build=$(sed -n 's/^version: [0-9.]*+\([0-9]*\)$/\1/p' app/pubspec.yaml)
reference=${2:-dist/Ka7-$version-arm64-v8a.apk}
tools=$(ls -d "${ANDROID_HOME:-$HOME/Android/Sdk}"/build-tools/* | sort -V | tail -1)

failures=0
fail() {
  echo "   ✗ $*" >&2
  failures=$((failures + 1))
}

badging=$("$tools/aapt" dump badging "$apk")
code=$(sed -n "s/.*versionCode='\([0-9]*\)'.*/\1/p" <<<"$badging")
[[ $code == $((9000 + build)) ]] ||
  fail "versionCode $code, attendu $((9000 + build))"
min=$(sed -n "s/^sdkVersion:'\([0-9]*\)'/\1/p" <<<"$badging")
[[ $min == 25 ]] || fail "Android minimum : API $min, attendu 25 (7.1)"
abis=$(sed -n "s/^native-code: //p" <<<"$badging")
[[ $abis == "'arm64-v8a' 'armeabi-v7a' 'x86_64'" ]] ||
  fail "processeurs $abis, attendu 'arm64-v8a' 'armeabi-v7a' 'x86_64'"

certificate() {
  "$tools/apksigner" verify --print-certs "$1" |
    sed -n 's/^Signer #1 certificate SHA-256 digest: //p'
}
signer=$("$tools/apksigner" verify --print-certs "$apk" |
  sed -n 's/^Signer #1 certificate DN: //p')
[[ -n $signer && $signer != *"Android Debug"* ]] ||
  fail "pas signé avec la clé de publication ($signer)"
if [[ -f $reference ]]; then
  [[ $(certificate "$apk") == $(certificate "$reference") ]] ||
    fail "certificat différent de celui de $(basename "$reference")"
else
  fail "$reference absent : signature non comparée"
fi

if ((failures)); then
  echo "   $(basename "$apk") : $failures problème(s)" >&2
  exit 1
fi
echo "   $(basename "$apk") : versionCode $code, $abis, $signer"
