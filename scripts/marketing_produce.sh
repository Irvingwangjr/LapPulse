#!/usr/bin/env bash
# End-to-end local marketing video producer for LapPulse.
#
#   scripts/marketing_produce.sh <platform> <slug> [--hook-clip FILE] [--audio FILE] [--local] [--no-publish]
#
# 1. Runs `scripts/marketing_review.py lint` on `marketing/<platform>/<slug>/script.md`
# 2. Boots iPhone 16 Pro Max simulator (9:41 clean status bar) and records real app UI via
#    `xcrun simctl io recordVideo` + `MarketingRecordingUITests`
# 3. Optionally invokes personal Ark Seedance ONLY if `~/.config/indie/ark.env` defines
#    personal `ARK_API_KEY` + `ARK_SEEDANCE_MODEL` and `script.md` has `source: seedance`
#    (strictly personal account; never uses corporate tools/accounts)
# 4. Composes 1080x1920 9:16 `final.mp4` via `scripts/marketing_compose.py`
# 5. Publishes for review via `scripts/marketing_publish.sh` (unless `--no-publish`)
set -euo pipefail

export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"

die() { echo "error: $*" >&2; exit 1; }

[ $# -ge 2 ] || die "usage: $0 <platform> <slug> [--hook-clip FILE] [--audio FILE] [--local] [--no-publish]"
PLATFORM="$1"; SLUG="$2"; shift 2
HOOK_CLIP=""
AUDIO_CLIP=""
PUBLISH_MODE=""
NO_PUBLISH=0

while [ $# -gt 0 ]; do
  case "$1" in
    --hook-clip) HOOK_CLIP="$2"; shift 2 ;;
    --audio) AUDIO_CLIP="$2"; shift 2 ;;
    --local) PUBLISH_MODE="--local"; shift ;;
    --no-publish) NO_PUBLISH=1; shift ;;
    *) die "unknown argument: $1" ;;
  esac
done

echo "$PLATFORM" | grep -Eq '^(tiktok|reels|shorts|xiaohongshu)$' || die "platform must be tiktok | reels | shorts | xiaohongshu"
echo "$SLUG" | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$' || die "slug must look like 2026-12-03-missed-laps"

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
DIR="marketing/$PLATFORM/$SLUG"
SCRIPT="$DIR/script.md"
[ -f "$SCRIPT" ] || die "$SCRIPT not found"

echo "==> 1/4 lint $SCRIPT"
python3 scripts/marketing_review.py lint "$SCRIPT" || die "fix lint errors before producing video"

# Detect scenario name and target locale from script.md
SCENARIO="$(python3 -c '
import re, sys, yaml
text = open(sys.argv[1], encoding="utf-8").read()
m = re.match(r"^---\n(.*?)\n---", text, flags=re.S)
fm = yaml.safe_load(m.group(1)) if m else {}
for s in fm.get("shots") or []:
    if s.get("scenario"):
        print(s["scenario"])
        break
else:
    print("lapfix_1950")
' "$SCRIPT")"

LOCALE="$(python3 -c '
import re, sys, yaml
text = open(sys.argv[1], encoding="utf-8").read()
m = re.match(r"^---\n(.*?)\n---", text, flags=re.S)
fm = yaml.safe_load(m.group(1)) if m else {}
print(fm.get("locale") or "en-US")
' "$SCRIPT")"

case "$SCENARIO" in
  lapfix_1950) UI_TEST="LapPulseUITests/MarketingRecordingUITests/testRecordLapFix1950" ;;
  *) die "unsupported marketing scenario '$SCENARIO' (add it to SampleSwimData + MarketingRecordingUITests)" ;;
esac

WORK_DIR="$(mktemp -d -t lappulse-mkt)"
REC_PID=""
TEST_PID=""
cleanup() {
  [ -n "$REC_PID" ] && kill -INT "$REC_PID" 2>/dev/null || true
  [ -n "$TEST_PID" ] && kill "$TEST_PID" 2>/dev/null || true
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT
UI_RAW="$WORK_DIR/ui_raw.mp4"
FINAL_MP4="$DIR/final.mp4"

if [ ! -d "LapPulse.xcodeproj" ]; then
  echo "==> generating LapPulse.xcodeproj via xcodegen"
  command -v xcodegen >/dev/null || die "xcodegen not found (brew install xcodegen)"
  xcodegen generate
fi

echo "==> 2/4 record real simulator UI (scenario=$SCENARIO)"
SIM_NAME="${LAPPULSE_SIMULATOR_NAME:-iPhone 16 Pro Max}"
SIM_UDID="$(xcrun simctl list devices available | grep -m1 "${SIM_NAME} (" | sed -E 's/.*\(([A-F0-9-]+)\).*/\1/')"
[ -n "$SIM_UDID" ] || die "${SIM_NAME} simulator not found"

xcrun simctl boot "$SIM_UDID" 2>/dev/null || true
xcrun simctl bootstatus "$SIM_UDID" -b
xcrun simctl status_bar "$SIM_UDID" override \
  --time "9:41" \
  --dataNetwork wifi \
  --wifiMode active \
  --wifiBars 3 \
  --cellularMode active \
  --cellularBars 4 \
  --batteryState charged \
  --batteryLevel 100 2>/dev/null || true

# Pre-build test bundle so recording starts immediately when app launches
xcodebuild build-for-testing \
  -project LapPulse.xcodeproj \
  -scheme LapPulse \
  -destination "platform=iOS Simulator,id=$SIM_UDID" \
  -only-testing:"$UI_TEST" \
  -quiet

# Terminate any stale app instance so we detect the exact launch moment cleanly
xcrun simctl terminate "$SIM_UDID" com.irvingwangjr.lappulse 2>/dev/null || true

# Start UI test runner in background (TEST_RUNNER_ prefix forwards env var into iOS Simulator XCTest process!)
READY_FILE="$WORK_DIR/ui_ready"
TEST_RUNNER_LAPPULSE_RECORD_MARKETING=1 \
TEST_RUNNER_LAPPULSE_RECORD_LOCALE="$LOCALE" \
TEST_RUNNER_LAPPULSE_RECORD_READY_FILE="$READY_FILE" \
xcodebuild test-without-building \
  -project LapPulse.xcodeproj \
  -scheme LapPulse \
  -destination "platform=iOS Simulator,id=$SIM_UDID" \
  -only-testing:"$UI_TEST" \
  -quiet &
TEST_PID=$!

# Wait until MarketingRecordingUITests confirms the first app screen (tabButton_1) is rendered
# so recordVideo captures zero Home Screen / launch-animation frames.
for _ in $(seq 1 600); do
  if ! kill -0 "$TEST_PID" 2>/dev/null; then
    break
  fi
  if [ -f "$READY_FILE" ]; then
    break
  fi
  sleep 0.05
done

xcrun simctl io "$SIM_UDID" recordVideo --codec=h264 --force "$UI_RAW" >/dev/null 2>&1 &
REC_PID=$!

TEST_RC=0
wait "$TEST_PID" || TEST_RC=$?

kill -INT "$REC_PID" 2>/dev/null || true
wait "$REC_PID" 2>/dev/null || true
xcrun simctl status_bar "$SIM_UDID" clear 2>/dev/null || true

[ "$TEST_RC" -eq 0 ] || die "MarketingRecordingUITests failed (exit $TEST_RC)"
[ -s "$UI_RAW" ] || die "Recorded UI video is empty: $UI_RAW"

echo "==> 3/4 compose 1080x1920 final.mp4"
COMPOSE_ARGS=(
  python3 scripts/marketing_compose.py
  --script "$SCRIPT"
  --ui-video "$UI_RAW"
  --ui-trim-start 0.3
  --out "$FINAL_MP4"
)
if [ -n "$HOOK_CLIP" ]; then
  COMPOSE_ARGS+=(--hook-clip "$HOOK_CLIP")
fi
if [ -n "$AUDIO_CLIP" ]; then
  COMPOSE_ARGS+=(--audio "$AUDIO_CLIP")
fi
"${COMPOSE_ARGS[@]}"

if [ "$NO_PUBLISH" -eq 1 ]; then
  echo "==> 4/4 local review only (--no-publish)"
  python3 scripts/marketing_review.py review --script "$SCRIPT" --video "$FINAL_MP4" --out "$DIR/review"
  echo "done: wrote $FINAL_MP4 and $DIR/review"
  exit 0
fi

echo "==> 4/4 publish & generate review bundle"
if [ -n "$PUBLISH_MODE" ]; then
  scripts/marketing_publish.sh "$PLATFORM" "$SLUG" "$FINAL_MP4" "$PUBLISH_MODE"
else
  scripts/marketing_publish.sh "$PLATFORM" "$SLUG" "$FINAL_MP4"
fi
