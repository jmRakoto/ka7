#!/usr/bin/env bash
# Real MediaStore check (KA-17) on the emulator or a phone: a tagged song in
# Music/Ka7Check/, Ka7 installed fresh (no permission yet), then
# app/integration_test/android_library_test.dart, whose permission question
# is answered « Allow » from here. ID3v2.3: MediaStore ignores the year
# (TDRC) of ID3v2.4, the default of ffmpeg.
set -euo pipefail
cd "$(dirname "$0")/../.."
export PATH=${ANDROID_HOME:-$HOME/Android/Sdk}/platform-tools:$PATH
work=$(mktemp -d)
answer=
# Never leave the answering loop tapping, even after a failed test.
trap '[[ -n $answer ]] && kill "$answer" 2>/dev/null; rm -rf "$work"; adb shell rm -rf /sdcard/Music/Ka7Check >/dev/null 2>&1 || true' EXIT

ffmpeg -loglevel error -f lavfi -i sine=frequency=440:duration=5 \
  -metadata title='Ka7 Library Check' -metadata artist='Ka7 Test Band' \
  -metadata album='Check Album' -metadata track=4 -metadata date=2024 \
  -id3v2_version 3 -c:a libmp3lame -b:a 128k "$work/check.mp3"
adb shell mkdir -p /sdcard/Music/Ka7Check
adb push "$work/check.mp3" /sdcard/Music/Ka7Check/check.mp3 >/dev/null
adb shell content call --uri content://media --method scan_volume \
  --arg external_primary >/dev/null 2>&1 ||
  adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE \
    -d file:///sdcard/Music/Ka7Check/check.mp3 >/dev/null
adb uninstall mg.rakoto.ka7 >/dev/null 2>&1 || true

# Answers the system question when it shows.
(
  for _ in $(seq 1 240); do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
    bounds=$(adb shell cat /sdcard/ui.xml 2>/dev/null |
      grep -oE 'text="(Allow|Autoriser)"[^>]*bounds="\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]"' |
      grep -oE '\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]' | head -1 || true)
    if [[ -n $bounds ]]; then
      read -r x1 y1 x2 y2 <<<"$(tr '[],' '   ' <<<"$bounds")"
      adb shell input tap $(((x1 + x2) / 2)) $(((y1 + y2) / 2))
      echo "   « Allow » touched"
      exit 0
    fi
    sleep 1
  done
) &
answer=$!

(cd app && fvm flutter test integration_test/android_library_test.dart \
  -d "$(adb get-serialno)")
