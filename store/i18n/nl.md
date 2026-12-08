# TOTPass – Dutch (nl) store texts

## App Store (iPhone)

### Subtitle (22)

2FA-codes zonder gedoe

### Promotional text (158)

Je eenmalige codes voor inloggen in twee stappen, overzichtelijk en doorzoekbaar. Gesynchroniseerd met TOTPass op je Mac, die ze in de browser voor je invult.

### Description (1658)

TOTPass bewaart de zescijferige codes die je nodig hebt voor tweestapsverificatie. App openen, code aantikken, plakken. Klaar.

Wat de app doet
- Toont al je codes in één oogopslag, ingedeeld in categorieën zoals Werk of Privé. Een balk bovenaan laat zien hoelang de huidige codes nog geldig zijn.
- Tik op een code om hem te kopiëren. Hij blijft op deze iPhone en verdwijnt na een minuut weer van het klembord.
- Zoeken doe je onderaan: typ een paar letters van de dienst, het account of de categorie. Met meerdere woorden zoek je gerichter, dus “pay com” vindt je PayPal-account met het .com-adres.
- Een nieuwe token voeg je toe door de QR-code te scannen, direct vanuit de zoekbalk. Of je typt hem gewoon met de hand in.
- Neem je tokens zo mee: TOTPass importeert zijn eigen back-ups, de JSON-export van OTP Manager en afbeeldingen van QR-codes, ook de exportcodes van Google Authenticator.

Werkt samen met je Mac
- Je tokens synchroniseren via de iCloud-sleutelhanger met de TOTPass-app voor macOS. Op de Mac zit TOTPass in de menubalk, en de add-on voor Chrome en Firefox vult met één klik de juiste code in op het inlogformulier.
- De Mac-app is ook gratis: https://www.follow-your-feet.com/en/totpass

Jouw gegevens blijven van jou
- Je geheime sleutels staan in de iOS-sleutelhanger en nergens anders. Geen account, geen server, geen tracking, geen advertenties.
- Vergrendel TOTPass met Face ID, Touch ID of je toegangscode, bij het openen van de app en voor elke export.

TOTPass is gratis en open source onder de MIT-licentie, in het Nederlands, Engels en Duits. Licht, donker of gewoon zoals je systeem staat ingesteld: net wat jij fijn vindt.

### Keywords (95)

authenticator,otp,totp,tweestapsverificatie,tweefactor,inlogcode,mfa,beveiliging,token,inloggen

## Browser add-on

### Summary (87)

Vult je eenmalige codes uit de TOTPass-app voor macOS met één klik in bij het inloggen.

### Description

Je kent het wel: een site vraagt om je zescijferige code, jij pakt je authenticator-app erbij, zoekt het juiste item, typt of kopieert de code en haast je terug voordat hij verloopt. Met TOTPass hoeft dat allemaal niet meer. Je codes staan in de TOTPass-app in de menubalk van je Mac, en deze add-on vult de juiste code voor je in op het inlogformulier.

Zo gebruik je het
- Vraagt een site om een code en heb je daar een token voor, dan verschijnt rechts in het veld een klein TOTPass-symbool. Klik erop en klaar.
- Liever het toetsenbord? Klik in het veld en druk op Alt+Shift+O. De knop in de werkbalk en het contextmenu (“Vul code in (TOTPass)”) doen hetzelfde.
- Meerdere accounts op dezelfde site? Dan klapt er onder het veld een lijstje open en kies je zelf het juiste account.

Wat je nodig hebt
- De TOTPass-app voor macOS. Die is gratis en open source, en zonder de app kan de add-on niets: https://github.com/follow-your-feet/totpass
- Geef in de app bij elke token aan bij welke website hij hoort (bijvoorbeeld paypal.com). De add-on biedt je alleen tokens aan die passen bij de pagina waar je op dat moment bent.

Wat er met je gegevens gebeurt
- Je geheime sleutels verlaten de app nooit. Ze staan in de macOS-sleutelhanger, en de add-on krijgt alleen de zescijferige code waar je om vraagt.
- Add-on en app praten met elkaar op je eigen Mac, via native messaging van de browser. Er komt geen server, geen account en geen netwerkverbinding aan te pas.
- Een code wordt alleen doorgegeven als het adres van de pagina klopt met het adres dat je bij die token hebt opgeslagen. Een nagemaakte phishingsite krijgt dus niets.
- Om het symbool te tonen, kijkt de add-on op de pagina's die je opent of er codevelden zijn, en vraagt de app of er voor dat adres een token is – ja of nee, meer niet. De code zelf wordt pas opgehaald als je klikt.
- De eerste keer dat de add-on een code wil hebben, vraagt je Mac of je dat goedkeurt. In de app zie je welke browsers verbonden zijn en kun je ze weer ontkoppelen. Heb je TOTPass vergrendeld, dan vraagt elke keer invullen om Touch ID of je wachtwoord.
- Er wordt niets verzameld en nergens naartoe gestuurd.

De broncode is openbaar onder de MIT-licentie. App en add-on zijn er in het Nederlands, Engels en Duits.
