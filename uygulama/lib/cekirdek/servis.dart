import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'github_depo.dart';
import 'guvenlik.dart';
import 'hata.dart';
import 'lisans.dart';
import 'modeller.dart';
import 'sabitler.dart';
import 'yerel.dart';

/// Giriş yapan kullanıcı. Rol ve firma hesaptan okunur.
class Oturum {
  final String rol;
  final String kadi;
  final String adSoyad;
  final String firmaKodu; // süper yöneticide 'KODERRA'
  final List<int> anahtar; // süper: ana anahtar, firma: firma anahtarı
  Firma? firma;

  Oturum({
    required this.rol,
    required this.kadi,
    required this.adSoyad,
    required this.firmaKodu,
    required this.anahtar,
    this.firma,
  });

  bool get superMi => rol == Rol.superYonetici;
  bool get yoneticiMi => rol == Rol.firmaYoneticisi;
  bool get operatorMu => rol == Rol.operator;
  bool get kapiMi => rol == Rol.kapi;
  bool get biletBasabilir => yoneticiMi || operatorMu;

  List<int> get qrAnahtari => Guvenlik.qrAnahtari(anahtar);
}

final _kadiDesen = RegExp(r'^[a-z0-9._-]{3,32}$');
final _firmaDesen = RegExp(r'^[A-Z0-9]{3,12}$');

/// Uygulamanın tüm iş kuralları. Ekranlar yalnızca bu sınıfı kullanır.
class BiletServis {
  final GithubDepo depo;
  final Yerel yerel;
  Oturum? oturum;
  List<int>? _logoOnbellek;
  bool _logoOkundu = false;

  BiletServis(this.depo, this.yerel);

  factory BiletServis.yerelden(Yerel y) =>
      BiletServis(GithubDepo(sahip: y.sahip, depo: y.depo, token: y.token), y);

  Oturum get _o => oturum ?? (throw const BiletHata('Oturum açık değil.'));
  String get _fk => _o.firmaKodu;
  String get _imza => '${_o.kadi}@${_o.firmaKodu}';
  DateTime get simdi => depo.simdi;

  // ================================================================ Kurulum

  Future<bool> kuruluMu() async => (await depo.oku(Yol.urun)) != null;

  /// Depo boşsa: ilk Koderra süper yöneticisini ve ana anahtarı oluşturur.
  Future<void> ilkKurulum({required String kadi, required String adSoyad, required String sifre}) async {
    kadi = kadi.trim().toLowerCase();
    if (!_kadiDesen.hasMatch(kadi)) throw const BiletHata('Kullanıcı adı 3-32 karakter: a-z 0-9 . _ -');
    if (sifre.length < 8) throw const BiletHata('Şifre en az 8 karakter olmalı.');
    await depo.baglantiTest();
    if (await kuruluMu()) throw const BiletHata('Bu depo zaten kurulmuş. Giriş yapın.');
    final ana = Guvenlik.yeniAnahtar();
    final sar = await Guvenlik.sar(ana, sifre);
    await depo.jsonYaz(Yol.yonetici(kadi), {
      'kadi': kadi,
      'adSoyad': adSoyad.trim(),
      'rol': Rol.superYonetici,
      'aktif': true,
      ...sar,
      'olusturma': simdi.toIso8601String(),
    }, mesaj: 'Süper yönetici: $kadi');
    await depo.jsonYaz(Yol.urun, {
      'urun': Koderra.urunAdi,
      'semaSurumu': Koderra.semaSurumu,
      'kurulum': simdi.toIso8601String(),
      'gelistirici': Koderra.gelistirici,
    }, mesaj: 'Koderra Bilet kurulumu');
  }

  // ================================================================ Giriş

  Future<Oturum> giris(String firmaKodu, String kadi, String sifre) async {
    firmaKodu = firmaKodu.trim().toUpperCase();
    kadi = kadi.trim().toLowerCase();
    if (firmaKodu.isEmpty || kadi.isEmpty || sifre.isEmpty) {
      throw const BiletHata('Firma kodu, kullanıcı adı ve şifre gerekli.');
    }

    if (firmaKodu == Koderra.yonetimKodu) {
      final j = await depo.jsonOku(Yol.yonetici(kadi));
      if (j is! Map) throw const BiletHata('Kullanıcı adı veya şifre hatalı.');
      final m = j.cast<String, dynamic>();
      if (m['aktif'] == false) throw const BiletHata('Bu hesap kapatılmış.');
      final ana = await Guvenlik.ac(m, sifre);
      oturum = Oturum(
          rol: Rol.superYonetici,
          kadi: kadi,
          adSoyad: m['adSoyad'] as String? ?? kadi,
          firmaKodu: Koderra.yonetimKodu,
          anahtar: ana);
      await Yerel.girisHatirla(firmaKodu, kadi);
      return oturum!;
    }

    final fj = await depo.jsonOku(Yol.firma(firmaKodu));
    if (fj is! Map) throw const BiletHata('Firma kodu bulunamadı.');
    final firma = Firma.fromJson(fj.cast<String, dynamic>());
    final uj = await depo.jsonOku(Yol.kullanici(firmaKodu, kadi));
    if (uj is! Map) throw const BiletHata('Kullanıcı adı veya şifre hatalı.');
    final um = uj.cast<String, dynamic>();
    final k = Kullanici.fromJson(um);
    if (!k.aktif) throw const BiletHata('Bu hesap firma yöneticiniz tarafından kapatılmış.');
    final anahtar = await Guvenlik.ac(um, sifre);

    if (!firma.aktif && k.rol != Rol.kapi) {
      throw const BiletHata('Firma hesabı askıya alınmış. Koderra ile iletişime geçin.');
    }

    // Kapı görevlisi: yalnızca Android, hesap tek telefona kilitlenir (PDKS cihaz kilidi).
    if (k.rol == Rol.kapi) {
      if (!Platform.isAndroid) {
        throw const BiletHata('Bilet doğrulama yalnızca Android telefonda yapılır. '
            'Kapı görevlisi hesabıyla telefondan giriş yapın.');
      }
      if (k.cihazId == null || k.cihazId!.isEmpty) {
        await depo.guncelleJson(Yol.kullanici(firmaKodu, kadi), (m) {
          final y = Map<String, dynamic>.from(m as Map);
          y['cihazId'] = yerel.cihazId;
          y['cihazKayit'] = depo.simdi.toIso8601String();
          return y;
        }, mesaj: 'Cihaz kilidi: $kadi');
      } else if (k.cihazId != yerel.cihazId) {
        throw const BiletHata('Bu hesap başka bir telefona kilitli. '
            'Firma yöneticiniz "Cihazı sıfırla" yapmalı.');
      }
    }

    oturum = Oturum(
        rol: k.rol, kadi: kadi, adSoyad: k.adSoyad, firmaKodu: firmaKodu, anahtar: anahtar, firma: firma);
    _logoOkundu = false;
    _logoOnbellek = null;
    await Yerel.girisHatirla(firmaKodu, kadi);
    return oturum!;
  }

  void cikis() {
    oturum = null;
    _logoOnbellek = null;
    _logoOkundu = false;
  }

  Future<void> sifreDegistir(String eski, String yeni) async {
    if (yeni.length < 8) throw const BiletHata('Yeni şifre en az 8 karakter olmalı.');
    final yol = _o.superMi ? Yol.yonetici(_o.kadi) : Yol.kullanici(_fk, _o.kadi);
    final j = (await depo.jsonOku(yol) as Map).cast<String, dynamic>();
    final anahtar = await Guvenlik.ac(j, eski);
    final sar = await Guvenlik.sar(anahtar, yeni);
    await depo.guncelleJson(yol, (m) => {...(m as Map).cast<String, dynamic>(), ...sar},
        mesaj: 'Şifre değişti: ${_o.kadi}');
  }

  // ================================================================ Süper yönetici

  void _superGerekli() {
    if (!_o.superMi) throw const BiletHata('Bu işlem için Koderra süper yöneticisi gerekli.');
  }

  Future<List<Firma>> firmalar() async {
    _superGerekli();
    final liste = await depo.listele('firma');
    final sonuc = <Firma>[];
    for (final d in liste.where((e) => e.klasor)) {
      final j = await depo.jsonOku(Yol.firma(d.ad));
      if (j is Map) sonuc.add(Firma.fromJson(j.cast<String, dynamic>()));
    }
    sonuc.sort((a, b) => a.ad.toLowerCase().compareTo(b.ad.toLowerCase()));
    return sonuc;
  }

  Future<void> firmaOlustur({
    required String kod,
    required String ad,
    required Lisans lisans,
    required String yoneticiKadi,
    required String yoneticiAd,
    required String yoneticiSifre,
  }) async {
    _superGerekli();
    kod = kod.trim().toUpperCase();
    if (!_firmaDesen.hasMatch(kod) || kod == Koderra.yonetimKodu) {
      throw const BiletHata('Firma kodu 3-12 karakter, yalnızca A-Z ve 0-9 (örn. F0042).');
    }
    if (ad.trim().isEmpty) throw const BiletHata('Firma adı gerekli.');
    if (await depo.oku(Yol.firma(kod)) != null) throw BiletHata('$kod kodlu firma zaten var.');
    final f = Guvenlik.yeniAnahtar();
    final firma = Firma(
        kod: kod, ad: ad.trim(), aktif: true, lisans: lisans, olusturma: simdi.toIso8601String());
    await depo.yaz(Yol.firmaAnahtar(kod), await Guvenlik.sifreleBayt(_o.anahtar, f),
        mesaj: 'Firma anahtarı: $kod');
    await depo.jsonYaz(Yol.firma(kod), firma.toJson(), mesaj: 'Firma: $kod ${firma.ad}');
    await _kullaniciYaz(kod, f, yoneticiKadi, yoneticiAd, Rol.firmaYoneticisi, yoneticiSifre, yeni: true);
  }

  Future<void> firmaGuncelle(Firma f) async {
    _superGerekli();
    await depo.guncelleJson(Yol.firma(f.kod), (m) => {...(m as Map).cast<String, dynamic>(), ...f.toJson()},
        mesaj: 'Firma güncellendi: ${f.kod}');
  }

  Future<List<int>> _firmaAnahtariSuper(String fk) async {
    final d = await depo.oku(Yol.firmaAnahtar(fk));
    if (d == null) throw const BiletHata('Firma anahtarı bulunamadı.');
    return Guvenlik.cozBayt(_o.anahtar, d.icerik);
  }

  /// Süper yönetici: firma yöneticisi ekler veya şifresini sıfırlar.
  Future<void> firmaYoneticisiAyarla(String fk, String kadi, String adSoyad, String sifre) async {
    _superGerekli();
    final f = await _firmaAnahtariSuper(fk);
    final var_ = await depo.oku(Yol.kullanici(fk, kadi.trim().toLowerCase())) != null;
    await _kullaniciYaz(fk, f, kadi, adSoyad, Rol.firmaYoneticisi, sifre, yeni: !var_);
  }

  /// Süper yönetici: firmanın telefon kurulum kodu.
  KurulumKodu firmaKurulumKodu(String fk) => KurulumKodu(depo.sahip, depo.depo, depo.token, fk);

  // ================================================================ Firma: kullanıcılar

  void _yoneticiGerekli() {
    if (!_o.yoneticiMi) throw const BiletHata('Bu işlem için firma yöneticisi yetkisi gerekli.');
  }

  void _basabilirGerekli() {
    if (!_o.biletBasabilir) throw const BiletHata('Bu işlem için bilet operatörü veya yönetici yetkisi gerekli.');
  }

  Future<List<Kullanici>> kullanicilar([String? fk]) async {
    final firma = fk ?? _fk;
    if (fk != null) {
      _superGerekli();
    } else {
      _yoneticiGerekli();
    }
    final liste = await depo.listele(Yol.kullaniciKlasor(firma));
    final sonuc = <Kullanici>[];
    for (final d in liste.where((e) => !e.klasor && e.ad.endsWith('.json'))) {
      final j = await depo.jsonOku(d.yol);
      if (j is Map) sonuc.add(Kullanici.fromJson(j.cast<String, dynamic>()));
    }
    sonuc.sort((a, b) => Rol.firmaRolleri.indexOf(a.rol).compareTo(Rol.firmaRolleri.indexOf(b.rol)));
    return sonuc;
  }

  Future<void> _kullaniciYaz(String fk, List<int> firmaAnahtari, String kadi, String adSoyad, String rol,
      String sifre, {required bool yeni}) async {
    kadi = kadi.trim().toLowerCase();
    if (!_kadiDesen.hasMatch(kadi)) throw const BiletHata('Kullanıcı adı 3-32 karakter: a-z 0-9 . _ -');
    if (!Rol.firmaRolleri.contains(rol)) throw const BiletHata('Geçersiz rol.');
    if (sifre.length < 6) throw const BiletHata('Şifre en az 6 karakter olmalı.');
    final sar = await Guvenlik.sar(firmaAnahtari, sifre);
    await depo.guncelleJson(Yol.kullanici(fk, kadi), (m) {
      final eski = m is Map ? m.cast<String, dynamic>() : <String, dynamic>{};
      if (yeni && eski.isNotEmpty) throw BiletHata('"$kadi" kullanıcı adı zaten kullanılıyor.');
      return {
        ...eski,
        'kadi': kadi,
        'adSoyad': adSoyad.trim(),
        'rol': rol,
        'aktif': true,
        ...sar,
        'olusturma': eski['olusturma'] ?? simdi.toIso8601String(),
      };
    }, mesaj: '${yeni ? 'Kullanıcı' : 'Şifre sıfırlandı'}: $kadi@$fk');
  }

  /// Firma yöneticisi: bilet operatörü / kapı görevlisi / yönetici hesabı açar.
  Future<void> kullaniciEkle(String kadi, String adSoyad, String rol, String sifre) async {
    _yoneticiGerekli();
    final aktifler = (await kullanicilar()).where((k) => k.aktif).length;
    final maks = _o.firma?.lisans.maks ?? 0;
    if (maks > 0 && aktifler >= maks) {
      throw BiletHata('Lisansınız en fazla $maks aktif kullanıcıya izin veriyor.');
    }
    await _kullaniciYaz(_fk, _o.anahtar, kadi, adSoyad, rol, sifre, yeni: true);
  }

  Future<void> kullaniciSifreSifirla(Kullanici k, String sifre) async {
    _yoneticiGerekli();
    await _kullaniciYaz(_fk, _o.anahtar, k.kadi, k.adSoyad, k.rol, sifre, yeni: false);
  }

  Future<void> kullaniciDegistir(Kullanici k, {bool? aktif, String? rol, bool cihazSifirla = false}) async {
    _yoneticiGerekli();
    if (k.kadi == _o.kadi && (aktif == false || (rol != null && rol != Rol.firmaYoneticisi))) {
      throw const BiletHata('Kendi yönetici hesabınızı kapatamaz veya rolünü düşüremezsiniz.');
    }
    await depo.guncelleJson(Yol.kullanici(_fk, k.kadi), (m) {
      final y = Map<String, dynamic>.from(m as Map);
      if (aktif != null) y['aktif'] = aktif;
      if (rol != null) y['rol'] = rol;
      if (cihazSifirla) y['cihazId'] = null;
      return y;
    }, mesaj: 'Kullanıcı güncellendi: ${k.kadi}@$_fk');
  }

  // ================================================================ Firma: ayarlar ve logo

  Future<void> firmaBilgiKaydet({required String telefon, required String adres, required String web}) async {
    _yoneticiGerekli();
    final j = await depo.guncelleJson(Yol.firma(_fk), (m) {
      final y = Map<String, dynamic>.from(m as Map);
      y['telefon'] = telefon.trim();
      y['adres'] = adres.trim();
      y['web'] = web.trim();
      return y;
    }, mesaj: 'Firma bilgileri: $_fk');
    _o.firma = Firma.fromJson(j);
  }

  Future<void> logoYukle(List<int> bayt) async {
    _yoneticiGerekli();
    if (bayt.length > 800 * 1024) throw const BiletHata('Logo en fazla 800 KB olmalı (PNG veya JPG).');
    final mevcut = await depo.oku(Yol.logo(_fk));
    await depo.yazBayt(Yol.logo(_fk), bayt, sha: mevcut?.sha, mesaj: 'Logo: $_fk');
    _logoOnbellek = bayt;
    _logoOkundu = true;
  }

  Future<List<int>?> logo() async {
    if (_logoOkundu) return _logoOnbellek;
    _logoOnbellek = await depo.okuBayt(Yol.logo(_fk));
    _logoOkundu = true;
    return _logoOnbellek;
  }

  KurulumKodu kurulumKodu() {
    _yoneticiGerekli();
    return KurulumKodu(depo.sahip, depo.depo, depo.token, _fk);
  }

  // ================================================================ Etkinlikler

  Future<List<Etkinlik>> etkinlikler() async {
    final liste = await depo.listele(Yol.etkinlikKlasor(_fk));
    final sonuc = <Etkinlik>[];
    for (final d in liste.where((e) => e.klasor)) {
      final j = await depo.jsonOku(Yol.etkinlik(_fk, d.ad));
      if (j is Map) sonuc.add(Etkinlik.fromJson(j.cast<String, dynamic>()));
    }
    sonuc.sort((a, b) => b.tarih.compareTo(a.tarih));
    return sonuc;
  }

  Future<Etkinlik> etkinlikKaydet(Etkinlik e) async {
    _yoneticiGerekli();
    if (e.ad.trim().isEmpty) throw const BiletHata('Etkinlik adı gerekli.');
    if (e.kategoriler.isEmpty) throw const BiletHata('En az bir bilet kategorisi ekleyin.');
    await depo.jsonYaz(Yol.etkinlik(_fk, e.id), e.toJson(), mesaj: 'Etkinlik: ${e.ad}');
    return e;
  }

  static String yeniEtkinlikId(DateTime t) =>
      '${t.year}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}-${Guvenlik.yeniId(3)}';

  final Map<String, List<Bilet>> _partiOnbellek = {}; // blob sha -> biletler

  Future<List<Bilet>> _partiCoz(String partiAd, String sha) async {
    final o = _partiOnbellek[sha];
    if (o != null) return o;
    final metin = await Guvenlik.coz(_o.anahtar, await depo.blob(sha));
    final j = jsonDecode(metin) as Map<String, dynamic>;
    final liste = ((j['biletler'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Bilet.fromJson(e.cast<String, dynamic>(), partiAd, j['olusturan'] as String? ?? '',
            j['zaman'] as String? ?? ''))
        .toList();
    _partiOnbellek[sha] = liste;
    return liste;
  }

  /// Etkinliğin tüm durumunu tek ağaç isteğiyle getirir.
  Future<EtkinlikDurum> etkinlikDurum(String eid) async {
    final agac = await depo.altAgac(Yol.etkinlikDir(_fk, eid));
    final ej = agac['etkinlik.json'];
    if (ej == null) throw const BiletHata('Etkinlik bulunamadı.');
    final etkinlik = Etkinlik.fromJson(jsonDecode(await depo.blob(ej)) as Map<String, dynamic>);
    final biletler = <Bilet>[];
    final girisler = <String>{};
    final iptaller = <String>{};
    var baski = <String, int>{};
    for (final e in agac.entries) {
      final p = e.key;
      if (p.startsWith('bilet/') && p.endsWith('.enc')) {
        biletler.addAll(await _partiCoz(p.substring(6, p.length - 4), e.value));
      } else if (p.startsWith('giris/') && p.endsWith('.json')) {
        girisler.add(p.substring(6, p.length - 5));
      } else if (p.startsWith('iptal/') && p.endsWith('.json')) {
        iptaller.add(p.substring(6, p.length - 5));
      } else if (p == 'baski.json') {
        final m = jsonDecode(await depo.blob(e.value)) as Map;
        baski = m.map((k, v) => MapEntry(k as String, (v as num).toInt()));
      }
    }
    biletler.sort((a, b) {
      final c = a.olusturma.compareTo(b.olusturma);
      return c != 0 ? c : a.koltuk.compareTo(b.koltuk);
    });
    return EtkinlikDurum(
        etkinlik: etkinlik, biletler: biletler, girisler: girisler, iptaller: iptaller, baski: baski);
  }

  /// Bilet üretir (bir parti = bir şifreli dosya; operatörler çakışmaz).
  Future<List<Bilet>> biletUret({
    required EtkinlikDurum durum,
    required String kategori,
    required int adet,
    String adSoyad = '',
    String koltukOnek = '',
    int koltukBaslangic = 0,
    double? fiyat,
  }) async {
    _basabilirGerekli();
    final firma = _o.firma!;
    if (!firma.aktif) throw const BiletHata('Firma hesabı askıda; bilet üretilemez.');
    if (!firma.lisans.gecerli(simdi)) {
      throw BiletHata('Bilet lisansınızın süresi ${firma.lisans.bitis} tarihinde doldu.');
    }
    if (durum.etkinlik.kapali) throw const BiletHata('Etkinlik kapatılmış; bilet üretilemez.');
    if (adet < 1 || adet > 2000) throw const BiletHata('Adet 1 ile 2000 arasında olmalı.');
    final k = durum.etkinlik.kategori(kategori) ?? (throw const BiletHata('Kategori bulunamadı.'));
    if (k.kontenjan > 0 && durum.kategoriSayisi(kategori) + adet > k.kontenjan) {
      throw BiletHata('${k.ad} kontenjanı ${k.kontenjan}; en fazla '
          '${k.kontenjan - durum.kategoriSayisi(kategori)} bilet daha üretilebilir.');
    }
    final parti = '${simdi.millisecondsSinceEpoch}-${Guvenlik.yeniId(3)}';
    final zaman = simdi.toIso8601String();
    final biletler = List.generate(adet, (i) {
      final koltuk = koltukBaslangic > 0 ? '$koltukOnek${koltukBaslangic + i}' : koltukOnek;
      return Bilet(
        id: Guvenlik.yeniId(10),
        parti: parti,
        kategori: k.ad,
        koltuk: koltuk.trim(),
        adSoyad: adet == 1 ? adSoyad.trim() : '',
        fiyat: fiyat ?? k.fiyat,
        olusturan: _o.kadi,
        olusturma: zaman,
      );
    });
    final govde = jsonEncode({
      'parti': parti,
      'olusturan': _o.kadi,
      'zaman': zaman,
      'biletler': biletler.map((b) => b.toJson()).toList(),
    });
    await depo.yaz(Yol.parti(_fk, durum.etkinlik.id, parti), await Guvenlik.sifrele(_o.anahtar, govde),
        mesaj: '$adet bilet (${k.ad}) · $_imza');
    return biletler;
  }

  String qr(Bilet b) => Guvenlik.qrUret(_o.qrAnahtari, _fk, b.id);

  /// Baskı sayısını artırır; her bilet için bu baskının kopya numarasını döner.
  Future<Map<String, int>> baskiKaydet(String eid, List<Bilet> biletler) async {
    _basabilirGerekli();
    final sonuc = <String, int>{};
    await depo.guncelleJson(Yol.baski(_fk, eid), (m) {
      final y = m is Map ? Map<String, dynamic>.from(m) : <String, dynamic>{};
      for (final b in biletler) {
        final n = ((y[b.id] as num?)?.toInt() ?? 0) + 1;
        y[b.id] = n;
        sonuc[b.id] = n;
      }
      return y;
    }, mesaj: '${biletler.length} bilet basıldı · $_imza');
    return sonuc;
  }

  Future<void> biletIptal(String eid, Bilet b, String neden) async {
    _yoneticiGerekli();
    await depo.olustur(
        Yol.iptal(_fk, eid, b.id),
        jsonEncode({'zaman': simdi.toIso8601String(), 'kullanici': _o.kadi, 'neden': neden.trim()}),
        mesaj: 'İptal ${b.no} · $_imza');
  }

  Future<void> girisGeriAl(String eid, Bilet b, String gerekce) async {
    _yoneticiGerekli();
    final yol = Yol.giris(_fk, eid, b.id);
    final d = await depo.oku(yol);
    if (d == null) return;
    await depo.sil(yol, d.sha, mesaj: 'Giriş geri alındı ${b.no}: ${gerekce.trim()} · $_imza');
  }

  Future<GirisKaydi?> girisOku(String eid, String bid) async {
    final j = await depo.jsonOku(Yol.giris(_fk, eid, bid));
    return j is Map ? GirisKaydi.fromJson(j.cast<String, dynamic>()) : null;
  }

  // ================================================================ Kapı (Android)

  KapiKontrol kapiKontrol(Etkinlik e) {
    if (!_o.kapiMi) throw const BiletHata('Bilet doğrulama yalnızca kapı görevlisi hesabıyla yapılır.');
    if (!Platform.isAndroid) throw const BiletHata('Bilet doğrulama yalnızca Android telefonda yapılır.');
    return KapiKontrol(this, e);
  }
}

enum SonucTuru { gecerli, kullanildi, sahte, iptal, yanlisFirma, yanlisEtkinlik, erken, kapali, baglanti }

class DogrulamaSonucu {
  final SonucTuru tur;
  final Bilet? bilet;
  final GirisKaydi? ilkGiris;
  final String mesaj;
  const DogrulamaSonucu(this.tur, {this.bilet, this.ilkGiris, this.mesaj = ''});

  bool get olumlu => tur == SonucTuru.gecerli;
}

/// Kapıda tek seferlik doğrulama. Karar GitHub deposundaki
/// "dosya yoksa oluştur" işlemiyle verilir: iki telefon aynı bileti aynı anda
/// okutsa da yalnızca biri GEÇERLİ alır.
class KapiKontrol {
  final BiletServis s;
  Etkinlik etkinlik;
  final Map<String, Bilet> _biletler = {};
  Set<String> _iptaller = {};
  int iceride = 0;
  int toplam = 0;
  DateTime _sonIptalYenileme = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _sonBiletYenileme = DateTime.fromMillisecondsSinceEpoch(0);

  KapiKontrol(this.s, this.etkinlik);

  Future<void> yukle() async {
    final d = await s.etkinlikDurum(etkinlik.id);
    etkinlik = d.etkinlik;
    _biletler
      ..clear()
      ..addEntries(d.biletler.map((b) => MapEntry(b.id, b)));
    _iptaller = d.iptaller;
    iceride = d.iceride;
    toplam = d.gecerliSayi;
    _sonBiletYenileme = DateTime.now();
    _sonIptalYenileme = DateTime.now();
  }

  Future<void> _iptalYenile() async {
    if (DateTime.now().difference(_sonIptalYenileme).inSeconds < 15) return;
    // ETag'li listeleme: değişmediyse 304, istek kotası harcanmaz.
    final l = await s.depo.listele(Yol.iptalKlasor(s._fk, etkinlik.id));
    _iptaller = l.where((e) => e.ad.endsWith('.json')).map((e) => e.ad.substring(0, e.ad.length - 5)).toSet();
    _sonIptalYenileme = DateTime.now();
  }

  void _redYaz(SonucTuru t, String ham) {
    final ad = '${DateTime.now().millisecondsSinceEpoch}-${Guvenlik.yeniId(2)}';
    unawaited(s.depo
        .olustur(
            Yol.red(s._fk, etkinlik.id, ad),
            jsonEncode({
              'zaman': s.simdi.toIso8601String(),
              'sonuc': t.name,
              'qr': ham.length > 120 ? ham.substring(0, 120) : ham,
              'gorevli': s._o.kadi,
              'cihaz': s.yerel.cihazId,
            }),
            mesaj: 'Red: ${t.name}')
        .then((_) {}, onError: (_) {}));
  }

  Future<DogrulamaSonucu> dogrula(String ham) async {
    final q = Guvenlik.qrCoz(ham);
    if (q == null) return _red(SonucTuru.sahte, ham, 'Bu bir Koderra Bilet QR kodu değil.');
    if (q.firmaKodu != s._fk) return _red(SonucTuru.yanlisFirma, ham, 'Bu bilet başka bir firmaya ait.');
    if (!Guvenlik.qrDogru(s._o.qrAnahtari, q)) return _red(SonucTuru.sahte, ham, 'QR imzası geçersiz.');
    if (etkinlik.kapali) return const DogrulamaSonucu(SonucTuru.kapali, mesaj: 'Etkinlik kapatılmış.');

    try {
      var bilet = _biletler[q.biletId];
      if (bilet == null && DateTime.now().difference(_sonBiletYenileme).inSeconds > 20) {
        await yukle();
        bilet = _biletler[q.biletId];
      }
      if (bilet == null) {
        return _red(SonucTuru.yanlisEtkinlik, ham, 'Bilet bu etkinliğe ait değil.');
      }
      final simdi = s.simdi;
      if (simdi.isBefore(etkinlik.kapiAcilis.toUtc())) {
        return DogrulamaSonucu(SonucTuru.erken, bilet: bilet, mesaj: 'Kapılar henüz açılmadı.');
      }
      await _iptalYenile();
      if (_iptaller.contains(bilet.id)) return _red(SonucTuru.iptal, ham, 'Bilet iptal edilmiş.', bilet: bilet);

      final olustu = await s.depo.olustur(
          Yol.giris(s._fk, etkinlik.id, bilet.id),
          jsonEncode({
            'zaman': simdi.toIso8601String(),
            'gorevli': s._o.kadi,
            'kapi': s._o.adSoyad,
            'cihaz': s.yerel.cihazId,
          }),
          mesaj: 'Giriş ${bilet.no} · ${s._o.kadi}');
      if (olustu) {
        iceride++;
        return DogrulamaSonucu(SonucTuru.gecerli, bilet: bilet);
      }
      final ilk = await s.girisOku(etkinlik.id, bilet.id);
      _redYaz(SonucTuru.kullanildi, ham);
      return DogrulamaSonucu(SonucTuru.kullanildi, bilet: bilet, ilkGiris: ilk, mesaj: 'Bu bilet daha önce kullanıldı.');
    } on BiletHata catch (e) {
      return DogrulamaSonucu(SonucTuru.baglanti, mesaj: e.mesaj);
    }
  }

  DogrulamaSonucu _red(SonucTuru t, String ham, String mesaj, {Bilet? bilet}) {
    _redYaz(t, ham);
    return DogrulamaSonucu(t, bilet: bilet, mesaj: mesaj);
  }
}
