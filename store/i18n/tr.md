# Turkish store texts (tr)

## App Store (iPhone)

### Subtitle (27)

2FA kodları, hiç uğraşmadan

### Promotional text (162)

İki adımlı giriş için tek kullanımlık kodların, düzenli ve aranabilir. Mac'indeki TOTPass uygulamasıyla senkronize; o da kodları senin yerine tarayıcıya doldurur.

### Description (1599)

TOTPass, iki adımlı girişte ihtiyacın olan altı haneli kodları senin için saklar. Uygulamayı aç, koda dokun, yapıştır. Hepsi bu.

Neler yapar?
- Tüm kodlarını tek bakışta gösterir; İş ya da Kişisel gibi kategorilere ayrılmış hâlde. Üstteki çubuk, mevcut kodların daha ne kadar geçerli olduğunu gösterir.
- Bir koda dokunman onu kopyalamaya yeter. Kod bu iPhone'da kalır ve bir dakika sonra panodan yeniden silinir.
- Arama en altta: Hizmetin, hesabın ya da kategorinin birkaç harfini yazman yeter. Birden fazla kelime sonuçları daraltır; yani "pay com" yazınca .com adresli PayPal hesabını bulursun.
- Yeni bir token eklemek için QR kodunu doğrudan arama çubuğundan tara ya da bilgilerini elle gir.
- Tokenlarını yanında getir: TOTPass kendi yedeklerini, OTP Manager'ın JSON dışa aktarımını ve QR kodu görsellerini içe aktarır; Google Authenticator'ın dışa aktarma kodları da buna dahil.

Mac'inle birlikte
- Tokenların, iCloud Anahtar Zinciri üzerinden macOS için TOTPass uygulamasıyla senkronize olur. Mac'te TOTPass menü çubuğunda durur; Chrome ve Firefox eklentisi de doğru kodu tek tıkla giriş formuna doldurur.
- Mac uygulaması da ücretsiz: https://www.follow-your-feet.com/en/totpass

Verilerin sende kalır
- Gizli anahtarlar iOS anahtar zincirinde saklanır, başka hiçbir yerde değil. Hesap yok, sunucu yok, izleme yok, reklam yok.
- TOTPass'ı Face ID, Touch ID ya da aygıt parolanla kilitle: hem uygulamayı açarken hem de dışa aktarırken.

TOTPass ücretsiz ve MIT lisansıyla açık kaynaklı; Türkçe, İngilizce ve Almanca kullanılabilir. Açık, koyu ya da sisteme uygun görünüm – nasıl istersen.

### Keywords (99)

authenticator,doğrulayıcı,otp,totp,iki,adımlı,faktörlü,doğrulama,tek,kullanımlık,şifre,güvenlik,mfa

## Browser add-on

### Summary (99)

Tek kullanımlık kodlarını Mac'indeki TOTPass uygulamasından alır, tek tıkla giriş formuna doldurur.

### Description

Bilirsin: Site altı haneli kodu ister, sen doğrulayıcı uygulamayı bulursun, doğru kaydı ararsın, kodu yazar ya da kopyalarsın ve süresi dolmadan yetişmeye çalışırsın. TOTPass bunların hepsini senin yerine halleder. Kodların Mac'inin menü çubuğundaki TOTPass uygulamasında durur; bu eklenti de doğru olanı giriş formuna senin için doldurur.

Nasıl kullanılır?
- Bir site kod istediğinde ve o site için bir tokenın varsa, alanın sağ ucunda küçük bir TOTPass simgesi belirir. Tıkla, bitti.
- Klavyeyi mi seversin? Alana tıkla ve Alt+Shift+O'ya bas. Araç çubuğundaki düğme ve sağ tık menüsündeki "Kodu doldur (TOTPass)" komutu da aynı işi görür.
- Aynı sitede birden fazla hesabın mı var? Alanın altında küçük bir liste açılır, istediğini seçersin.

Neye ihtiyacın var?
- macOS için TOTPass uygulaması. Ücretsiz ve açık kaynaklı; eklenti onsuz hiçbir şey yapamaz: https://github.com/follow-your-feet/totpass
- Uygulamada her tokenın hangi web sitesine ait olduğunu belirt (ör. paypal.com). Eklenti sana yalnızca bulunduğun sayfayla eşleşen tokenları sunar.

Verilerine ne oluyor?
- Gizli anahtarların uygulamadan asla çıkmaz. macOS anahtar zincirinde dururlar; eklenti yalnızca istediğin altı haneli kodu alır.
- Eklenti ve uygulama, tarayıcının yerel mesajlaşma (native messaging) özelliğiyle kendi Mac'inde birbiriyle konuşur. Ortada sunucu, hesap ya da ağ bağlantısı yok.
- Kod yalnızca sayfanın adresi, o token için kaydettiğin adresle eşleşirse verilir. Birebir taklit edilmiş bir oltalama sitesi eli boş döner.
- Simgeyi gösterebilmek için eklenti, açtığın sayfalarda kod alanı olup olmadığına bakar ve uygulamaya o adres için bir token olup olmadığını sorar – evet ya da hayır, o kadar. Kodun kendisi yalnızca tıkladığında alınır.
- Eklenti ilk kez kod istediğinde Mac'in senden onay ister. Uygulamada hangi tarayıcıların bağlı olduğunu görebilir, istersen bağlantılarını kesebilirsin. TOTPass'ı kilitlediysen her doldurmada Touch ID ya da parolan gerekir.
- Hiçbir veri toplanmaz, hiçbir yere gönderilmez.

Kaynak kodu MIT lisansıyla herkese açık. Uygulama ve eklenti Türkçe, İngilizce ve Almanca kullanılabilir.

## Mac App Store

### Promotional text (169 / 170 characters)

İki adımlı giriş kodların menü çubuğunda, bir tık uzağında. Chrome ve Firefox için ücretsiz eklenti onları formlara doldurur, iCloud Anahtar Zinciri de iPhone'una taşır.

### Description (1710 / 4000 characters)

TOTPass, iki adımlı girişte ihtiyacın olan altı haneli kodları doğrudan menü çubuğunda hazır tutar. Anahtara tıkla, koda tıkla, yapıştır. Hepsi bu.

Neler yapar?
- Menü çubuğundaki anahtar simgesine tıkla: Bir balon tüm kodlarını tek bakışta gösterir; İş ya da Kişisel gibi kategorilere ayrılmış hâlde. Bir çubuk, mevcut kodların daha ne kadar geçerli olduğunu gösterir.
- Bir koda tıklaman onu kopyalamaya yeter. TOTPass, pano yöneticilerinden kodu geçmişlerine kaydetmemelerini ister.
- Tokenları elle ya da QR kodu içeren bir görselden ekle; tokenları ve kategorileri sürükleyip bırakarak sırala.
- Genel bir klavye kısayolu belirle; balon, hangi uygulamada olursan ol hemen açılsın.
- Tokenlarını yanında getir: TOTPass kendi yedeklerini, OTP Manager'ın JSON dışa aktarımını ve QR kodu görsellerini içe aktarır; Google Authenticator'ın dışa aktarma kodları da buna dahil.

Kodu senin yerine doldurur
- Chrome ve Firefox için ücretsiz TOTPass eklentisi, giriş formundaki kod alanına küçük bir simge yerleştirir. Bir tık, doğru kod yerinde.
- Bir kod yalnızca adresini o token için kaydettiğin sayfaya gider. Birebir taklit edilmiş bir oltalama sitesi eli boş döner.

iPhone'unla birlikte
- Tokenların, iCloud Anahtar Zinciri üzerinden iPhone için TOTPass uygulamasıyla senkronize olur.

Verilerin sende kalır
- Gizli anahtarlar macOS anahtar zincirinde saklanır, başka hiçbir yerde değil. Hesap yok, sunucu yok, izleme yok, reklam yok.
- TOTPass'ı Touch ID ya da parolanla kilitle: hem kodları gösterirken hem de dışa aktarırken.

TOTPass ücretsizdir, MIT lisansıyla açık kaynaklıdır ve Türkçe, İngilizce, Almanca, Fransızca, İspanyolca, İtalyanca, Portekizce, Felemenkçe, Lehçe, Rusça ve Ukraynaca konuşur.

### Keywords (94 / 100 characters)

2fa,authenticator,doğrulayıcı,otp,totp,iki adımlı,doğrulama,tek kullanımlık,şifre,güvenlik,mfa
