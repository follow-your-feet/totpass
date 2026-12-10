#!/bin/bash
# Signed release builds with the company team (Follow Your Feet OÜ). Signing and notarization use the
# Apple account signed in to Xcode, so no passwords are needed here.
#
#   ./release.sh github     Mac app, Developer ID, notarized → build/release/TOTPass-<version>.zip (for GitHub Releases)
#   ./release.sh appstore   Mac app, sandboxed (TOTPass-AppStore.entitlements) → uploaded to App Store Connect
#   ./release.sh ios        iPhone app → uploaded to App Store Connect
#
# The build number is the current date and time, so every upload gets a higher one than the last.
set -euo pipefail
cd "$(dirname "$0")"

TEAM=586D6GYT6B
OUT=build/release
MODE=${1:?usage: ./release.sh github|appstore|ios}
BUILD=$(date +%Y%m%d.%H%M)
extra=()
case $MODE in
    github)   scheme=TOTPass;    dest='generic/platform=macOS'; method=developer-id; destination=upload ;;
    appstore) scheme=TOTPass;    dest='generic/platform=macOS'; method=app-store-connect; destination=upload
              extra=(CODE_SIGN_ENTITLEMENTS=TOTPass-AppStore.entitlements 'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) APP_STORE') ;;
    ios)      scheme=TOTPassiOS; dest='generic/platform=iOS';   method=app-store-connect; destination=upload ;;
    *) echo "unknown mode: $MODE" >&2; exit 1 ;;
esac

archive=$OUT/$MODE.xcarchive
rm -rf "$archive" "${OUT:?}/$MODE"
mkdir -p "$OUT"
xcodebuild -project TOTPass.xcodeproj -scheme "$scheme" -configuration Release -destination "$dest" \
    -archivePath "$archive" -allowProvisioningUpdates DEVELOPMENT_TEAM=$TEAM CURRENT_PROJECT_VERSION="$BUILD" \
    ${extra[@]+"${extra[@]}"} archive

cat > "$OUT/$MODE-options.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key><string>$method</string>
    <key>destination</key><string>$destination</string>
    <key>teamID</key><string>$TEAM</string>
    <key>signingStyle</key><string>automatic</string>
</dict>
</plist>
EOF
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$OUT/$MODE-options.plist" \
    -exportPath "$OUT/$MODE" -allowProvisioningUpdates

if [ "$MODE" != github ]; then
    echo "Uploaded build $BUILD to App Store Connect. It shows up there after Apple has processed it."
    exit 0
fi

# Developer ID: the export above sent the app to Apple's notary service. Wait for it, then take the stapled app.
echo "Waiting for notarization…"
for _ in $(seq 360); do # up to 3 hours: the first submissions of a new team can take that long
    if xcodebuild -exportNotarizedApp -archivePath "$archive" -exportPath "$OUT/github" >/dev/null 2>&1; then break; fi
    sleep 30
done
app=$OUT/github/TOTPass.app
xcrun stapler validate "$app"
spctl --assess --type execute --verbose "$app"
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app/Contents/Info.plist")
zip=$OUT/TOTPass-$version.zip
rm -f "$zip"
ditto -c -k --keepParent "$app" "$zip"
echo "Notarized: $zip  (attach it to a GitHub release v$version)"
