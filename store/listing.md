# Store listing texts (draft)

Used for addons.mozilla.org and the Chrome Web Store. Texts for version 1.1 (icon inside the code field).

## Name

TOTPass

## Summary (short description, max. 132 characters for Chrome)

**EN:** Fills your one-time codes from the TOTPass app for macOS into login forms with a single click.

**DE:** Trägt deine Einmalcodes aus der TOTPass-App für macOS mit einem Klick ins Anmeldeformular ein.

## Description

**EN:**

You know the drill: a site asks for your six-digit code, you dig out the authenticator, find the right entry, type or copy the code, hurry back before it expires. TOTPass skips all of that. Your codes live in the TOTPass app in your Mac's menu bar, and this add-on puts the right one into the login form for you.

How you use it
- When a site asks for a code and you have a token for it, a small TOTPass icon shows up at the right end of the field. Click it, done.
- Prefer the keyboard? Click into the field and press Alt+Shift+O. The toolbar button and the right-click menu ("Fill in code (TOTPass)") do the same.
- Got several accounts on the same site? A little list drops down under the field and you pick the one you want.

What you need
- The TOTPass app for macOS. It's free and open source, and the add-on can't do anything without it: https://github.com/follow-your-feet/totpass
- In the app, tell each token which website it belongs to (paypal.com, for example). The add-on only ever offers tokens that match the page you're on.

What happens to your data
- Your secrets never leave the app. They sit in the macOS keychain, and the add-on only ever gets the six-digit code you asked for.
- Add-on and app talk to each other on your own Mac, through the browser's native messaging. There's no server, no account and no network connection involved.
- A code is only handed over if the page's address matches the one you stored for that token. A look-alike phishing site gets nothing.
- To show the icon, the add-on checks the pages you open for code fields and asks the app whether there's a token for that address – yes or no, nothing more. The code itself is only fetched when you click.
- The first time the add-on wants a code, your Mac asks you to approve it. In the app you can see which browsers are connected and disconnect them again. If you've locked TOTPass, every fill needs Touch ID or your password.
- Nothing is collected and nothing is sent anywhere.

The source code is public under the MIT license. App and add-on speak English and German.

**DE:**

Kennst du: Die Seite will den sechsstelligen Code, du kramst die Authenticator-App raus, suchst den richtigen Eintrag, tippst oder kopierst den Code und beeilst dich, bevor er abläuft. TOTPass spart dir das. Deine Codes liegen in der TOTPass-App in der Menüleiste deines Macs, und dieses Add-on trägt den passenden direkt ins Anmeldeformular ein.

So benutzt du es
- Fragt eine Seite nach dem Code und du hast ein Token dafür, erscheint rechts im Feld ein kleines TOTPass-Symbol. Draufklicken, fertig.
- Lieber per Tastatur? Ins Feld klicken und Alt+Umschalt+O drücken. Das Symbol in der Symbolleiste und das Kontextmenü („Code eintragen (TOTPass)“) tun dasselbe.
- Mehrere Accounts auf derselben Seite? Dann klappt unter dem Feld eine kleine Liste auf und du suchst dir den richtigen aus.

Was du brauchst
- Die TOTPass-App für macOS. Sie ist kostenlos und Open Source, und ohne sie kann das Add-on nichts: https://github.com/follow-your-feet/totpass
- Trag in der App bei jedem Token ein, zu welcher Website es gehört (zum Beispiel paypal.com). Das Add-on bietet dir immer nur Tokens an, die zur aktuellen Seite passen.

Was mit deinen Daten passiert
- Deine Secrets verlassen die App nie. Sie liegen im macOS-Schlüsselbund, und das Add-on bekommt immer nur den sechsstelligen Code, den du gerade brauchst.
- Add-on und App reden auf deinem eigenen Mac miteinander, über das Native Messaging des Browsers. Kein Server, kein Konto, keine Netzwerkverbindung.
- Einen Code gibt es nur, wenn die Adresse der Seite zu der passt, die du beim Token hinterlegt hast. Eine täuschend echte Phishing-Seite geht leer aus.
- Für das Symbol schaut das Add-on auf geöffneten Seiten nach Code-Feldern und fragt die App, ob es für die Adresse ein Token gibt – ja oder nein, mehr nicht. Der Code selbst wird erst beim Klick geholt.
- Will das Add-on zum ersten Mal einen Code, fragt dein Mac, ob du das erlaubst. In der App siehst du, welche Browser verbunden sind, und kannst sie wieder trennen. Hast du TOTPass gesperrt, braucht jedes Ausfüllen Touch ID oder dein Passwort.
- Es wird nichts gesammelt und nichts irgendwohin geschickt.

Der Quellcode ist öffentlich unter der MIT-Lizenz. App und Add-on gibt es auf Deutsch und Englisch.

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
   The app's interface follows the system language (English or German).
3. Open a page on that domain with a text field, click into it, and choose "Fill in code (TOTPass)" from the context menu.
   A field that looks like a code field (for example `<input name="otp">`) also shows the TOTPass icon at its right end; clicking it fills the code.

Permissions:
- `nativeMessaging`: ask the local TOTPass app for the code. This is the only communication channel.
- `contextMenus`: the "OTP ausfüllen" entry on editable fields.
- `activeTab` + `scripting`: after the user triggers the add-on from toolbar, context menu or shortcut, read the address of the current tab or frame and write the code into the focused field.
- Content script on `http://*/*` and `https://*/*` (`content.js`): finds inputs that look like one-time-code fields (by `autocomplete="one-time-code"`, name, id, placeholder, label). Only if one exists, it asks the background page whether the local app has a token for the frame's address (answer: yes/no) and then draws the icon as the field's background image. A trusted click on the icon requests the code. The script reads nothing else from the page and sends nothing anywhere.
- `web_accessible_resources`: the one icon file used as that background image.

The first time the add-on asks for a code, macOS shows a Touch ID / password dialog to approve the add-on for that browser (alternatively: app settings → Security → "Allow"). Until then the field icon does not appear.

No remote code, no analytics, no network requests.

## Chrome Web Store: privacy practices tab

- Single purpose: Fill a time-based one-time code from the user's local TOTPass app into the login field the user selected.
- nativeMessaging justification: The codes are generated by the TOTPass app on the user's computer; native messaging is the only way to request one. The extension sends the page address and receives the matching code(s).
- contextMenus justification: Adds the "Fill in code (TOTPass)" entry to the context menu of editable fields, which is how the user triggers filling.
- activeTab justification: Only after the user triggers the extension, it needs the current tab's address (to ask for the right code) and access to that tab to fill the field.
- scripting justification: Injects a small function into the active tab, after a user action, that writes the code into the focused input field and shows an account picker if several accounts match.
- Host permission / content script justification: The extension shows a fill icon inside one-time-code fields so the user can fill the code with one click. Code fields can be on any site, so the content script must run on all http/https pages. It only inspects input fields' attributes to find code fields, and the page address is passed only to the local TOTPass app.
- Remote code: No.
- Data usage: no user data collected or transmitted off the device. (The page address is passed only to the local app.)
