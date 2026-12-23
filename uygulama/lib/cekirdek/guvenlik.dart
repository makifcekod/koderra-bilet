import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as c;
import 'package:cryptography/cryptography.dart';

import 'hata.dart';

/// Şifreleme ve QR imzası.
///
/// * Ana anahtar (M): yalnızca Koderra süper yöneticisinde. Her firmanın veri
///   anahtarı depoda M ile şifreli durur.
/// * Firma anahtarı (F): her firma için 32 bayt. Firma kullanıcılarının kaydında
///   kendi şifrelerinden (PBKDF2) türetilen anahtarla sarılı durur.
/// * QR anahtarı: HMAC-SHA256(F, "koderra-bilet-qr"). Biletin QR imzası bununla atılır.
class Guvenlik {
  Guvenlik._();

  static final Random _r = Random.secure();
  static final AesGcm _aes = AesGcm.with256bits();
  static const String _onek = 'KDB1.';

  static List<int> rastgele(int n) => List<int>.generate(n, (_) => _r.nextInt(256));

  static String hex(List<int> b) => b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();

  static String yeniId([int bayt = 8]) => hex(rastgele(bayt));
  static String yeniTuz() => base64.encode(rastgele(16));
  static List<int> yeniAnahtar() => rastgele(32);

  static Future<List<int>> sifredenAnahtar(String sifre, String tuz) async {
    final pbkdf2 = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 60000, bits: 256);
    final k = await pbkdf2.deriveKeyFromPassword(password: sifre, nonce: base64.decode(tuz));
    return k.extractBytes();
  }

  static Future<String> sifreleBayt(List<int> anahtar, List<int> veri) async {
    final kutu = await _aes.encrypt(veri, secretKey: SecretKey(anahtar), nonce: _aes.newNonce());
    final b = BytesBuilder(copy: false)
      ..add(kutu.nonce)
      ..add(kutu.cipherText)
      ..add(kutu.mac.bytes);
    return '$_onek${base64.encode(b.toBytes())}';
  }

  static Future<List<int>> cozBayt(List<int> anahtar, String metin) async {
    final t = metin.trim();
    if (!t.startsWith(_onek)) throw const BiletHata('Şifreli veri biçimi tanınmadı.');
    final b = base64.decode(t.substring(_onek.length));
    if (b.length < 12 + 16) throw const BiletHata('Şifreli veri bozuk.');
    final kutu = SecretBox(b.sublist(12, b.length - 16),
        nonce: b.sublist(0, 12), mac: Mac(b.sublist(b.length - 16)));
    try {
      return await _aes.decrypt(kutu, secretKey: SecretKey(anahtar));
    } on SecretBoxAuthenticationError {
      throw const BiletHata('Şifre çözülemedi (anahtar yanlış).');
    }
  }

  static Future<String> sifrele(List<int> anahtar, String metin) =>
      sifreleBayt(anahtar, utf8.encode(metin));

  static Future<String> coz(List<int> anahtar, String metin) async =>
      utf8.decode(await cozBayt(anahtar, metin));

  /// Bir anahtarı şifreyle sarar: {tuz, sarili}.
  static Future<Map<String, String>> sar(List<int> anahtar, String sifre) async {
    final tuz = yeniTuz();
    final k = await sifredenAnahtar(sifre, tuz);
    return {'tuz': tuz, 'sarili': await sifreleBayt(k, anahtar)};
  }

  /// Şifreyle sarılmış anahtarı açar; şifre yanlışsa hata.
  static Future<List<int>> ac(Map<String, dynamic> kayit, String sifre) async {
    final k = await sifredenAnahtar(sifre, kayit['tuz'] as String);
    try {
      return await cozBayt(k, kayit['sarili'] as String);
    } on BiletHata {
      throw const BiletHata('Kullanıcı adı veya şifre hatalı.');
    }
  }

  // ------------------------------------------------------------------ QR

  static List<int> qrAnahtari(List<int> firmaAnahtari) =>
      c.Hmac(c.sha256, firmaAnahtari).convert(utf8.encode('koderra-bilet-qr')).bytes;

  static String _imza(List<int> qrAnahtar, String fk, String bid) {
    final d = c.Hmac(c.sha256, qrAnahtar).convert(utf8.encode('$fk.$bid')).bytes;
    return base64Url.encode(d.sublist(0, 16)).replaceAll('=', '');
  }

  /// QR içeriği: KB1.<firma_kodu>.<bilet_id>.<imza>
  static String qrUret(List<int> qrAnahtar, String fk, String bid) =>
      'KB1.$fk.$bid.${_imza(qrAnahtar, fk, bid)}';

  static QrIcerik? qrCoz(String ham) {
    final p = ham.trim().split('.');
    if (p.length != 4 || p[0] != 'KB1') return null;
    return QrIcerik(p[1], p[2], p[3]);
  }

  static bool qrDogru(List<int> qrAnahtar, QrIcerik q) {
    final beklenen = _imza(qrAnahtar, q.firmaKodu, q.biletId);
    if (beklenen.length != q.imza.length) return false;
    var fark = 0;
    for (var i = 0; i < beklenen.length; i++) {
      fark |= beklenen.codeUnitAt(i) ^ q.imza.codeUnitAt(i);
    }
    return fark == 0;
  }
}

class QrIcerik {
  final String firmaKodu;
  final String biletId;
  final String imza;
  const QrIcerik(this.firmaKodu, this.biletId, this.imza);
}
