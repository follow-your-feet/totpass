#!/bin/bash
# Builds build/TOTPass.app.  `./build.sh install` also copies it to /Applications and starts it.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
APP=build/TOTPass.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/mac/AppIcon.icns Resources/mac/MenuIcon*.png "$APP/Contents/Resources/"
cp -R Sources/Shared/*.lproj "$APP/Contents/Resources/"
cp .build/release/TOTPass "$APP/Contents/MacOS/TOTPass"
cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>com.follow-your-feet.totpass</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleName</key><string>TOTPass</string>
    <key>CFBundleExecutable</key><string>TOTPass</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><false/>
</dict>
</plist>
EOF

# A stable signing identity keeps keychain access across rebuilds (ad-hoc "-" re-prompts every build).
IDENTITY="${IDENTITY:-$(security find-identity -v -p codesigning | awk '/Apple Development|Developer ID Application/ {print $2; exit}')}"
codesign --force --sign "${IDENTITY:--}" --identifier com.follow-your-feet.totpass "$APP"
"$APP/Contents/MacOS/TOTPass" --selftest

if [ "${1:-}" = "install" ]; then
    pkill -x TOTPass || true
    rm -rf /Applications/TOTPass.app
    cp -R "$APP" /Applications/
    open /Applications/TOTPass.app
    echo "installed and started /Applications/TOTPass.app"
fi
