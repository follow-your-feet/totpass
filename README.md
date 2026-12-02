# TOTPass

A small macOS menu bar app for time-based one-time passwords (TOTP), plus a browser
extension for Chrome and Firefox that fills the code into the field you clicked,
and an iPhone app that shows the same tokens through iCloud Keychain.

- Click the key icon: a bubble shows all codes, grouped by category in a multi-column grid. Click a code to copy it.
- Right-click the icon: add tokens, edit and sort them (drag and drop), change settings.
- A progress bar shows the 30-second window and turns red for the last 5 seconds.
- Import from an "OTP Manager" JSON export.
- Secrets are stored in the macOS keychain, never in a file.

Requires macOS 13 or later; the iPhone app requires iOS 17 or later. The interface is in German.

## Layout

- `Sources/Shared/` – TOTP, the token model, keychain storage and the store; compiled into both apps.
- `Sources/TOTPass/` – the macOS app (AppKit status item, SwiftUI views, native messaging host).
- `Sources/TOTPassiOS/` – the iPhone app (SwiftUI).
- `TOTPass.xcodeproj` – targets `TOTPass` (macOS) and `TOTPassiOS`. `Package.swift` builds the macOS app only.

## Build

```bash
./build.sh install
```

This builds `build/TOTPass.app`, signs it, runs the self-test and copies the app to `/Applications`.
Signing uses the first "Apple Development" or "Developer ID Application" identity in your keychain,
or an ad-hoc signature if there is none (macOS then asks for keychain access again after every rebuild).
Set `IDENTITY=<sha1>` to choose one.

### iCloud Keychain sync (optional)

Built through the Xcode project, the Mac app carries the `keychain-access-groups` entitlement and
stores tokens in the iCloud-synced keychain instead of the local one:

```bash
xcodebuild -project TOTPass.xcodeproj -scheme TOTPass -configuration Release \
  -destination 'platform=macOS,arch=arm64' -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM=<your team id> build
```

This needs a provisioning profile. With a free personal team the profile expires after 7 days.
On its first start the synced build moves the tokens over from the local keychain.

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
2. Open `TOTPass.xcodeproj` in Xcode, select the target `TOTPassiOS` → Signing & Capabilities and choose your team.
   It must be the **same team** the Mac app was built with. Do not commit the team id Xcode writes into the project.
3. Choose the scheme `TOTPassiOS` and your iPhone as destination, then Run.
4. With a free personal team: on the phone, Settings → General → VPN & Device Management → trust your developer certificate.
   The app stops starting after 7 days; run it from Xcode again. The tokens stay.

Or on the command line, with the phone connected:

```bash
xcodebuild -project TOTPass.xcodeproj -scheme TOTPassiOS -configuration Release \
  -destination 'generic/platform=iOS' -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM=<your team id> build
```

### How the sync works

Both apps read and write one generic-password item (service `com.totpass.app`, account `tokens`,
`kSecAttrSynchronizable`) in the keychain access group `<team id>.com.totpass.app`. Both targets sign with the
same `TOTPass.entitlements`, which lists exactly this group, so there is one place to change it.
iCloud Keychain carries the item between devices; nothing else leaves them. For this to work

- both devices use the same Apple Account with iCloud Keychain ("Passwords & Keychain") turned on, and
- both apps are signed by the same team (the team id is part of the group name).

The apps reload the item when they come to the front (Mac: when the bubble or the window opens).
iCloud Keychain usually needs a few seconds up to a few minutes.

Limits of this first version:

- The whole token list is one item, so the last writer wins. Do not edit on both devices at the same moment.
- On a new device, wait until the tokens have arrived before adding one there. A token added to the still
  empty list creates a second item, and iCloud Keychain then keeps only one of the two lists.

### Changing the team

The team id is part of the access group, so a build signed by another team (for example after moving from a
free personal team to a paid account) cannot see the tokens of the old one. Move them once, on the Mac:

1. With the Mac app still built by the **old** team, quit it and run
   `TOTPass.app/Contents/MacOS/TOTPass --move-to-local`.
   This copies the tokens to the local login keychain, checks the copy and then deletes the synced item
   (it also disappears from the iPhone). Do not start the old build again afterwards, it would move them back.
2. Build the Mac app with the **new** team and start it. It finds the local tokens and moves them into the
   new team's synced group. macOS may ask once for permission to read the old keychain item.
3. Delete the old app from the iPhone and install the build signed by the new team. The tokens arrive through iCloud.

If Xcode reports that the bundle identifier `com.totpass.app` is not available to the new team, add
`PRODUCT_BUNDLE_IDENTIFIER=<another id>` to both builds. The access group name does not depend on it.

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
- macOS and iPhone only. The iPhone app cannot sort or import yet, and it has no browser extension.

## Self-test

```bash
build/TOTPass.app/Contents/MacOS/TOTPass --selftest
```

Checks the RFC 6238 test vectors, URL matching, keychain round trip, sorting and import.
Run from the Xcode build it also checks the move from the synced to the local keychain.

## License

MIT, see [LICENSE](LICENSE).
