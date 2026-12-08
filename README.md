# TOTPass

A small macOS menu bar app for time-based one-time passwords (TOTP), plus a browser
extension for Chrome and Firefox that fills the code into the field you clicked,
and an iPhone app that shows the same tokens through iCloud Keychain.

- Click the key icon: a bubble shows all codes, grouped by category in a multi-column grid. Click a code to copy it.
- Right-click the icon: add tokens, edit and sort them (drag and drop), change settings.
- A progress bar shows the 30-second window and turns red for the last 5 seconds.
- Import and export: TOTPass's own backup (JSON, optionally encrypted with a password), "OTP Manager" JSON,
  QR code images (`otpauth://`) and Google Authenticator transfer QR codes.
- Optional lock with Touch ID / Face ID or the device password, for showing the codes and for exporting.
- Optional global shortcut that opens the bubble.
- Secrets are stored in the keychain, never in a file: locally, or in iCloud Keychain to share them with the iPhone app.

Requires macOS 13 or later; the iPhone app requires iOS 17 or later. The interface is in English and German.

## Download

- **Mac:** signed and notarized app on the [releases page](https://github.com/follow-your-feet/totpass/releases).
  Unzip, move `TOTPass.app` to Applications, open it.
- **Firefox:** [addons.mozilla.org/firefox/addon/totpass](https://addons.mozilla.org/firefox/addon/totpass/)
- **Chrome:** Chrome Web Store (coming soon)

Privacy policy: [follow-your-feet.com/totpass-privacy.html](https://www.follow-your-feet.com/totpass-privacy.html).
TOTPass collects no data.

## Release

`./release.sh github` builds the Mac app with Developer ID, has Apple notarize it and leaves
`build/release/TOTPass-<version>.zip` for a GitHub release. `./release.sh appstore` (Mac, sandboxed with
`TOTPass-AppStore.entitlements`) and `./release.sh ios` upload to App Store Connect. All three sign with the
team of Follow Your Feet OÜ through the Apple account signed in to Xcode.

## Layout

- `Sources/Shared/` – TOTP, the token model, keychain storage and the store; compiled into both apps.
- `Sources/TOTPass/` – the macOS app (AppKit status item, SwiftUI views, native messaging host).
- `Sources/TOTPassiOS/` – the iPhone app (SwiftUI).
- `Resources/` – the app icon for both apps; `swift tools/make-icons.swift` draws it again.
- `TOTPass.xcodeproj` – targets `TOTPass` (macOS) and `TOTPassiOS`. `Package.swift` builds the macOS app only.

## Build

```bash
./build.sh install
```

This builds `build/TOTPass.app`, signs it, runs the self-test and copies the app to `/Applications`.
Signing uses the first "Apple Development" or "Developer ID Application" identity in your keychain,
or an ad-hoc signature if there is none (macOS then asks for keychain access again after every rebuild).
Set `IDENTITY=<sha1>` to choose one.

### iCloud Keychain (optional)

`./build.sh` produces an app that can only use the local login keychain. Built through the Xcode project,
the app carries the `keychain-access-groups` entitlement and Settings → iCloud lets you choose between the
local and the iCloud-synced keychain and move tokens from one to the other:

```bash
xcodebuild -project TOTPass.xcodeproj -scheme TOTPass -configuration Release \
  -destination 'platform=macOS,arch=arm64' -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM=<your team id> build
```

This needs a provisioning profile. With a free personal team the profile expires after 7 days.

**Bundle identifier.** The project uses `com.follow-your-feet.totpass`. Apple registers an identifier to the
first team that signs with it, and it is then not available to any other team. So if you build with a team
that is not the one the app will be released under (a free personal team, a fork), use your own identifier
and leave the real one alone: add `PRODUCT_BUNDLE_IDENTIFIER=<your id>` to the `xcodebuild` commands here,
for example `com.follow-your-feet.totpass.dev`. In the Xcode window, change the identifier **before** you
select a team, because Xcode registers it the moment a team is selected.

## iPhone app

The list shows the same categories and tokens as the Mac app. Tap a token to copy its code (the code stays
on the phone and leaves the clipboard after a minute). Swipe a token to the left to edit or delete it,
tap + to add one, pull down to reload.

Simulator:

```bash
xcodebuild -project TOTPass.xcodeproj -scheme TOTPassiOS -configuration Release \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

The simulator has its own keychain and no iCloud, so it never shows the tokens of your Mac.

On an iPhone:

1. Connect the iPhone by cable, unlock it and tap "Trust". Turn on Developer Mode
   (Settings → Privacy & Security → Developer Mode; the phone restarts).
2. Open `TOTPass.xcodeproj` in Xcode and select the target `TOTPassiOS` → Signing & Capabilities.
   With a team other than the release team, first change the bundle identifier (see "Bundle identifier" above),
   then choose the team. It must be the **same team** the Mac app was built with.
   Do not commit the team id or identifier Xcode writes into the project.
3. Choose the scheme `TOTPassiOS` and your iPhone as destination, then Run.
4. With a free personal team: on the phone, Settings → General → VPN & Device Management → trust your developer certificate.
   The app stops starting after 7 days; run it from Xcode again. The tokens stay.

Or on the command line, with the phone connected (add `PRODUCT_BUNDLE_IDENTIFIER=…` as described above;
`xcrun devicectl list devices` shows the device id):

```bash
xcodebuild -project TOTPass.xcodeproj -scheme TOTPassiOS -configuration Release \
  -destination 'generic/platform=iOS' -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  -derivedDataPath build/ios DEVELOPMENT_TEAM=<your team id> build
```

```bash
xcrun devicectl device install app --device <device id> build/ios/Build/Products/Release-iphoneos/TOTPass.app
```

### How the sync works

Both apps read and write one generic-password item (service `com.totpass.app`, account `tokens`,
`kSecAttrSynchronizable`) in the keychain access group `<team id>.com.follow-your-feet.totpass`. Both targets
sign with the same `TOTPass.entitlements`, which lists exactly this group, so there is one place to change it.
The group name does not depend on the bundle identifier. iCloud Keychain carries the item between devices;
nothing else leaves them. For this to work

- both devices use the same Apple Account with iCloud Keychain ("Passwords & Keychain") turned on,
- both apps are signed by the same team (the team id is part of the group name), and
- the Mac app is set to iCloud (Settings → iCloud) and the tokens have been moved there. The iPhone app always uses iCloud.

The apps reload the item when they come to the front (Mac: when the bubble or the window opens).
iCloud Keychain usually needs a few seconds up to a few minutes.

Limits of this first version:

- The whole token list is one item, so the last writer wins. Do not edit on both devices at the same moment.
- On a new device, wait until the tokens have arrived before adding one there. A token added to the still
  empty list creates a second item, and iCloud Keychain then keeps only one of the two lists.

### Changing the team

The team id is part of the access group, so a build signed by another team (for example after moving from a
free personal team to a paid account) cannot see the synced tokens of the old one. The local keychain of the
Mac does not depend on the team. Move the tokens through it, once:

1. In the Mac app still built by the **old** team: Settings → iCloud, move all tokens from iCloud to the local
   keychain and switch to "Lokal". They disappear from the iPhone.
2. Build the Mac app with the **new** team and start it. macOS may ask once for permission to read the keychain item.
   Switch to "iCloud" and move the tokens from the local keychain to iCloud.
3. Delete the old app from the iPhone and install the build signed by the new team. The tokens arrive through iCloud.

A TOTPass backup (Settings → Export) made before step 1 is a second way back.

## Import and export

Settings → Export writes one of these; Import recognises the format of the chosen files by itself.

| Format | Export | Import | Notes |
|---|---|---|---|
| TOTPass backup (JSON) | yes | yes | Keeps categories and notes. With a password: PBKDF2-HMAC-SHA256 (600,000 rounds) and AES-256-GCM. Without one: plain text. |
| OTP Manager (JSON) | yes | yes | Plain text. |
| QR code images, `otpauth://` | a folder, one PNG per token | yes | Plain text. Any authenticator app can scan them. |
| Google Authenticator transfer QR | a folder, one PNG per 10 tokens | yes | Plain text. |

Only SHA-1, 6 digits, 30 seconds can be imported; other tokens are listed as not supported.
Tokens that already exist (same secret and account) are skipped.

## Lock

Settings → Sicherheit. "TOTPass sperren" asks for Touch ID / Face ID or the device password before the bubble,
the window or (on the iPhone) the app opens; "Export sperren" asks before exporting. Changing either setting asks as well.

This guards what the app shows. It does not encrypt the keychain item, and the browser extension still
receives codes for matching pages without asking.

## Browser extension

The extension lives in `extension/` and works in Chrome and Firefox (Manifest V3).
Give a token a URL (for example `paypal.com`) in the app, then on that site click into the code field and
choose "OTP ausfüllen (TOTPass)" from the context menu, click the toolbar icon, or press Alt+Shift+O.

To load it unpacked: Chrome → `chrome://extensions` → Developer mode → "Load unpacked" → `extension/`.
Firefox → `about:debugging` → "This Firefox" → "Load Temporary Add-on" → `extension/manifest.json`.

### How it talks to the app

There is no network port and no socket. The browser starts the app binary as a
[native messaging](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging) host
and exchanges one JSON message over stdio. On launch the app registers itself as host `com.totpass.host`
for Chrome and Firefox in the user's `NativeMessagingHosts` folders.

The extension sends the URL of the frame that contains the field. The app answers only with codes of tokens
whose stored URL is on the same host or a parent domain of it, so a look-alike domain gets nothing.
The extension collects no data and makes no network requests.

## Limitations

- SHA-1, 6 digits, 30 seconds only (what nearly every site uses).
- macOS and iPhone only. The iPhone app cannot sort tokens yet, and it has no browser extension.

## Self-test

```bash
build/TOTPass.app/Contents/MacOS/TOTPass --selftest
```

Checks the RFC 6238 test vectors, URL matching, keychain round trip, sorting, moving tokens between keychains,
the backup encryption and every import and export format including QR code images.
Run from the Xcode build it also checks the synced keychain.

## License

MIT, see [LICENSE](LICENSE).
