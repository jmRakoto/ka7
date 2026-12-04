#!/usr/bin/env bash
# Real tag writing check (KA-29) on the emulator or a phone: MP3, M4A, FLAC
# and one more MP3 pushed by adb (files of « another app » for Ka7), Ka7
# installed fresh, then app/integration_test/android_tags_test.dart. The
# system questions are answered from here: « Allow » for the library access
# and the first three files, « Deny » for the fourth.
set -euo pipefail
cd "$(dirname "$0")/../.."
export PATH=${ANDROID_HOME:-$HOME/Android/Sdk}/platform-tools:$PATH
work=$(mktemp -d)
answer=
# Never leave the answering loop tapping, even after a failed test.
trap '[[ -n $answer ]] && kill "$answer" 2>/dev/null; rm -rf "$work"; adb shell rm -rf /sdcard/Music/Ka7TagCheck >/dev/null 2>&1 || true' EXIT

tone=(-f lavfi -i sine=frequency=440:duration=6)
make() { # title, output, codec options…
  ffmpeg -loglevel error "${tone[@]}" -metadata "title=$1" \
    -metadata artist=Before "${@:3}" "$work/$2"
}
make 'Check mp3' a.mp3 -id3v2_version 3 -c:a libmp3lame
make 'Check m4a' b.m4a -c:a aac
make 'Check flac' c.flac -c:a flac
make 'Check deny' d.mp3 -id3v2_version 3 -c:a libmp3lame
adb shell mkdir -p /sdcard/Music/Ka7TagCheck
adb push "$work"/a.mp3 "$work"/b.m4a "$work"/c.flac "$work"/d.mp3 /sdcard/Music/Ka7TagCheck/ >/dev/null
adb shell content call --uri content://media --method scan_volume --arg external_primary >/dev/null
adb uninstall mg.rakoto.ka7 >/dev/null 2>&1 || true

# Answers each system question as it shows: the library access, then the
# write requests of the media provider, « Allow » for the first three files
# and « Deny » for the fourth. A fresh screen dump each time (an old one
# would answer twice), then wait for the question to close.
dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 &&
    adb shell cat /sdcard/ui.xml 2>/dev/null || true
}
center() { # node text in $1, screen dump in $2
  local b
  b=$(grep -oE "text=\"$1\"[^>]*bounds=\"\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]\"" <<<"$2" |
    grep -oE '\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]' | head -1 || true)
  [[ -n $b ]] || return 1
  read -r x1 y1 x2 y2 <<<"$(tr '[],' '   ' <<<"$b")"
  echo "$(((x1 + x2) / 2)) $(((y1 + y2) / 2))"
}
(
  writes=0
  for _ in $(seq 1 600); do
    ui=$(dump)
    if xy=$(center 'Allow' "$ui"); then
      if grep -q 'package="com[.a-z]*permissioncontroller' <<<"$ui"; then
        echo "   library access: Allow"
      else
        writes=$((writes + 1))
        if ((writes > 3)); then
          xy=$(center '(Deny|Don.t allow)' "$ui")
          echo "   write request $writes: Deny"
        else
          echo "   write request $writes: Allow"
        fi
      fi
      adb shell input tap $xy
      for _ in $(seq 1 20); do
        center '(Allow|Deny|Don.t allow)' "$(dump)" >/dev/null || break
      done
      ((writes == 4)) && exit 0
    fi
    sleep 0.5
  done
) &
answer=$!

(cd app && fvm flutter test integration_test/android_tags_test.dart -d "$(adb get-serialno)")
