KODERRA BİLET - Etkinlik Biletleme ve Kapı Kontrol Sistemi
Koderra Yazılım ve Bilişim Hizmetleri · koderrayazilim@gmail.com · @koderrayazilim
=====================================================================

TEK UYGULAMA, TÜM ROLLER (Android + Windows)
  Herkes aynı uygulamayı kurar. Giriş ekranında firma kodu + kullanıcı adı + şifre
  yazılır; rol ve firma hesaptan tanınır:

  Firma kodu KODERRA  -> Koderra süper yönetici : firma açar, lisans, firma yöneticisi
  Firma yöneticisi                              : bilet operatörü ve kapı görevlisi hesabı açar,
                                                  etkinlik/kategori, logo, iptal, giriş geri alma
  Bilet operatörü                               : bilet üretir, A4 (2'li) / A5 (tekli) basar
  Kapı görevlisi (YALNIZCA ANDROID)             : QR okutarak bilet doğrular. Arama veya elle
                                                  numara girişi yoktur; hesap tek telefona kilitlenir.

DERLEME
  A) Bilgisayarınızda: DERLE.bat dosyasına çift tıklayın (eksik araçları kurar).
       DERLE.bat android  -> yalnızca APK      DERLE.bat windows -> yalnızca EXE
     Çıktılar dist klasöründe:
       Koderra-Bilet-1.0.0.apk                (Android)
       Koderra-Bilet-Kurulum-1.0.0.exe        (Windows kurulum)
       Koderra-Bilet-Tasinabilir-1.0.0.zip    (Windows, kurulumsuz)
  B) GitHub ile: klasörü bir depoya yükleyin; Actions > "Koderra Bilet Derleme".
  İmza: diğer Koderra programlarındaki imza anahtarını "gizli" klasörüne koyun
        (gizli\koderra-pdks-upload.jks + gizli\ANDROID_KEYSTORE_PASSWORD.txt).
        Yoksa APK test (debug) imzasıyla üretilir.

İLK KURULUM (bir kez, Koderra tarafında)
  1. GitHub'da GİZLİ (Private) boş bir depo açın. Örn: koderra-bilet-veri
  2. Fine-grained token: yalnızca bu depo, "Contents: Read and write".
  3. Uygulamayı açın > "Koderra yöneticisiyim: depo bilgisiyle bağlan" > depo ve token.
  4. Depo boşsa süper yönetici hesabı oluşturulur (firma kodu: KODERRA).
  5. Firmalar > "Firma aç": firma kodu (F0042), ad, lisans (KDR1 anahtarı veya elle),
     ilk firma yöneticisi.
  6. Firmanın menüsünden "Cihaz kurulum kodu": firma cihazları bu QR'ı okutarak bağlanır.

FİRMA KULLANIMI
  1. Firma yöneticisi: Firma sekmesinde logo yükler (biletin üstüne basılır),
     Kullanıcılar sekmesinde bilet operatörü ve kapı görevlisi hesapları açar.
  2. Etkinlik oluşturur: tarih, kapı açılış saati, mekan, kategoriler (fiyat, kontenjan, renk).
  3. Operatör: Etkinlik > "Bilet üret" > Yazdır:
       A4 dikey · sayfaya 2 bilet (ortadaki kesik çizgiden kesilir)
       A5 yatay · sayfaya 1 bilet
     Yazıcıda ölçek %100 seçin. Yeniden basılan bilette "KOPYA 2" yazar.
  4. Kapı: kapı görevlisi Android telefonda giriş yapar, etkinliği seçer, QR okutur.
       Yeşil GEÇERLİ · Kırmızı ZATEN KULLANILDI (ilk giriş saati ile) / SAHTE / İPTAL /
       YANLIŞ FİRMA / YANLIŞ ETKİNLİK · Turuncu KAPILAR AÇILMADI / BAĞLANTI YOK

NASIL ÇALIŞIR
  - Sunucu yok: veri Koderra'nın gizli GitHub deposunda (Koderra Destek ve PDKS ile aynı).
  - Bilet sahibi bilgileri firma anahtarıyla AES-256-GCM şifreli; her firmanın ayrı anahtarı var.
    Kullanıcı şifresi firma anahtarını açar (PBKDF2); başka firmanın verisi okunamaz.
  - QR: KB1.<firma kodu>.<bilet no>.<imza>  (HMAC-SHA256, firmaya özel anahtar).
    Kişisel bilgi içermez; fotokopisi çekilse bile yalnızca ilk okutma geçer.
  - Tek seferlik garanti: okutmada depoya "giris/<bilet>.json" dosyası sha olmadan
    oluşturulur. GitHub aynı dosyayı ikinci kez oluşturmayı reddeder (HTTP 422),
    bu yüzden iki kapı aynı bileti aynı anda okutsa da yalnızca biri GEÇERLİ alır.
  - Saat kontrolü GitHub sunucu saatine göre yapılır (telefon saati değiştirilerek atlatılamaz).

SINIRLAR (dürüstçe)
  - Kapıda internet gerekir; bağlantı yoksa bilet kabul edilmez (BAĞLANTI YOK).
  - GitHub hesabı başına saatte 5.000 istek sınırı var; okutma başına 1 istek harcanır.
    Saatte ~4.000 girişin üstündeki etkinlikler için ikinci bir GitHub hesabı/uygulaması gerekir.
  - Kurulum kodu depo token'ını içerir; yalnızca firmanın cihazlarıyla paylaşın.
    Sızarsa GitHub'da yeni token oluşturup yeni kurulum kodu dağıtın.
  - KDR1 lisans imzası, sabitler.dart içindeki Koderra.lisansAcikAnahtar doldurulunca denetlenir.
