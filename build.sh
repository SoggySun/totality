#!/bin/sh
# Builds "Totality.app" (menu bar only, no Dock icon) and installs it in /Applications.
# It has to run from there: macOS drops the item of an app that runs from anywhere else.
set -e
cd "$(dirname "$0")"
APP="Totality.app"
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp icon/AppIcon.icns icon/Assets.car "$APP/Contents/Resources/"
swiftc -O -parse-as-library -swift-version 5 -import-objc-header bridge.h Totality.swift -o "$APP/Contents/MacOS/Totality"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.tarfee.totality</string>
<key>CFBundleName</key><string>Totality</string>
<key>CFBundleExecutable</key><string>Totality</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleIconName</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.1</string>
<key>CFBundleVersion</key><string>2</string>
<key>LSMinimumSystemVersion</key><string>27.0</string>
<key>LSUIElement</key><true/>
<key>NSDownloadsFolderUsageDescription</key><string>So Totality can move its disk image to the Trash after installing.</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
"$APP/Contents/MacOS/Totality" --check
if [ "$1" = "--dmg" ]; then  # a release: leaves Totality.dmg here and installs nothing
  sh installer/dmg.sh "$APP"
  rm -rf "$APP"
  exit
fi
pkill -x Totality || true
# Move, not copy: a second bundle here shows up as a duplicate in Spotlight and Apps.
rm -rf "/Applications/$APP" && mv "$APP" "/Applications/$APP"
open "/Applications/$APP"
echo "Installed /Applications/$APP"
