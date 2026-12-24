#!/bin/sh
# Packs Totality.app into Totality.dmg. Finder lays out the window, so macOS may ask to let your terminal control it.
# window.tiff comes from window.swift:
#   swift installer/window.swift && tiffutil -cathidpicheck installer/window.png installer/window@2x.png -out installer/window.tiff
set -e
[ ! -e /Volumes/Totality ] || { echo "Eject the Totality disk first."; exit 1; }
WORK=$(mktemp -d)
trap 'hdiutil detach -quiet /Volumes/Totality 2>/dev/null || true; rm -rf "$WORK"' EXIT
mkdir -p "$WORK/disk/.background"
ditto "$1" "$WORK/disk/Totality.app"
ln -s /Applications "$WORK/disk/Applications"
cp installer/window.tiff "$WORK/disk/.background/"
hdiutil create -quiet -volname Totality -srcfolder "$WORK/disk" -fs HFS+ -format UDRW -size 40m "$WORK/draft.dmg"
hdiutil attach -quiet -readwrite -noverify -noautoopen "$WORK/draft.dmg"
osascript > /dev/null <<'SCRIPT'
tell application "Finder" to tell disk "Totality"
  open
  set view to container window
  set current view of view to icon view
  set toolbar visible of view to false
  set statusbar visible of view to false
  set pathbar visible of view to false
  set bounds of view to {300, 160, 960, 608}
  set options to icon view options of view
  set arrangement of options to not arranged
  set icon size of options to 128
  set text size of options to 13
  set background picture of options to file ".background:window.tiff"
  set position of item "Totality.app" to {150, 188}
  set position of item "Applications" to {510, 188}
  update without registering applications
  delay 2
  close view
end tell
SCRIPT
for _ in 1 2 3 4 5 6 7 8 9 10; do  # Finder saves the layout a moment later
  sync
  LC_ALL=C grep -aq backgroundImageAlias /Volumes/Totality/.DS_Store 2>/dev/null && SAVED=yes && break
  sleep 1
done
[ "$SAVED" ] || { ls -la /Volumes/Totality; echo "Finder did not save the window layout. Run it again."; exit 1; }
cp icon/AppIcon.icns /Volumes/Totality/.VolumeIcon.icns
xattr -wx com.apple.FinderInfo 0000000000000000040000000000000000000000000000000000000000000000 /Volumes/Totality  # use that icon; Finder drops it if it comes earlier
rm -rf /Volumes/Totality/.fseventsd
[ -f /Volumes/Totality/.VolumeIcon.icns ]
hdiutil detach -quiet /Volumes/Totality
hdiutil convert -quiet "$WORK/draft.dmg" -format ULMO -ov -o Totality.dmg
hdiutil verify -quiet Totality.dmg
shasum -a 256 Totality.dmg
