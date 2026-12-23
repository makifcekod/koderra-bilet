import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:koderra_bilet/cekirdek/guvenlik.dart';
import 'package:koderra_bilet/cekirdek/hata.dart';
import 'package:koderra_bilet/cekirdek/lisans.dart';
import 'package:koderra_bilet/cekirdek/modeller.dart';
import 'package:koderra_bilet/cekirdek/pdf_bilet.dart';
import 'package:koderra_bilet/cekirdek/yerel.dart';

String _b64(String s) => base64Url.encode(utf8.encode(s)).replaceAll('=', '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('anahtar şifreyle sarılır, doğru şifreyle açılır, yanlışla açılmaz', () async {
    final f = Guvenlik.yeniAnahtar();
    final kayit = await Guvenlik.sar(f, 'gizli-sifre');
    expect(await Guvenlik.ac(kayit, 'gizli-sifre'), f);
    expect(() => Guvenlik.ac(kayit, 'yanlis'), throwsA(isA<BiletHata>()));
  });

  test('bilet verisi firma anahtarıyla şifrelenir', () async {
    final f = Guvenlik.yeniAnahtar();
    final s = await Guvenlik.sifrele(f, '{"adSoyad":"Ayşe Yılmaz"}');
    expect(s.startsWith('KDB1.'), isTrue);
    expect(s.contains('Ayşe'), isFalse);
    expect(await Guvenlik.coz(f, s), '{"adSoyad":"Ayşe Yılmaz"}');
    expect(() => Guvenlik.coz(Guvenlik.yeniAnahtar(), s), throwsA(isA<BiletHata>()));
  });

  test('QR imzası: doğru bilet geçer, değiştirilmiş veya başka firmanınki geçmez', () {
    final qa = Guvenlik.qrAnahtari(Guvenlik.yeniAnahtar());
    final qr = Guvenlik.qrUret(qa, 'F0042', 'a1b2c3d4e5f60718293a');
    final q = Guvenlik.qrCoz(qr)!;
    expect(q.firmaKodu, 'F0042');
    expect(Guvenlik.qrDogru(qa, q), isTrue);

    final sahte = Guvenlik.qrCoz(qr.replaceFirst('a1b2', 'a1b3'))!;
    expect(Guvenlik.qrDogru(qa, sahte), isFalse);

    final baskaFirma = Guvenlik.qrAnahtari(Guvenlik.yeniAnahtar());
    expect(Guvenlik.qrDogru(baskaFirma, q), isFalse);

    expect(Guvenlik.qrCoz('https://ornek.com'), isNull);
  });

  test('kurulum kodu gidip gelir', () {
    const k = KurulumKodu('koderra', 'koderra-bilet-veri', 'github_pat_ornek', 'F0042');
    final c = KurulumKodu.coz(k.metin);
    expect([c.sahip, c.depo, c.token, c.firmaKodu], ['koderra', 'koderra-bilet-veri', 'github_pat_ornek', 'F0042']);
    expect(() => KurulumKodu.coz('KBK1.bozuk!!'), throwsA(isA<BiletHata>()));
  });

  test('KDR1 lisansı okunur; başka ürünün lisansı reddedilir', () async {
    final bilet = 'KDR1.${_b64(jsonEncode({'no': 'BILET-1', 'urun': 'BILET', 'firma': 'Örnek', 'maks': 12, 'bitis': '2027-12-31'}))}.imza';
    final l = await Lisans.coz(bilet);
    expect(l.maks, 12);
    expect(l.gecerli(DateTime.utc(2027, 12, 31, 12)), isTrue);
    expect(l.gecerli(DateTime.utc(2028, 1, 1, 1)), isFalse);

    final pdks = 'KDR1.${_b64(jsonEncode({'no': 'PDKS-1', 'urun': 'PDKS', 'firma': 'Örnek', 'maks': 10, 'bitis': '2076-12-10'}))}.imza';
    expect(() => Lisans.coz(pdks), throwsA(isA<BiletHata>()));
  });

  test('örnek A4 (2 bilet) ve A5 (1 bilet) PDF üretilir', () async {
    await initializeDateFormatting('tr_TR');
    final qa = Guvenlik.qrAnahtari(Guvenlik.yeniAnahtar());
    const firma = Firma(
      kod: 'F0042',
      ad: 'Örnek Organizasyon Ltd. Şti.',
      aktif: true,
      lisans: Lisans(no: 'BILET-1', urun: 'BILET', firma: 'Örnek', maks: 10, bitis: '2027-12-31'),
      telefon: '0332 000 00 00',
      web: '@ornekorganizasyon',
    );
    final e = Etkinlik(
      id: '20270214-abc',
      ad: 'Sevgililer Günü Gala Konseri',
      tarih: DateTime(2027, 2, 14, 20, 30),
      kapiAcilis: DateTime(2027, 2, 14, 19, 30),
      mekan: 'Konya Kültür Merkezi · Büyük Salon',
      adres: 'Selçuklu, Konya',
      kategoriler: const [
        Kategori(ad: 'VIP', fiyat: 1500, renk: 0xFF7C3AED),
        Kategori(ad: 'Tribün', fiyat: 650, renk: 0xFF14B8A6),
      ],
    );
    Bilet b(String id, String kat, String koltuk, String ad, double fiyat) => Bilet(
        id: id, parti: 'p', kategori: kat, koltuk: koltuk, adSoyad: ad, fiyat: fiyat, olusturan: 'op', olusturma: '');
    final biletler = [
      BaskiBileti(b('7f3c9a2e1b444c8e9d0a', 'VIP', 'A-12', 'Ayşe Yılmaz', 1500), Guvenlik.qrUret(qa, 'F0042', '7f3c9a2e1b444c8e9d0a'), 1),
      BaskiBileti(b('91ce07d2aa5b4f13b6e2', 'Tribün', 'T-148', '', 650), Guvenlik.qrUret(qa, 'F0042', '91ce07d2aa5b4f13b6e2'), 2),
    ];
    Directory('build').createSync(recursive: true);
    for (final (f, ad) in [(BaskiFormati.a4Ikili, 'ornek_a4_2li.pdf'), (BaskiFormati.a5Tekli, 'ornek_a5.pdf')]) {
      final pdf = await BiletPdf.olustur(firma: firma, logo: null, etkinlik: e, biletler: biletler, format: f);
      File('build/$ad').writeAsBytesSync(pdf);
      expect(pdf.length, greaterThan(5000));
    }
  });
}
