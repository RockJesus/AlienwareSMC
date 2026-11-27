#!/bin/bash
# Builds AlienwareSMC.kext from the modified VirtualSMC SMCDellSensors plugin.
# Requirements: Xcode command line tools (xcodebuild), curl, unzip, plutil.
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
VERSION="1.0.0"
BUNDLE_ID="com.rockjesus.AlienwareSMC"
WORK="${WORK:-$(mktemp -d)}"
mkdir -p "$WORK"
echo "== work dir: $WORK"

cd "$WORK"
echo "== fetching upstream sources"
curl -sL -o vsmc.zip https://codeload.github.com/acidanthera/VirtualSMC/zip/refs/heads/master
curl -sL -o lilu.zip https://codeload.github.com/acidanthera/Lilu/zip/refs/heads/master
curl -sL -o mksdk.zip https://codeload.github.com/acidanthera/MacKernelSDK/zip/refs/heads/master
unzip -qo vsmc.zip; unzip -qo lilu.zip; unzip -qo mksdk.zip
mv Lilu-master Lilu
mv MacKernelSDK-master VirtualSMC-master/MacKernelSDK

cd VirtualSMC-master
echo "== preparing Lilu SDK headers"
mkdir -p Lilu.kext/Contents/Resources
cp -R ../Lilu/Lilu/Headers Lilu.kext/Contents/Resources/Headers
cp -R ../Lilu/Lilu/Library Lilu.kext/Contents/Resources/Library
cp -R ../Lilu/hde Lilu.kext/Contents/hde
rm -f Lilu.kext/Contents/Resources/Headers/capstone
mkdir -p Lilu.kext/Contents/Resources/Headers/capstone
cp ../Lilu/capstone/include/*.h Lilu.kext/Contents/Resources/Headers/capstone/

echo "== applying payload"
cp "$REPO/payload/SMIMonitor.cpp" "$REPO/payload/SMIMonitor.hpp" "$REPO/payload/SMCDellSensors.cpp" Sensors/SMCDellSensors/

echo "== building"
xcodebuild -project VirtualSMC.xcodeproj -target SMCDellSensors -configuration Release \
    ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO build

echo "== packaging"
rm -rf "$REPO/dist/AlienwareSMC.kext"
cp -R build/Release/SMCDellSensors.kext "$REPO/dist/AlienwareSMC.kext"
K="$REPO/dist/AlienwareSMC.kext"
P="$K/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$P"
plutil -replace CFBundleName -string AlienwareSMC "$P"
plutil -replace CFBundleExecutable -string AlienwareSMC "$P"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$P"
plutil -replace CFBundleVersion -string "$VERSION" "$P"
plutil -replace IOKitPersonalities.SMCDellSensors.CFBundleIdentifier -string "$BUNDLE_ID" "$P"
plutil -replace IOKitPersonalities.SMCDellSensors.IOMatchCategory -string AlienwareSMC "$P"
mv "$K/Contents/MacOS/SMCDellSensors" "$K/Contents/MacOS/AlienwareSMC"
rm -f "$REPO/dist/AlienwareSMC-$VERSION.zip"
ditto -c -k --sequesterRsrc --keepParent "$K" "$REPO/dist/AlienwareSMC-$VERSION.zip"

echo "== done: $REPO/dist/AlienwareSMC-$VERSION.zip"
