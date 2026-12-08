# Testi per gli store – Italiano (it)

## App Store (iPhone)

### Subtitle (max. 30) (30)

Codici 2FA senza complicazioni

### Promotional text (max. 170) (161)

I tuoi codici monouso per l'accesso a due fattori, in ordine e facili da trovare. In sincronia con TOTPass sul Mac, che te li inserisce direttamente nel browser.

### Description (max. 4000) (1650)

TOTPass custodisce i codici a sei cifre che ti servono per l'accesso a due fattori. Apri l'app, tocca il codice, incollalo. Tutto qui.

Cosa fa
- Ti mostra tutti i codici a colpo d'occhio, divisi in categorie come Lavoro o Personale. Una barra in alto indica per quanto tempo valgono ancora i codici attuali.
- Tocca un codice per copiarlo. Resta su questo iPhone e dopo un minuto sparisce dagli appunti.
- Cerca dal basso: bastano poche lettere del servizio, dell'account o della categoria. Con più parole restringi la ricerca, quindi "pay com" trova il tuo account PayPal con l'indirizzo .com.
- Aggiungi un token scansionando il suo codice QR direttamente dalla barra di ricerca, oppure inseriscilo a mano.
- Porta con te i tuoi token: TOTPass importa i propri backup, l'esportazione JSON di OTP Manager e le immagini dei codici QR, compresi i codici di esportazione di Google Authenticator.

Insieme al tuo Mac
- I tuoi token si sincronizzano tramite il Portachiavi iCloud con l'app TOTPass per macOS. Sul Mac, TOTPass sta nella barra dei menu e la sua estensione per Chrome e Firefox inserisce il codice giusto nel modulo di accesso con un clic.
- Anche l'app per Mac è gratuita: https://www.follow-your-feet.com/en/totpass

I tuoi dati restano tuoi
- Le chiavi segrete sono salvate nel portachiavi di iOS e da nessun'altra parte. Niente account, niente server, niente tracciamento, niente pubblicità.
- Blocca TOTPass con Face ID, Touch ID o il codice del dispositivo, all'apertura dell'app e prima di ogni esportazione.

TOTPass è gratuito e open source con licenza MIT, e parla anche italiano. Tema chiaro, scuro o come il sistema: scegli tu.

### Keywords (max. 100, comma-separated, no spaces after commas) (98)

authenticator,autenticatore,otp,totp,mfa,due fattori,autenticazione,verifica,sicurezza,token,login

## Browser add-on

### Summary (max. 132) (88)

Inserisce con un clic i codici monouso dell'app TOTPass per macOS nei moduli di accesso.

### Description

La conosci bene: il sito ti chiede il codice a sei cifre, tu tiri fuori l'app di autenticazione, cerchi la voce giusta, digiti o copi il codice e torni di corsa prima che scada. Con TOTPass tutto questo non serve più. I tuoi codici stanno nell'app TOTPass, nella barra dei menu del Mac, e questa estensione inserisce quello giusto nel modulo di accesso al posto tuo.

Come si usa
- Quando un sito ti chiede un codice e hai un token per quel sito, all'estremità destra del campo compare una piccola icona di TOTPass. Un clic e hai fatto.
- Preferisci la tastiera? Fai clic nel campo e premi Alt+Maiusc+O. Il pulsante nella barra degli strumenti e il menu contestuale ("Inserisci codice (TOTPass)") fanno la stessa cosa.
- Hai più account sullo stesso sito? Sotto il campo si apre un piccolo elenco e scegli quello che ti serve.

Cosa ti serve
- L'app TOTPass per macOS. È gratuita e open source, e senza di lei l'estensione non può fare nulla: https://github.com/follow-your-feet/totpass
- Nell'app, indica per ogni token a quale sito web appartiene (ad esempio paypal.com). L'estensione ti propone sempre e solo i token che corrispondono alla pagina in cui ti trovi.

Che fine fanno i tuoi dati
- Le tue chiavi segrete non lasciano mai l'app. Restano nel portachiavi di macOS, e l'estensione riceve soltanto il codice a sei cifre che hai chiesto.
- Estensione e app si parlano sul tuo Mac, tramite il native messaging del browser. Nessun server, nessun account, nessuna connessione di rete.
- Un codice viene consegnato solo se l'indirizzo della pagina corrisponde a quello che hai salvato per quel token. Un sito di phishing che imita l'originale resta a mani vuote.
- Per mostrare l'icona, l'estensione cerca i campi per i codici nelle pagine che apri e chiede all'app se esiste un token per quell'indirizzo: sì o no, nient'altro. Il codice vero e proprio viene recuperato solo quando fai clic.
- La prima volta che l'estensione vuole un codice, il Mac ti chiede di autorizzarla. Nell'app vedi quali browser sono collegati e puoi disconnetterli quando vuoi. Se hai bloccato TOTPass, ogni inserimento richiede Touch ID o la tua password.
- Non viene raccolto nulla e non viene inviato nulla da nessuna parte.

Il codice sorgente è pubblico con licenza MIT. App ed estensione parlano anche italiano.
