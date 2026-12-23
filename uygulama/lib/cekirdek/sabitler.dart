/// Ürün ve geliştirici sabitleri (diğer Koderra programlarıyla ortak).
class Koderra {
  Koderra._();

  static const String gelistirici = 'Koderra Yazılım ve Bilişim Hizmetleri';
  static const String kisaAd = 'Koderra';
  static const String instagram = 'koderrayazilim';
  static const String eposta = 'koderrayazilim@gmail.com';

  static const String urunAdi = 'Koderra Bilet';
  static const String urunAciklama = 'Etkinlik Biletleme ve Kapı Kontrol Sistemi';
  static const String urunKodu = 'BILET';
  static const String surum = '1.0.0';
  static const int semaSurumu = 1;

  /// Süper yönetici girişinde "firma kodu" alanına yazılan değer.
  static const String yonetimKodu = 'KODERRA';

  /// KDR1 lisanslarını doğrulamak için Koderra yönetim programının Ed25519
  /// açık anahtarı (base64). Boş bırakılırsa lisans imzası denetlenmez,
  /// yalnızca içerik okunur.
  static const String lisansAcikAnahtar = '';
}

/// Kullanıcı rolleri. Rol, giriş yapılan hesaptan okunur.
class Rol {
  Rol._();
  static const String superYonetici = 'super';
  static const String firmaYoneticisi = 'yonetici';
  static const String operator = 'operator';
  static const String kapi = 'kapi';

  static const List<String> firmaRolleri = [firmaYoneticisi, operator, kapi];

  static String ad(String r) => switch (r) {
        superYonetici => 'Koderra süper yönetici',
        firmaYoneticisi => 'Firma yöneticisi',
        operator => 'Bilet operatörü',
        kapi => 'Kapı görevlisi',
        _ => r,
      };

  static String aciklama(String r) => switch (r) {
        firmaYoneticisi =>
          'Kullanıcılar, etkinlikler, logo, iptal ve giriş geri alma',
        operator => 'Bilet üretme ve A4/A5 baskı',
        kapi => 'Yalnızca Android telefonda QR okutarak bilet doğrulama',
        _ => '',
      };
}

/// Depo içindeki dosya yolları.
///
/// ayar/urun.json                               ürün ve şema sürümü
/// yonetim/<kadi>.json                          süper yönetici (ana anahtar şifresiyle sarılı)
/// firma/<fk>/firma.json                        firma kaydı ve lisans (düz)
/// firma/<fk>/anahtar.kdr                       firma veri anahtarı (ana anahtarla şifreli)
/// firma/<fk>/logo.png                          firma logosu
/// firma/<fk>/kullanici/<kadi>.json             kullanıcı (firma anahtarı şifresiyle sarılı)
/// firma/<fk>/etkinlik/<eid>/etkinlik.json      etkinlik ve kategoriler (düz)
/// firma/<fk>/etkinlik/<eid>/bilet/<parti>.enc  bilet partisi (firma anahtarıyla şifreli)
/// firma/<fk>/etkinlik/<eid>/giris/<bid>.json   kullanım kaydı: varsa bilet kullanılmıştır
/// firma/<fk>/etkinlik/<eid>/iptal/<bid>.json   iptal kaydı
/// firma/<fk>/etkinlik/<eid>/red/<ms>-<rnd>.json reddedilen okutmalar
/// firma/<fk>/etkinlik/<eid>/baski.json         bilet başına baskı sayısı
class Yol {
  Yol._();
  static const String urun = 'ayar/urun.json';
  static String yonetici(String k) => 'yonetim/$k.json';
  static String firmaKlasor(String fk) => 'firma/$fk';
  static String firma(String fk) => 'firma/$fk/firma.json';
  static String firmaAnahtar(String fk) => 'firma/$fk/anahtar.kdr';
  static String logo(String fk) => 'firma/$fk/logo.png';
  static String kullaniciKlasor(String fk) => 'firma/$fk/kullanici';
  static String kullanici(String fk, String k) => 'firma/$fk/kullanici/$k.json';
  static String etkinlikKlasor(String fk) => 'firma/$fk/etkinlik';
  static String etkinlikDir(String fk, String eid) => 'firma/$fk/etkinlik/$eid';
  static String etkinlik(String fk, String eid) => 'firma/$fk/etkinlik/$eid/etkinlik.json';
  static String parti(String fk, String eid, String p) => 'firma/$fk/etkinlik/$eid/bilet/$p.enc';
  static String giris(String fk, String eid, String b) => 'firma/$fk/etkinlik/$eid/giris/$b.json';
  static String iptalKlasor(String fk, String eid) => 'firma/$fk/etkinlik/$eid/iptal';
  static String iptal(String fk, String eid, String b) => 'firma/$fk/etkinlik/$eid/iptal/$b.json';
  static String red(String fk, String eid, String ad) => 'firma/$fk/etkinlik/$eid/red/$ad.json';
  static String baski(String fk, String eid) => 'firma/$fk/etkinlik/$eid/baski.json';
}
