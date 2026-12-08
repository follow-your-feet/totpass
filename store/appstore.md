# App Store texts (iPhone app)

Primary language English (U.S.), plus German; other languages in `store/i18n/`. Screenshots: `store/ios/6.3/` (1206×2622, the size App Store Connect asks for).

## Name (30)

TOTPass

## Subtitle (30)

**EN:** Two-factor codes, no fuss
**DE:** 2FA-Codes ohne Umwege

## Promotional text (170)

**EN:** Your one-time codes for two-factor login, sorted and searchable. Synced with the TOTPass app on your Mac, which fills them into your browser for you.

**DE:** Deine Einmalcodes für die Zwei-Faktor-Anmeldung, sortiert und durchsuchbar. Synchron mit der TOTPass-App auf deinem Mac, die sie dir im Browser einträgt.

## Description

**EN:**

TOTPass keeps the six-digit codes you need for two-factor login. Open the app, tap the code, paste it. That's it.

What it does
- Shows all your codes at a glance, grouped into categories like Work or Personal. A bar at the top shows how long the current codes are still valid.
- Tap a code to copy it. It stays on this iPhone and leaves the clipboard again after a minute.
- Search at the bottom: type a few letters of the service, the account or the category. Several words narrow it down, so "pay com" finds your PayPal account with the .com address.
- Add a token by scanning its QR code right from the search bar, or type it in by hand.
- Bring your tokens along: TOTPass imports its own backups, the JSON export of OTP Manager and pictures of QR codes, including Google Authenticator's export codes.

Works with your Mac
- Your tokens sync through iCloud Keychain with the TOTPass app for macOS. On the Mac, TOTPass lives in the menu bar, and its add-on for Chrome and Firefox fills the right code into the login form with one click.
- The Mac app is free as well: https://www.follow-your-feet.com/en/totpass

Your data stays yours
- Secrets are stored in the iOS keychain and nowhere else. No account, no server, no tracking, no ads.
- Lock TOTPass with Face ID, Touch ID or your passcode, for opening the app and for exports.

TOTPass is free and open source under the MIT license and speaks English, German, French, Spanish, Italian, Portuguese, Dutch, Polish, Turkish, Russian and Ukrainian. Light, dark or follow the system, as you like.

**DE:**

TOTPass verwahrt die sechsstelligen Codes, die du für die Zwei-Faktor-Anmeldung brauchst. App öffnen, Code antippen, einfügen. Fertig.

Was die App kann
- Zeigt alle Codes auf einen Blick, sortiert in Kategorien wie Arbeit oder Privat. Ein Balken oben zeigt, wie lange die aktuellen Codes noch gelten.
- Ein Tipp auf den Code kopiert ihn. Er bleibt auf diesem iPhone und verschwindet nach einer Minute wieder aus der Zwischenablage.
- Suche unten: ein paar Buchstaben vom Dienst, vom Account oder von der Kategorie reichen. Mehrere Wörter grenzen weiter ein, „pay com“ findet also dein PayPal-Konto mit der .com-Adresse.
- Neue Tokens scannst du per QR-Code direkt neben der Suche ein oder tippst sie von Hand ein.
- Umziehen leicht gemacht: TOTPass importiert eigene Backups, den JSON-Export von OTP Manager und Bilder mit QR-Codes, auch die Export-Codes aus Google Authenticator.

Zusammen mit deinem Mac
- Deine Tokens synchronisieren sich über den iCloud-Schlüsselbund mit der TOTPass-App für macOS. Dort sitzt TOTPass in der Menüleiste, und das Add-on für Chrome und Firefox trägt den passenden Code mit einem Klick ins Anmeldeformular ein.
- Die Mac-App ist ebenfalls kostenlos: https://www.follow-your-feet.com/totpass

Deine Daten bleiben bei dir
- Die Secrets liegen im iOS-Schlüsselbund und sonst nirgends. Kein Konto, kein Server, kein Tracking, keine Werbung.
- Sperr TOTPass mit Face ID, Touch ID oder deinem Gerätecode, beim Öffnen und vor jedem Export.

TOTPass ist kostenlos und Open Source unter der MIT-Lizenz und spricht Deutsch, Englisch, Französisch, Spanisch, Italienisch, Portugiesisch, Niederländisch, Polnisch, Türkisch, Russisch und Ukrainisch. Hell, dunkel oder wie das System, ganz wie du magst.

## Keywords (100, comma-separated, no spaces)

**EN:** 2fa,authenticator,otp,totp,two-factor,one-time,code,mfa,security,login,token,2-step,verification

**DE:** 2fa,authenticator,otp,totp,zwei-faktor,einmalcode,code,mfa,sicherheit,anmeldung,token,bestätigung

## URLs

| | EN | DE |
|---|---|---|
| Support URL | https://www.follow-your-feet.com/en/totpass | https://www.follow-your-feet.com/totpass |
| Marketing URL | https://www.follow-your-feet.com/en/totpass | https://www.follow-your-feet.com/totpass |
| Privacy policy | https://www.follow-your-feet.com/en/totpass/privacy | https://www.follow-your-feet.com/totpass/privacy |

## Other fields

- Category: Utilities (secondary: Productivity)
- Price: free, all countries
- Copyright: 2026 Follow Your Feet OÜ
- Age rating: no objectionable content → 4+
- App privacy: "Data Not Collected"
- Export compliance: `ITSAppUsesNonExemptEncryption = NO` is set in the build (only Apple's own keychain/HMAC, no custom encryption)

## Notes for App Review

TOTPass is a two-factor authenticator (TOTP, RFC 6238). It works without any account or server. To try it: tap + and enter Issuer "Test", Account "review@example.com", Secret "JBSWY3DPEHPK3PXP"; the code appears and changes every 30 seconds, a tap copies it. The QR button next to the search field scans otpauth:// QR codes with the camera. Sync with the Mac app uses the user's iCloud Keychain; the Mac app and browser add-on are optional and not required to use the iPhone app.
