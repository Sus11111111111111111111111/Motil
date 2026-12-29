#!/bin/bash
# Runs the debug app with sample data in a simulator and saves a picture of each screen.
# Takes one set of pictures: iphone, ipad, baby or arabic.
set -euo pipefail
cd "$(dirname "$0")/.."
SET=${1:-iphone}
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
EXTRA=() # launch arguments that every picture of a set gets
open_device() { # Only one simulator runs at a time, because two are too much for a small Mac.
  DEVICE=$1
  xcrun simctl shutdown all
  xcrun simctl bootstatus "$DEVICE" -b
  xcrun simctl install "$DEVICE" build/derived-sim/Build/Products/Debug-iphonesimulator/Motil.app
  shoot warmup -screen today # The first launch is slow, so its picture is thrown away.
  sleep 10
  rm build/screenshots/warmup.jpg
}
shoot() { # name, then launch arguments
  xcrun simctl terminate "$DEVICE" app.motil.ios 2>/dev/null || true
  xcrun simctl launch "$DEVICE" app.motil.ios -sample YES ${EXTRA[@]+"${EXTRA[@]}"} "${@:2}"
  sleep 4
  xcrun simctl io "$DEVICE" screenshot --type=jpeg "build/screenshots/$1.jpg"
}
at() { # screen, then how far down the page to open it
  for Y in "${@:2}"; do shoot "$SET-$1-$Y" -screen "$1" -scroll "$Y"; done
}
each() { for SCREEN in "$@"; do shoot "$SET-$SCREEN" -screen "$SCREEN"; done }

case $SET in
iphone)
  open_device "$PHONE"
  at today 0 0.3 0.5 0.7
  at trends 0 0.2 0.4 0.6 0.8
  at care 0 0.4 0.7
  at log 0 0.45 0.75
  at food 0 0.35
  at guide 0 0.5 1
  at journey 0 0.5 1
  at settings 0 0.6 1
  at consent 0 1
  at terms 0 0.5
  each privacy lock deleteaccount addfood newfood guides history lactose session wrapup over result login confirmemail changeemail welcome about conditions choose medicines
  for SCREEN in settings medicine; do shoot "iphone-$SCREEN-open" -screen $SCREEN -open YES; done
  # Larger text, to catch anything that gets cut off.
  xcrun simctl ui "$DEVICE" content_size accessibility-medium
  shoot iphone-today-large -screen today -scroll 0.35
  for SCREEN in trends care; do shoot "iphone-$SCREEN-large" -screen $SCREEN; done
  ;;
ipad)
  # Upright, then the same app drawn at the size of a sideways iPad.
  open_device "$IPAD"
  each today food trends care log result guide guides session consent terms login welcome choose settings medicine journey
  for Y in 0.5 1; do for SCREEN in today trends; do shoot "ipad-$SCREEN-$Y" -screen $SCREEN -scroll $Y; done; done
  for SCREEN in today food trends care log session journey; do shoot "wide-$SCREEN" -screen $SCREEN -sideways YES; done
  shoot wide-today-1 -screen today -sideways YES -scroll 1
  EXTRA=(-baby YES)
  for SCREEN in today trends care journey bottle; do shoot "ipad-baby-$SCREEN" -screen $SCREEN; done
  shoot wide-baby-today -screen today -sideways YES
  EXTRA=(-AppleLanguages "(ar)")
  for SCREEN in today trends; do shoot "ipad-arabic-$SCREEN" -screen $SCREEN; done
  shoot wide-arabic-today -screen today -sideways YES
  ;;
baby)
  open_device "$PHONE"
  EXTRA=(-baby YES)
  at today 0 0.5 1
  at food 0 1
  at trends 0 0.5 1
  at care 0 0.5 1
  at diaper 0 0.6
  at journey 0 0.5 1
  at bottle 0 0.4
  each feed babyguide babyhelp babyguides babysetup history settings
  EXTRA=()
  each babypage
  ;;
arabic)
  open_device "$PHONE"
  EXTRA=(-AppleLanguages "(ar)")
  at today 0 0.3 0.5 0.7
  at trends 0 0.2 0.4 0.6 0.8
  at care 0 0.5
  at log 0 0.45 0.75
  at food 0 0.35
  at journey 0 0.5 1
  at guide 0 0.5 1
  at settings 0 0.6
  at consent 0 1
  at terms 0 0.5
  at privacy 0 0.5
  each deleteaccount login confirmemail changeemail welcome about conditions choose medicines session over result addfood newfood guides history medicine lactose
  shoot arabic-medicine-open -screen medicine -open YES
  EXTRA=(-AppleLanguages "(ar)" -baby YES)
  for SCREEN in today food trends care diaper feed journey bottle babyguide; do shoot "arabic-baby-$SCREEN" -screen $SCREEN; done
  ;;
esac
