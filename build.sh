#!/bin/bash
# Build DistrictZikr.app, install to /Applications and launch it.
set -e
APP=DistrictZikr
cd "$(dirname "$0")"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/$APP"

rm -rf build && mkdir -p build/$APP.app/Contents/{MacOS,Resources}
cp "$BIN" build/$APP.app/Contents/MacOS/$APP

# icon
swift Scripts/make_icon.swift build/icon.png
SET=build/AppIcon.iconset && mkdir -p $SET
for s in 16 32 128 256 512; do
  sips -z $s $s build/icon.png --out $SET/icon_${s}x${s}.png >/dev/null
  sips -z $((s*2)) $((s*2)) build/icon.png --out $SET/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns $SET -o build/$APP.app/Contents/Resources/AppIcon.icns

cat > build/$APP.app/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>District Zikr</string>
<key>CFBundleDisplayName</key><string>District Zikr</string>
<key>CFBundleIdentifier</key><string>com.local.districtzikr</string>
<key>CFBundleExecutable</key><string>$APP</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoads</key><true/></dict>
</dict></plist>
PLIST
codesign --force --deep --sign - build/$APP.app

DEST=/Applications
[ -w "$DEST" ] || { DEST="$HOME/Applications"; mkdir -p "$DEST"; }
rm -rf "$DEST/$APP.app" && cp -R build/$APP.app "$DEST/"
echo "Installed to $DEST/$APP.app"
open "$DEST/$APP.app"
