#!/bin/bash
set -eu
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
app=build/AirPanel.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/AirPanel.iconset
plutil -lint Info.plist
cp Info.plist "$app/Contents/Info.plist"
if [[ -s .bundle-id ]]; then
    plutil -replace CFBundleIdentifier -string "$(cat .bundle-id)" "$app/Contents/Info.plist"
fi
xcrun swift Icon.swift build/AirPanel.iconset
iconutil -c icns build/AirPanel.iconset -o "$app/Contents/Resources/AirPanel.icns"
xcrun clang -Wall -Wextra -fobjc-arc -O2 -c Sources/Panel.m -o build/Panel.o
xcrun swiftc -O -parse-as-library -import-objc-header Sources/Panel.h Sources/*.swift build/Panel.o -o "$app/Contents/MacOS/AirPanel"
codesign --force --sign - --options runtime "$app"
codesign --verify --strict --verbose=2 "$app"
ditto -c -k --keepParent "$app" build/AirPanel.zip
