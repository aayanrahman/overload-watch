#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

OUT_DIR="${1:-docs/screenshots}"
DERIVED_DATA="${DERIVED_DATA_PATH:-build/screenshots-derived}"
mkdir -p "$OUT_DIR"

if [[ ! -d "Overload.xcodeproj" ]]; then
  echo "Generating Overload.xcodeproj with XcodeGen..."
  xcodegen generate --spec project.yml
fi

read_udids() {
  python3 - <<'PY'
import json, subprocess, sys

data = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))
devices = data.get("devices", {})

def pick(runtime_key_substr, preferred_names):
    candidates = []
    for runtime, devs in sorted(devices.items(), reverse=True):
        if runtime_key_substr not in runtime:
            continue
        for d in devs:
            if d.get("isAvailable", True):
                candidates.append((runtime, d["name"], d["udid"]))
    for pref in preferred_names:
        for _, name, udid in candidates:
            if pref in name:
                return f"{name}|{udid}"
    if candidates:
        _, name, udid = candidates[0]
        return f"{name}|{udid}"
    return ""

watch = pick("watchOS", ["Apple Watch Series 10 (46mm)", "Apple Watch Series 10", "Apple Watch Ultra 2", "Apple Watch"])
iphone = pick("iOS", ["iPhone 16 Pro", "iPhone 16", "iPhone 15 Pro", "iPhone 15", "iPhone"])

if not watch or not iphone:
    sys.stderr.write(f"Could not find available simulators (watch={watch!r}, iphone={iphone!r})\n")
    sys.exit(1)

print(watch)
print(iphone)
PY
}

SIM_INFO="$(read_udids)"
WATCH_LINE="$(echo "$SIM_INFO" | sed -n '1p')"
IPHONE_LINE="$(echo "$SIM_INFO" | sed -n '2p')"

WATCH_NAME="${WATCH_LINE%%|*}"
WATCH_UDID="${WATCH_LINE##*|}"
IPHONE_NAME="${IPHONE_LINE%%|*}"
IPHONE_UDID="${IPHONE_LINE##*|}"

echo "Selected watchOS Simulator: $WATCH_NAME ($WATCH_UDID)"
echo "Selected iOS Simulator:     $IPHONE_NAME ($IPHONE_UDID)"

cleanup() {
  xcrun simctl shutdown "$WATCH_UDID" >/dev/null 2>&1 || true
  xcrun simctl shutdown "$IPHONE_UDID" >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "Booting simulators..."
xcrun simctl boot "$WATCH_UDID" >/dev/null 2>&1 || true
xcrun simctl boot "$IPHONE_UDID" >/dev/null 2>&1 || true
xcrun simctl bootstatus "$WATCH_UDID" -b
xcrun simctl bootstatus "$IPHONE_UDID" -b

xcrun simctl ui "$IPHONE_UDID" appearance dark >/dev/null 2>&1 || true
xcrun simctl status_bar "$IPHONE_UDID" override \
  --time "9:41" \
  --dataNetwork wifi \
  --wifiMode active \
  --wifiBars 3 \
  --cellularMode active \
  --cellularBars 4 \
  --batteryState charged \
  --batteryLevel 100 >/dev/null 2>&1 || true

echo "Building OverloadWatch for watchOS Simulator..."
xcodebuild build \
  -project Overload.xcodeproj \
  -scheme OverloadWatch \
  -destination "id=$WATCH_UDID" \
  -configuration Debug \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  -quiet

echo "Building OverloadCompanion for iOS Simulator..."
xcodebuild build \
  -project Overload.xcodeproj \
  -scheme OverloadCompanion \
  -destination "id=$IPHONE_UDID" \
  -configuration Debug \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  -quiet

WATCH_APP="$DERIVED_DATA/Build/Products/Debug-watchsimulator/OverloadWatch.app"
IPHONE_APP="$DERIVED_DATA/Build/Products/Debug-iphonesimulator/OverloadCompanion.app"

WATCH_BUNDLE_ID="$(plutil -extract CFBundleIdentifier raw "$WATCH_APP/Info.plist")"
IPHONE_BUNDLE_ID="$(plutil -extract CFBundleIdentifier raw "$IPHONE_APP/Info.plist")"

echo "Installing apps ($WATCH_BUNDLE_ID, $IPHONE_BUNDLE_ID)..."
xcrun simctl install "$WATCH_UDID" "$WATCH_APP"
xcrun simctl install "$IPHONE_UDID" "$IPHONE_APP"

capture_scene() {
  local udid="$1"
  local bundle_id="$2"
  local scene="$3"
  local output_file="$4"

  echo "Capturing scene '$scene' -> $output_file"
  xcrun simctl terminate "$udid" "$bundle_id" >/dev/null 2>&1 || true
  sleep 1
  xcrun simctl launch "$udid" "$bundle_id" -overload-demo-scene "$scene" >/dev/null
  sleep 4
  xcrun simctl io "$udid" screenshot "$output_file"
  if [[ ! -s "$output_file" ]]; then
    echo "ERROR: Screenshot $output_file is missing or empty" >&2
    exit 1
  fi
}

# WatchOS screenshots covering all 4 required ring states
capture_scene "$WATCH_UDID" "$WATCH_BUNDLE_ID" "watch-open"        "$OUT_DIR/watch-home-open.png"
capture_scene "$WATCH_UDID" "$WATCH_BUNDLE_ID" "watch-in-progress" "$OUT_DIR/watch-in-progress.png"
capture_scene "$WATCH_UDID" "$WATCH_BUNDLE_ID" "watch-rest"        "$OUT_DIR/watch-completed-rest.png"
capture_scene "$WATCH_UDID" "$WATCH_BUNDLE_ID" "watch-focus"       "$OUT_DIR/watch-focus.png"

# iOS Companion screenshots
capture_scene "$IPHONE_UDID" "$IPHONE_BUNDLE_ID" "companion-open-rest"   "$OUT_DIR/companion-dashboard-open-rest.png"
capture_scene "$IPHONE_UDID" "$IPHONE_BUNDLE_ID" "companion-in-progress" "$OUT_DIR/companion-in-progress.png"
capture_scene "$IPHONE_UDID" "$IPHONE_BUNDLE_ID" "companion-history"     "$OUT_DIR/companion-history.png"

echo "Captured screenshots:"
ls -lh "$OUT_DIR"/*.png
