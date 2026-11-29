#!/usr/bin/env bash
set -euo pipefail

# LapPulse Automated Simulator Unit Test & 14-Screen Visual QA Harness
# Usage:
#   ./scripts/sim_visual_qa.sh                     # Full run: xcodebuild test + 14-screen capture
#   ./scripts/sim_visual_qa.sh --screenshots-only  # Skip xcodebuild test (reuses DERIVED_DATA build)

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_PATH="${ROOT_DIR}/LapPulse.xcodeproj"
SCHEME="LapPulse"
BUNDLE_ID="com.irvingwangjr.lappulse"
DERIVED_DATA="${DERIVED_DATA:-/tmp/lappulse_dd}"
OUT_DIR="${QA_OUT_DIR:-${ROOT_DIR}/build/qa_screenshots}"
QA_LANG="${QA_LANG:-zh-Hans}"
SCREENSHOTS_ONLY="false"

if [[ "${1:-}" == "--screenshots-only" ]]; then
  SCREENSHOTS_ONLY="true"
fi

mkdir -p "$OUT_DIR"

# 1. Pick target iPhone Simulator (prefer booted -> iPhone 16 Pro Max -> any available iPhone)
pick_simulator_udid() {
  local booted
  booted="$(xcrun simctl list devices booted -j | python3 -c '
import json, sys
data = json.load(sys.stdin)
for rt, devs in data.get("devices", {}).items():
    if "iOS" not in rt: continue
    for d in devs:
        if d.get("state") == "Booted" and "iPhone" in d.get("name", ""):
            print(d["udid"]); sys.exit(0)
')"
  if [[ -n "$booted" ]]; then
    echo "$booted"
    return
  fi

  xcrun simctl list devices available -j | python3 -c '
import json, sys
data = json.load(sys.stdin)
preferred = [
    "iPhone 18 Pro Max", "iPhone 17 Pro Max", "iPhone 16 Pro Max",
    "iPhone 18 Pro", "iPhone 17 Pro", "iPhone 16 Pro",
    "iPhone 18", "iPhone 17", "iPhone 16", "iPhone 15 Pro Max", "iPhone 15 Pro"
]
candidates = []
for rt, devs in sorted(data.get("devices", {}).items(), reverse=True):
    if "iOS" not in rt: continue
    for d in devs:
        if d.get("isAvailable") and "iPhone" in d.get("name", ""):
            candidates.append((d["name"], d["udid"]))
for name in preferred:
    for cn, udid in candidates:
        if cn == name:
            print(udid); sys.exit(0)
non_fold = [(cn, udid) for cn, udid in candidates if "Fold" not in cn]
if non_fold:
    print(non_fold[0][1])
elif candidates:
    print(candidates[0][1])
'
}

SIM_UDID="${SIM_UDID:-$(pick_simulator_udid)}"
if [[ -z "$SIM_UDID" ]]; then
  echo "ERROR: No available iOS iPhone Simulator found." >&2
  exit 1
fi

echo "==> Using Simulator UDID: $SIM_UDID (Lang: $QA_LANG)"
xcrun simctl boot "$SIM_UDID" 2>/dev/null || true
xcrun simctl bootstatus "$SIM_UDID" -b

# Lock Apple Keynote status bar (9:41, full battery/signal)
xcrun simctl status_bar "$SIM_UDID" override \
  --time "9:41" \
  --dataNetwork wifi \
  --wifiMode active \
  --wifiBars 3 \
  --cellularMode active \
  --cellularBars 4 \
  --batteryState charged \
  --batteryLevel 100 || true

# 2. Run XCTest Unit Suite (LapPulseTests) + XCUITest End-to-End Flow Suite (LapPulseUITests)
if [[ "$SCREENSHOTS_ONLY" == "false" ]]; then
  echo "==> Running XCTest Unit & XCUITest Flow Suites (LapPulseTests + LapPulseUITests)..."
  xcodebuild test \
    -project "$PROJECT_PATH" \
    -scheme "$SCHEME" \
    -configuration Debug \
    -sdk iphonesimulator \
    -destination "platform=iOS Simulator,id=${SIM_UDID}" \
    -derivedDataPath "$DERIVED_DATA" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY=""
fi

APP_PATH="${DERIVED_DATA}/Build/Products/Debug-iphonesimulator/LapPulse.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "==> Building Debug Simulator app..."
  xcodebuild build \
    -project "$PROJECT_PATH" \
    -scheme "$SCHEME" \
    -configuration Debug \
    -sdk iphonesimulator \
    -destination "platform=iOS Simulator,id=${SIM_UDID}" \
    -derivedDataPath "$DERIVED_DATA" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY=""
fi

echo "==> Clean-installing $APP_PATH for deterministic visual QA..."
xcrun simctl terminate "$SIM_UDID" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl uninstall "$SIM_UDID" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl install "$SIM_UDID" "$APP_PATH"

capture_screen() {
  local name="$1"
  local wait_sec="$2"
  local lang="$3"
  shift 3
  xcrun simctl terminate "$SIM_UDID" "$BUNDLE_ID" 2>/dev/null || true
  xcrun simctl launch "$SIM_UDID" "$BUNDLE_ID" -AppleLanguages "(${lang})" "$@" >/dev/null
  sleep "$wait_sec"
  local out="${OUT_DIR}/qa_${name}.png"
  if ! xcrun simctl io "$SIM_UDID" screenshot "$out" >/dev/null 2>&1; then
    xcrun simctl io "$SIM_UDID" screenshot --display=1 "$out" >/dev/null
  fi
  local bytes
  bytes="$(stat -f%z "$out" 2>/dev/null || wc -c < "$out")"
  if [[ "$bytes" -lt 20000 ]]; then
    echo "FAIL: Screenshot $out is unexpectedly tiny (${bytes} bytes)!" >&2
    exit 1
  fi
  printf "  [OK] %-16s (%s) -> %s (%d KB)\n" "$name" "$lang" "$out" "$((bytes / 1024))"
}

echo "==> Capturing 15 primary QA screens (${QA_LANG}) + 6 multi-locale overflow screens (de + en)..."
capture_screen "splash"       2.2 "$QA_LANG" -qaScreen splash
capture_screen "onb_1"        1.6 "$QA_LANG" -qaScreen splash -qaOnbStep 1
capture_screen "onb_4"        1.6 "$QA_LANG" -qaScreen splash -qaOnbStep 4
capture_screen "onb_5"        1.6 "$QA_LANG" -qaScreen splash -qaOnbStep 5
capture_screen "empty"        1.8 "$QA_LANG" -qaScreen empty
capture_screen "hub"          1.8 "$QA_LANG" -qaScreen hub
capture_screen "log"          1.8 "$QA_LANG" -qaScreen log
capture_screen "records"      1.8 "$QA_LANG" -qaScreen records
capture_screen "settings"     1.8 "$QA_LANG" -qaScreen settings
capture_screen "manual"       2.2 "$QA_LANG" -qaScreen manual
capture_screen "detail"       2.2 "$QA_LANG" -qaScreen detail
capture_screen "lapfixer"     2.2 "$QA_LANG" -qaScreen lapfixer
capture_screen "sharecard"    2.4 "$QA_LANG" -qaScreen sharecard
capture_screen "swolf"        2.2 "$QA_LANG" -qaScreen swolf
capture_screen "paywall"      2.2 "$QA_LANG" -qaScreen paywall

# Multi-locale long-string overflow checks (German = longest European words; English = global baseline)
capture_screen "de_hub"       1.8 "de"       -qaScreen hub
capture_screen "de_records"   1.8 "de"       -qaScreen records
capture_screen "de_settings"  1.8 "de"       -qaScreen settings
capture_screen "en_hub"       1.8 "en"       -qaScreen hub
capture_screen "en_records"   1.8 "en"       -qaScreen records
capture_screen "en_settings"  1.8 "en"       -qaScreen settings

xcrun simctl terminate "$SIM_UDID" "$BUNDLE_ID" 2>/dev/null || true
echo "==> ALL 21 MULTI-LOCALE SCREENSHOTS PASSED & SAVED TO: ${OUT_DIR}"
