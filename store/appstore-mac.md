# Mac App Store texts (macOS app)

Name and subtitle are shared with the iPhone app (App Information, see `appstore.md`). Everything below is
per platform. Other languages: `store/i18n/<code>.md`, section "Mac App Store". The Mac App Store build has
no donation link (`APP_STORE` flag) and runs sandboxed (`TOTPass-AppStore.entitlements`).

## Promotional text (170)

**EN:** Your two-factor codes one click away in the menu bar. The free add-on for Chrome and Firefox fills them into login forms, and iCloud Keychain brings them to your iPhone.

**DE:** Deine Zwei-Faktor-Codes einen Klick entfernt in der Menüleiste. Das kostenlose Add-on für Chrome und Firefox trägt sie ein, iCloud bringt sie aufs iPhone.

## Description

**EN:**

TOTPass keeps the six-digit codes you need for two-factor login right in your menu bar. Click the key, click the code, paste it. That's it.

What it does
- Click the key icon in the menu bar: a bubble shows all your codes at a glance, grouped into categories like Work or Personal. A bar shows how long the current codes are still valid.
- Click a code to copy it. TOTPass asks clipboard managers not to keep it in their history.
- Add tokens by hand or from a QR code image, sort tokens and categories by drag and drop.
- Set a global keyboard shortcut and the bubble opens wherever you are.
- Bring your tokens along: TOTPass imports its own backups, the JSON export of OTP Manager and pictures of QR codes, including Google Authenticator's export codes.

Fills in the code for you
- The free TOTPass add-on for Chrome and Firefox puts a small icon into the code field of a login form. One click and the right code is in.
- A code only goes to the page whose address you saved for that token. A look-alike phishing site gets nothing.

Works with your iPhone
- Your tokens sync through iCloud Keychain with the TOTPass app for iPhone.

Your data stays yours
- Secrets are stored in the keychain and nowhere else. No account, no server, no tracking, no ads.
- Lock TOTPass with Touch ID or your password, for showing the codes and for exports.

TOTPass is free and open source under the MIT license and speaks English, German, French, Spanish, Italian, Portuguese, Dutch, Polish, Turkish, Russian and Ukrainian.

**DE:**

TOTPass hält die sechsstelligen Codes für die Zwei-Faktor-Anmeldung direkt in deiner Menüleiste bereit. Schlüssel anklicken, Code anklicken, einfügen. Fertig.

Was die App kann
- Ein Klick auf das Schlüsselsymbol in der Menüleiste: Eine Blase zeigt alle Codes auf einen Blick, sortiert in Kategorien wie Arbeit oder Privat. Ein Balken zeigt, wie lange die aktuellen Codes noch gelten.
- Ein Klick auf den Code kopiert ihn. TOTPass bittet Zwischenablage-Manager, ihn nicht in ihren Verlauf zu übernehmen.
- Tokens trägst du von Hand ein oder liest sie aus einem Bild mit QR-Code, Tokens und Kategorien sortierst du per Drag-and-drop.
- Mit einem globalen Tastenkürzel öffnet sich die Blase, egal wo du gerade bist.
- Umziehen leicht gemacht: TOTPass importiert eigene Backups, den JSON-Export von OTP Manager und Bilder mit QR-Codes, auch die Export-Codes aus Google Authenticator.

Trägt den Code für dich ein
- Das kostenlose TOTPass-Add-on für Chrome und Firefox setzt ein kleines Symbol ins Code-Feld des Anmeldeformulars. Ein Klick, und der richtige Code steht drin.
- Ein Code geht nur an die Seite, deren Adresse du beim Token hinterlegt hast. Eine nachgemachte Phishing-Seite geht leer aus.

Zusammen mit deinem iPhone
- Deine Tokens synchronisieren sich über den iCloud-Schlüsselbund mit der TOTPass-App fürs iPhone.

Deine Daten bleiben bei dir
- Die Secrets liegen im Schlüsselbund und sonst nirgends. Kein Konto, kein Server, kein Tracking, keine Werbung.
- Sperr TOTPass mit Touch ID oder deinem Passwort, fürs Anzeigen der Codes und vor jedem Export.

TOTPass ist kostenlos und Open Source unter der MIT-Lizenz und spricht Deutsch, Englisch, Französisch, Spanisch, Italienisch, Portugiesisch, Niederländisch, Polnisch, Türkisch, Russisch und Ukrainisch.

## Keywords (100, comma-separated, no spaces)

**EN:** 2fa,authenticator,otp,totp,two-factor,one-time,code,mfa,security,login,menu bar,autofill,browser

**DE:** 2fa,authenticator,otp,totp,zwei-faktor,einmalcode,code,mfa,sicherheit,anmeldung,menüleiste,browser

## URLs

Same as the iPhone app (`appstore.md`): support and marketing URL = TOTPass page, privacy policy per language.

## Notes for App Review

TOTPass is a two-factor authenticator (TOTP, RFC 6238) in the menu bar. It works without any account or server. To try it: click the key icon in the menu bar, right-click it and choose "New entry …", enter Issuer "Test", Account "review@example.com", Secret "JBSWY3DPEHPK3PXP"; the code appears in the bubble and changes every 30 seconds, a click copies it.

Browser add-on (optional): the app registers itself as a native messaging host so the TOTPass add-on for Chrome and Firefox can ask it for a code. That is the only reason for the temporary exception entitlement: it writes one manifest file into ~/Library/Application Support/Google/Chrome/NativeMessagingHosts/ and ~/Library/Application Support/Mozilla/NativeMessagingHosts/, nothing else in the browsers' folders. The app works fully without the add-on. Sync with the iPhone app uses the user's iCloud Keychain.
