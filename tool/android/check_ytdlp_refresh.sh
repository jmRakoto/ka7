#!/usr/bin/env bash
# Checks on an Android emulator or device (one connected; ANDROID_SERIAL to
# pick one) that a first launch offline no longer breaks every download
# (KA-35): Ka7 is removed (back to the yt-dlp it ships with), the network is
# cut while the engine starts, given back, then the first download must
# update yt-dlp and succeed without relaunching the app:
#   tool/android/check_ytdlp_refresh.sh
# Runs app/integration_test/android_ytdlp_refresh_test.dart and drives the
# network from outside with adb.
set -euo pipefail
cd "$(dirname "$0")/../../app"
adb=${ANDROID_HOME:-$HOME/Android/Sdk}/platform-tools/adb
log=$(mktemp)
network() { # enable | disable
  "$adb" shell svc wifi "$1" >/dev/null 2>&1 || true
  "$adb" shell svc data "$1" >/dev/null 2>&1 || true
}
trap 'network enable; rm -f "$log"' EXIT

echo "== fresh install, network cut"
"$adb" uninstall mg.rakoto.ka7 >/dev/null 2>&1 || true
# Built and installed while online: the network goes once the app is there.
fvm flutter test integration_test/android_ytdlp_refresh_test.dart \
  >"$log" 2>&1 &
test_pid=$!
for _ in $(seq 900); do
  if "$adb" shell pm path mg.rakoto.ka7 >/dev/null 2>&1; then break; fi
  sleep 1
done
network disable

wait_for() { # line, seconds
  for _ in $(seq "$2"); do
    if grep -q "KA7 $1" "$log"; then
      grep -o "KA7 $1.*" "$log" | head -1 | sed 's/^/   /'
      return 0
    fi
    if ! kill -0 "$test_pid" 2>/dev/null; then break; fi
    sleep 1
  done
  echo "FAILED: no « KA7 $1 »"; tail -30 "$log"; exit 1
}

wait_for "LAUNCH UPDATE FAILED" 300
echo "== network back"
network enable
wait_for ONLINE 150
wait_for DOWNLOADED 300
wait_for UPDATED 120

wait "$test_pid" && echo "== OK" || { echo "FAILED: the test itself"; tail -30 "$log"; exit 1; }
