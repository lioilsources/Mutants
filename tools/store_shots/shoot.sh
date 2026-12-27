#!/usr/bin/env bash
# shoot.sh — raw store screenshots from an iOS simulator.
#
#   tools/store_shots/shoot.sh <device-name> <out-dir>
#   e.g. tools/store_shots/shoot.sh "iPhone 17 Pro Max" run/raw/iphone
#
# app/integration_test/store_shots_test.dart drives the real app (setup, a bot
# game, the collection) and prints `SHOT <name>` when a screen is ready; this
# script captures the simulator then. The simulator only runs debug builds;
# the app hides the debug banner itself. compose.py makes the store images.
# Env: SHOTS_HATCHES (default 10), SHOTS_MINUTES (14), LOG=<file>.
set -euo pipefail

DEVICE="${1:?usage: $0 <device-name> <out-dir>}"
OUT="$(mkdir -p "${2:?usage: $0 <device-name> <out-dir>}" && cd "$2" && pwd)"
LOG="${LOG:-/dev/null}"
case "$LOG" in /*) ;; *) LOG="$PWD/$LOG" ;; esac
cd "$(dirname "$0")/../../app"

udid="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
name = sys.argv[1]
for devices in json.load(sys.stdin)["devices"].values():
    for d in devices:
        if d["name"] == name:
            print(d["udid"]); sys.exit()
' "$DEVICE")"
[ -n "$udid" ] || { echo "error: no simulator named $DEVICE" >&2; exit 1; }
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null
xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 \
  --cellularBars 4 --wifiBars 3 --dataNetwork wifi

flutter test integration_test/store_shots_test.dart -d "$udid" \
  --dart-define=MUTANT_SPEED="${SHOTS_SPEED:-3}" \
  --dart-define=SHOTS_HATCHES="${SHOTS_HATCHES:-10}" \
  --dart-define=SHOTS_MINUTES="${SHOTS_MINUTES:-14}" 2>&1 | tee "$LOG" |
while IFS= read -r line; do
  case "$line" in
    *"SHOT "*) name="${line##*SHOT }"
               xcrun simctl io "$udid" screenshot --type=png "$OUT/$name.png" >/dev/null 2>&1
               echo "  $name.png" ;;
    *"SHOTS_DONE"*) echo "  shots done" ;;
    *"Some tests failed"*|*"EXCEPTION CAUGHT"*|*"Error:"*) echo "$line" >&2 ;;
  esac
done
echo "done -> $OUT"
