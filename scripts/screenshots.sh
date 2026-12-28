#!/bin/bash
# Runs the debug app with sample data in a simulator and saves a picture of each screen.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/screenshots
DEVICE=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
phones = [d for r, ds in sorted(json.load(sys.stdin)["devices"].items()) if "iOS" in r for d in ds if d["name"].startswith("iPhone")]
print(phones[-1]["udid"])')
xcrun simctl bootstatus "$DEVICE" -b
xcodebuild -project Motil.xcodeproj -scheme Motil -configuration Debug -destination "id=$DEVICE" \
  -derivedDataPath build/derived-sim CODE_SIGNING_ALLOWED=NO build
xcrun simctl install "$DEVICE" build/derived-sim/Build/Products/Debug-iphonesimulator/Motil.app
shoot() { # name, then launch arguments
  xcrun simctl terminate "$DEVICE" app.motil.ios 2>/dev/null || true
  xcrun simctl launch "$DEVICE" app.motil.ios -sample YES "${@:2}"
  sleep 4
  xcrun simctl io "$DEVICE" screenshot "build/screenshots/$1.png"
}
shoot warmup -screen today # The first launch is slow, so its picture is thrown away.
sleep 10
rm build/screenshots/warmup.png
for MODE in light dark; do
  xcrun simctl ui "$DEVICE" appearance $MODE
  for SCREEN in today food trends care session wrapup over log result condition welcome medicines settings; do
    shoot "$SCREEN-$MODE" -screen $SCREEN
  done
  for SCREEN in today trends care log result; do
    shoot "$SCREEN-bottom-$MODE" -screen $SCREEN -bottom YES
  done
done
