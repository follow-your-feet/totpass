# TOTPass

A small macOS menu bar app for time-based one-time passwords (TOTP), plus a browser
extension for Chrome and Firefox that fills the code into the field you clicked.

- Click the key icon: a bubble shows all codes, grouped by category in a multi-column grid. Click a code to copy it.
- Right-click the icon: add tokens, edit and sort them (drag and drop), change settings.
- A progress bar shows the 30-second window and turns red for the last 5 seconds.
- Import from an "OTP Manager" JSON export.
- Secrets are stored in the macOS keychain, never in a file.

Requires macOS 13 or later. The interface is in German.

## Build

```bash
./build.sh install
```

This builds `build/TOTPass.app`, signs it, runs the self-test and copies the app to `/Applications`.
Signing uses the first "Apple Development" or "Developer ID Application" identity in your keychain,
or an ad-hoc signature if there is none (macOS then asks for keychain access again after every rebuild).
Set `IDENTITY=<sha1>` to choose one.

### iCloud Keychain sync (optional)

Built through the Xcode project, the app carries the `keychain-access-groups` entitlement and
stores tokens in the iCloud-synced keychain instead of the local one:

```bash
xcodebuild -project TOTPass.xcodeproj -scheme TOTPass -configuration Release \
  -destination 'platform=macOS,arch=arm64' -allowProvisioningUpdates \
  DEVELOPMENT_TEAM=<your team id> build
```

This needs a provisioning profile. With a free personal team the profile expires after 7 days.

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
- macOS only.

## Self-test

```bash
build/TOTPass.app/Contents/MacOS/TOTPass --selftest
```

Checks the RFC 6238 test vectors, URL matching, keychain round trip, sorting and import.

## License

MIT, see [LICENSE](LICENSE).
