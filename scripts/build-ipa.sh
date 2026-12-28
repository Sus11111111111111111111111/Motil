#!/bin/bash
# Builds build/Motil.ipa on a Mac with Xcode 26 or later.
# The IPA isn't signed for a device. Sign it while installing (see README).
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf build/ipa build/Motil.ipa
xcodebuild -project Motil.xcodeproj -scheme Motil -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build/derived -clonedSourcePackagesDirPath build/packages \
  CODE_SIGNING_ALLOWED=NO build
mkdir -p build/ipa/Payload
cp -R build/derived/Build/Products/Release-iphoneos/Motil.app build/ipa/Payload/
# Without this text iOS refuses to set alarms.
/usr/libexec/PlistBuddy -c "Print :NSAlarmKitUsageDescription" build/ipa/Payload/Motil.app/Info.plist
# An ad-hoc signature records the HealthKit entitlement so signing tools can pick it up.
codesign --force --sign - --entitlements Config/Motil.entitlements build/ipa/Payload/Motil.app
(cd build/ipa && zip -qry ../Motil.ipa Payload)
echo "Built $(pwd)/build/Motil.ipa"
