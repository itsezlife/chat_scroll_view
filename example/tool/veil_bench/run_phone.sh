#!/usr/bin/env bash
# The veil bench on an Android phone, start to finish:
#
#   tool/veil_bench/run_phone.sh [label] [plan]
#
# Installs its own app (dev.veilbench.app), lets it drive itself, writes the
# summary lines to perf/lab/veil/<label>.txt and uninstalls it. It touches no
# other app, no setting, and sends no input. The plan is the bench's query,
# e.g. 'scenarios=flight&arms=shipped,none&rounds=3&seconds=5'.
#
# DEVICE picks the phone (the only one attached by default); KEEP=1 leaves the
# app installed for the next run; SKIP_BUILD=1 takes the last build.
set -euo pipefail
cd "$(dirname "$0")/../.."

LABEL="${1:-run}"
PLAN="${2:-rounds=2}"
PKG=dev.veilbench.app
MAIN_APP=dev.itsezlife.chat
DEVICE="${DEVICE:-$(adb devices | awk 'NR > 1 && $2 == "device" { print $1; exit }')}"
[[ -n "$DEVICE" ]] || { echo "no phone attached" >&2; exit 3; }
OUT="perf/lab/veil"
APK="$OUT/bench.apk"
mkdir -p "$OUT"
D() { adb -s "$DEVICE" "$@"; }

# Never over someone who uses the chat app. Whether the screen is on and
# unlocked is the bench's to say (it stops when it is not in front): the phone
# is asked about no other app and is never woken.
ready() {
  [[ "$(D shell dumpsys activity activities | grep -c "ResumedActivity.* $MAIN_APP/" || true)" == 0 ]] ||
    { echo "the chat app is in use: try later" >&2; return 1; }
}
thermal() { D shell dumpsys thermalservice | grep -m1 "Thermal Status" | tr -d '\r'; }

ready || exit 4
if [[ -z "${SKIP_BUILD:-}" ]]; then
  flutter build apk --profile --target-platform android-arm64 \
    -P benchApplicationId="$PKG" -t tool/veil_bench/veil_bench_main.dart
  cp build/app/outputs/flutter-apk/app-profile.apk "$APK"
fi
[[ -z "${BUILD_ONLY:-}" ]] || exit 0

ready || exit 4
finish() {
  D shell am force-stop "$PKG" || true
  [[ -n "${KEEP:-}" ]] || D uninstall "$PKG" >/dev/null || true
}
trap finish EXIT
D install -r "$APK" >/dev/null
echo "before: $(thermal)"
D shell am force-stop "$PKG"
# A quoted plan: the phone's shell would split it at '&'.
D shell "am start -n $PKG/dev.itsezlife.chat.MainActivity --es route '/veil?$PLAN'" >/dev/null
sleep 2
PID="$(D shell pidof "$PKG" | tr -d '\r')"
[[ -n "$PID" ]] || { echo "the bench did not start" >&2; exit 5; }

RAW="$OUT/$LABEL.log"
: >"$OUT/$LABEL.mem"
adb -s "$DEVICE" logcat --pid="$PID" -v raw -s flutter >"$RAW" &
LOG=$!
for ((i = 0; ; i++)); do
  grep -q '"event":"done"' "$RAW" && break
  if grep -q '"event":"away"' "$RAW"; then
    kill $LOG
    echo "the bench is not in front (screen off, locked, or the phone is in use): run again later" >&2
    exit 4
  fi
  if grep -q '"event":"failed"' "$RAW"; then
    kill $LOG; echo "the bench threw, see $RAW" >&2; exit 8
  fi
  if ((i == 10)) && ! grep -q VEILBENCH "$RAW"; then
    kill $LOG; echo "the bench says nothing" >&2; exit 5
  fi
  ((i < ${TIMEOUT:-900})) || { kill $LOG; echo "the bench did not end" >&2; exit 6; }
  D shell pidof "$PKG" >/dev/null || grep -q '"event":"done"' "$RAW" || { kill $LOG; echo "the bench died" >&2; exit 7; }
  # What the phone holds for it, while it runs.
  if ((i % 2 == 0)); then
    D shell dumpsys meminfo "$PKG" |
      awk '/ Graphics:/ {g=$2} /TOTAL PSS:/ {t=$3} END {print "MEM graphics_kb=" g " pss_kb=" t}' >>"$OUT/$LABEL.mem"
  fi
  sleep 1
done
kill $LOG 2>/dev/null || true
wait $LOG 2>/dev/null || true
echo "after: $(thermal)"
python3 tool/veil_bench/summary.py "$RAW" | tee "$OUT/$LABEL.txt"
# Memory of the whole run: give a plan of one arm to compare arms.
sort -t= -k2 -n "$OUT/$LABEL.mem" | awk '{ l[NR] = $0 } END { print "memory, median of " NR " samples: " l[int((NR + 1) / 2)] }'
