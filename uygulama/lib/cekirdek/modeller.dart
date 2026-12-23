import 'lisans.dart';

class Firma {
  final String kod; // F0042
  final String ad;
  final bool aktif;
  final Lisans lisans;
  final String telefon;
  final String adres;
  final String web;
  final String olusturma;

  const Firma({
    required this.kod,
    required this.ad,
    required this.aktif,
    required this.lisans,
    this.telefon = '',
    this.adres = '',
    this.web = '',
    this.olusturma = '',
  });

  String get iletisim => [telefon, web].where((e) => e.trim().isNotEmpty).join(' · ');

  Firma kopya({String? ad, bool? aktif, Lisans? lisans, String? telefon, String? adres, String? web}) =>
      Firma(
        kod: kod,
        ad: ad ?? this.ad,
        aktif: aktif ?? this.aktif,
        lisans: lisans ?? this.lisans,
        telefon: telefon ?? this.telefon,
        adres: adres ?? this.adres,
        web: web ?? this.web,
        olusturma: olusturma,
      );

  Map<String, dynamic> toJson() => {
        'kod': kod,
        'ad': ad,
        'aktif': aktif,
        'lisans': lisans.toJson(),
        'telefon': telefon,
        'adres': adres,
        'web': web,
        'olusturma': olusturma,
      };

  factory Firma.fromJson(Map<String, dynamic> j) => Firma(
        kod: j['kod'] as String,
        ad: j['ad'] as String? ?? '',
        aktif: j['aktif'] as bool? ?? true,
        lisans: Lisans.fromJson((j['lisans'] as Map?)?.cast<String, dynamic>() ?? const {}),
        telefon: j['telefon'] as String? ?? '',
        adres: j['adres'] as String? ?? '',
        web: j['web'] as String? ?? '',
        olusturma: j['olusturma'] as String? ?? '',
      );
}

class Kullanici {
  final String kadi;
  final String adSoyad;
  final String rol;
  final bool aktif;
  final String? cihazId;
  final String olusturma;
  final Map<String, dynamic> ham;

  const Kullanici({
    required this.kadi,
    required this.adSoyad,
    required this.rol,
    required this.aktif,
    this.cihazId,
    this.olusturma = '',
    this.ham = const {},
  });

  factory Kullanici.fromJson(Map<String, dynamic> j) => Kullanici(
        kadi: j['kadi'] as String,
        adSoyad: j['adSoyad'] as String? ?? '',
        rol: j['rol'] as String? ?? '',
        aktif: j['aktif'] as bool? ?? true,
        cihazId: j['cihazId'] as String?,
        olusturma: j['olusturma'] as String? ?? '',
        ham: j,
      );
}

class Kategori {
  final String ad;
  final double fiyat;
  final int kontenjan; // 0 = sınırsız
  final int renk; // 0xFFRRGGBB

  const Kategori({required this.ad, required this.fiyat, this.kontenjan = 0, required this.renk});

  Map<String, dynamic> toJson() => {'ad': ad, 'fiyat': fiyat, 'kontenjan': kontenjan, 'renk': renk};

  factory Kategori.fromJson(Map<String, dynamic> j) => Kategori(
        ad: j['ad'] as String? ?? '',
        fiyat: (j['fiyat'] as num?)?.toDouble() ?? 0,
        kontenjan: (j['kontenjan'] as num?)?.toInt() ?? 0,
        renk: (j['renk'] as num?)?.toInt() ?? 0xFF14B8A6,
      );
}

class Etkinlik {
  final String id;
  final String ad;
  final DateTime tarih; // yerel saat
  final DateTime kapiAcilis;
  final String mekan;
  final String adres;
  final String aciklama;
  final List<Kategori> kategoriler;
  final bool kapali;

  const Etkinlik({
    required this.id,
    required this.ad,
    required this.tarih,
    required this.kapiAcilis,
    required this.mekan,
    this.adres = '',
    this.aciklama = '',
    required this.kategoriler,
    this.kapali = false,
  });

  Kategori? kategori(String ad) => kategoriler.where((k) => k.ad == ad).firstOrNull;

  Map<String, dynamic> toJson() => {
        'id': id,
        'ad': ad,
        'tarih': tarih.toUtc().toIso8601String(),
        'kapiAcilis': kapiAcilis.toUtc().toIso8601String(),
        'mekan': mekan,
        'adres': adres,
        'aciklama': aciklama,
        'kategoriler': kategoriler.map((k) => k.toJson()).toList(),
        'kapali': kapali,
      };

  factory Etkinlik.fromJson(Map<String, dynamic> j) => Etkinlik(
        id: j['id'] as String,
        ad: j['ad'] as String? ?? '',
        tarih: DateTime.parse(j['tarih'] as String).toLocal(),
        kapiAcilis: DateTime.parse(j['kapiAcilis'] as String).toLocal(),
        mekan: j['mekan'] as String? ?? '',
        adres: j['adres'] as String? ?? '',
        aciklama: j['aciklama'] as String? ?? '',
        kategoriler: ((j['kategoriler'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Kategori.fromJson(e.cast<String, dynamic>()))
            .toList(),
        kapali: j['kapali'] as bool? ?? false,
      );
}

class Bilet {
  final String id;
  final String parti;
  final String kategori;
  final String koltuk;
  final String adSoyad;
  final double fiyat;
  final String olusturan;
  final String olusturma;

  const Bilet({
    required this.id,
    required this.parti,
    required this.kategori,
    this.koltuk = '',
    this.adSoyad = '',
    required this.fiyat,
    required this.olusturan,
    required this.olusturma,
  });

  /// Kısa bilet numarası (biletin üzerinde görünür).
  String get no => id.substring(0, 8).toUpperCase();

  Map<String, dynamic> toJson() => {
        'id': id,
        'kategori': kategori,
        'koltuk': koltuk,
        'adSoyad': adSoyad,
        'fiyat': fiyat,
      };

  factory Bilet.fromJson(Map<String, dynamic> j, String parti, String olusturan, String olusturma) =>
      Bilet(
        id: j['id'] as String,
        parti: parti,
        kategori: j['kategori'] as String? ?? '',
        koltuk: j['koltuk'] as String? ?? '',
        adSoyad: j['adSoyad'] as String? ?? '',
        fiyat: (j['fiyat'] as num?)?.toDouble() ?? 0,
        olusturan: olusturan,
        olusturma: olusturma,
      );
}

class GirisKaydi {
  final DateTime zaman;
  final String gorevli;
  final String kapi;
  const GirisKaydi(this.zaman, this.gorevli, this.kapi);

  factory GirisKaydi.fromJson(Map<String, dynamic> j) => GirisKaydi(
        DateTime.tryParse(j['zaman'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        j['gorevli'] as String? ?? '',
        j['kapi'] as String? ?? '',
      );
}

/// Bir etkinliğin anlık durumu (biletler + giriş/iptal/baskı).
class EtkinlikDurum {
  final Etkinlik etkinlik;
  final List<Bilet> biletler;
  final Set<String> girisler; // bilet id
  final Set<String> iptaller;
  final Map<String, int> baski;

  const EtkinlikDurum({
    required this.etkinlik,
    required this.biletler,
    required this.girisler,
    required this.iptaller,
    required this.baski,
  });

  int get gecerliSayi => biletler.where((b) => !iptaller.contains(b.id)).length;
  int get iceride => girisler.length;

  int kategoriSayisi(String ad) =>
      biletler.where((b) => b.kategori == ad && !iptaller.contains(b.id)).length;
}
