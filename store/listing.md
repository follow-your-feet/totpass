# Store listing texts (draft)

Used for addons.mozilla.org and the Chrome Web Store. Status: draft, not yet approved.

## Name

TOTPass

## Summary (short description, max. 132 characters for Chrome)

**EN:** Fills one-time codes from the TOTPass macOS menu bar app into the field you clicked. Requires the TOTPass app.

**DE:** Füllt Einmalcodes aus der macOS-Menüleisten-App TOTPass ins angeklickte Feld. Benötigt die TOTPass-App.

## Description

**EN:**

TOTPass fills two-factor codes (TOTP) into login forms, so you don't have to switch to another app and copy them.

How it works
- Click into the code field of a login page.
- Choose "OTP ausfüllen (TOTPass)" from the context menu, click the toolbar icon, or press Alt+Shift+O.
- The current code is filled in. If you have several accounts for the site, you pick one.

Requirements
- This add-on needs the free, open-source TOTPass app for macOS. It does nothing on its own. Get the app at https://github.com/follow-your-feet/totpass
- In the app, give a token the address of its website (for example paypal.com). Only tokens with a matching address are offered on a page.

Privacy and security
- Your secrets stay in the macOS keychain inside the app. The add-on never sees them, only the six-digit code you asked for.
- The add-on talks to the app on your own computer through the browser's native messaging. No network connection, no server, no account.
- A code is only handed out when the page's address matches the address stored for that token, so a look-alike phishing domain gets nothing.
- No data is collected. The add-on only acts when you trigger it.

The source code is public under the MIT license. Menu texts are currently in German.

**DE:**

TOTPass füllt Zwei-Faktor-Codes (TOTP) direkt in Anmeldeformulare, ohne Umweg über eine andere App und die Zwischenablage.

So geht's
- Auf der Anmeldeseite ins Code-Feld klicken.
- Im Kontextmenü „OTP ausfüllen (TOTPass)" wählen, auf das Symbol in der Symbolleiste klicken oder Alt+Umschalt+O drücken.
- Der aktuelle Code wird eingetragen. Bei mehreren Konten für die Seite wählst du eines aus.

Voraussetzungen
- Dieses Add-on braucht die kostenlose Open-Source-App TOTPass für macOS. Allein tut es nichts. Die App gibt es unter https://github.com/follow-your-feet/totpass
- In der App beim Token die Adresse der Website eintragen (zum Beispiel paypal.com). Auf einer Seite werden nur Tokens mit passender Adresse angeboten.

Datenschutz und Sicherheit
- Deine Secrets bleiben in der App im macOS-Schlüsselbund. Das Add-on sieht sie nie, nur den angeforderten sechsstelligen Code.
- Das Add-on spricht mit der App auf deinem eigenen Rechner über das Native Messaging des Browsers. Keine Netzwerkverbindung, kein Server, kein Konto.
- Ein Code wird nur herausgegeben, wenn die Adresse der Seite zur beim Token hinterlegten Adresse passt. Eine täuschend ähnliche Phishing-Domain bekommt nichts.
- Es werden keine Daten gesammelt. Das Add-on wird nur aktiv, wenn du es auslöst.

Der Quellcode ist öffentlich unter der MIT-Lizenz.

## Other fields

- Category: Privacy & Security (Firefox) / Productivity → Tools (Chrome)
- License: MIT
- Homepage / support site: https://github.com/follow-your-feet/totpass
- Support: https://github.com/follow-your-feet/totpass/issues
- Privacy policy: none needed, no data is collected (Chrome asks for a URL only if data is handled)
- Firefox for Android: no (the companion app is macOS only)

## Notes for reviewers (Firefox and Chrome)

This add-on is the browser half of TOTPass, an open-source macOS menu bar app for TOTP codes.
It needs the app to do anything; without it, triggering the add-on only shows a notice that the app cannot be reached.

Source code of app and add-on: https://github.com/follow-your-feet/totpass (no build step for the add-on; the uploaded files are the files in `extension/`, minus the development-only `key` entry in the manifest).

To test:
1. On macOS 13 or later, clone the repository and run `./build.sh install`. The app starts and registers itself as native messaging host `com.totpass.host`.
2. Right-click the key icon in the menu bar → "Neuer Eintrag …". Enter any Base32 secret (for example `GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ`) and a URL such as `example.com`.
3. Open a page on that domain with a text field, click into it, and choose "OTP ausfüllen (TOTPass)" from the context menu.

Permissions:
- `nativeMessaging`: ask the local TOTPass app for the code. This is the only communication channel.
- `contextMenus`: the "OTP ausfüllen" entry on editable fields.
- `activeTab` + `scripting`: after the user triggers the add-on, read the address of the current tab or frame and write the code into the focused field. No host permissions, no content scripts on page load.

No remote code, no analytics, no network requests.

## Chrome Web Store: privacy practices tab

- Single purpose: Fill a time-based one-time code from the user's local TOTPass app into the login field the user selected.
- nativeMessaging justification: The codes are generated by the TOTPass app on the user's computer; native messaging is the only way to request one. The extension sends the page address and receives the matching code(s).
- contextMenus justification: Adds the "OTP ausfüllen (TOTPass)" entry to the context menu of editable fields, which is how the user triggers filling.
- activeTab justification: Only after the user triggers the extension, it needs the current tab's address (to ask for the right code) and access to that tab to fill the field.
- scripting justification: Injects a small function into the active tab, after a user action, that writes the code into the focused input field and shows an account picker if several accounts match.
- Remote code: No.
- Data usage: no user data collected or transmitted off the device. (The page address is passed only to the local app.)
