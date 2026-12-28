#!/bin/bash
# Runs the debug app with sample data in a simulator and saves a picture of each screen.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/screenshots
pick() { # the newest simulator whose name matches
  xcrun simctl list devices available -j | python3 -c '
import json, re, sys
phones = [d for r, ds in sorted(json.load(sys.stdin)["devices"].items()) if "iOS" in r for d in ds if re.search(sys.argv[1], d["name"])]
print(phones[-1]["udid"] if phones else "")' "$1"
}
PHONE=$(pick '^iPhone \d+ Pro$')
[ -n "$PHONE" ] || PHONE=$(pick '^iPhone')
IPAD=$(pick '^iPad Pro 11')
xcodebuild -project Motil.xcodeproj -scheme Motil -configuration Debug -destination "id=$PHONE" \
  -derivedDataPath build/derived-sim -clonedSourcePackagesDirPath build/packages CODE_SIGNING_ALLOWED=NO build
open_device() { # Only one simulator runs at a time, because two are too much for a small Mac.
  DEVICE=$1
  xcrun simctl shutdown all
  xcrun simctl bootstatus "$DEVICE" -b
  xcrun simctl install "$DEVICE" build/derived-sim/Build/Products/Debug-iphonesimulator/Motil.app
  shoot warmup -screen today # The first launch is slow, so its picture is thrown away.
  sleep 10
  rm build/screenshots/warmup.png
}
shoot() { # name, then launch arguments
  xcrun simctl terminate "$DEVICE" app.motil.ios 2>/dev/null || true
  xcrun simctl launch "$DEVICE" app.motil.ios -sample YES "${@:2}"
  sleep 4
  xcrun simctl io "$DEVICE" screenshot "build/screenshots/$1.png"
}
at() { # screen, then how far down the page to open it
  for Y in "${@:2}"; do shoot "$1-$Y" -screen "$1" -scroll "$Y"; done
}

# iPad upright, then the same app drawn at the size of a sideways iPad.
open_device "$IPAD"
for SCREEN in today food trends care log result condition session welcome plan settings medicine; do shoot "ipad-$SCREEN" -screen $SCREEN; done
for Y in 0.5 1; do shoot "ipad-today-$Y" -screen today -scroll $Y; shoot "ipad-trends-$Y" -screen trends -scroll $Y; done
for SCREEN in today food trends care log session; do shoot "wide-$SCREEN" -screen $SCREEN -sideways YES; done
shoot wide-today-1 -screen today -sideways YES -scroll 1

# iPhone, further down each page too.
open_device "$PHONE"
at today 0 0.3 0.5 0.7
at trends 0 0.2 0.4 0.6 0.8
at care 0 0.4 0.7
at log 0 0.45 0.75
at food 0 0.35
at condition 0 0.5
at plan 0 0.5 1
at settings 0 0.6 1
for SCREEN in addfood newfood addcondition history; do shoot "$SCREEN" -screen $SCREEN; done
for SCREEN in settings medicine; do shoot "$SCREEN-open" -screen $SCREEN -open YES; done
for SCREEN in session wrapup over result welcome about medicines; do shoot "$SCREEN" -screen $SCREEN; done
# Larger text, to catch anything that gets cut off.
xcrun simctl ui "$DEVICE" content_size accessibility-medium
shoot today-large -screen today -scroll 0.35
for SCREEN in trends care; do shoot "$SCREEN-large" -screen $SCREEN; done
