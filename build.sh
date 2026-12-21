#!/bin/zsh
set -eu
cd "${0:A:h}"
app="$PWD/build/WegDamit.app"
mkdir -p "$app/Contents/MacOS" "$XDG_CACHE_HOME/wegdamit"
mkdir -p "$app/Contents/Resources"
if [[ ! -f build/Mark.icns ]]; then zsh icon.sh; fi
cp build/Mark.icns "$app/Contents/Resources/"
swiftc -swift-version 5 -parse-as-library -target arm64-apple-macos15.0 -module-cache-path "$XDG_CACHE_HOME/wegdamit" Sources/*.swift -o "$app/Contents/MacOS/WegDamit"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>WegDamit</string>
<key>CFBundleIdentifier</key><string>local.wegdamit.mac</string>
<key>CFBundleIconFile</key><string>Mark.icns</string>
<key>CFBundleName</key><string>WegDamit</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.7</string>
<key>CFBundleVersion</key><string>8</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
</dict></plist>
PLIST
codesign --force --sign - "$app"
