import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'guvenlik.dart';
import 'hata.dart';

/// Bu cihazdaki ayarlar: depo bağlantısı, son firma kodu, cihaz kimliği.
class Yerel {
  final String sahip;
  final String depo;
  final String token;
  final String firmaKodu;
  final String sonKullanici;
  final String cihazId;

  const Yerel({
    this.sahip = '',
    this.depo = '',
    this.token = '',
    this.firmaKodu = '',
    this.sonKullanici = '',
    required this.cihazId,
  });

  bool get bagli => sahip.isNotEmpty && depo.isNotEmpty && token.isNotEmpty;

  static Future<Yerel> oku() async {
    final p = await SharedPreferences.getInstance();
    var cihaz = p.getString('cihazId') ?? '';
    if (cihaz.isEmpty) {
      cihaz = Guvenlik.yeniId(8);
      await p.setString('cihazId', cihaz);
    }
    return Yerel(
      sahip: p.getString('sahip') ?? '',
      depo: p.getString('depo') ?? '',
      token: p.getString('token') ?? '',
      firmaKodu: p.getString('firmaKodu') ?? '',
      sonKullanici: p.getString('sonKullanici') ?? '',
      cihazId: cihaz,
    );
  }

  static Future<void> depoKaydet(String sahip, String depo, String token, {String? firmaKodu}) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('sahip', sahip.trim());
    await p.setString('depo', depo.trim());
    await p.setString('token', token.trim());
    if (firmaKodu != null) await p.setString('firmaKodu', firmaKodu);
  }

  static Future<void> girisHatirla(String firmaKodu, String kadi) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('firmaKodu', firmaKodu);
    await p.setString('sonKullanici', kadi);
  }

  static Future<void> baglantiyiSil() async {
    final p = await SharedPreferences.getInstance();
    for (final k in ['sahip', 'depo', 'token', 'firmaKodu', 'sonKullanici']) {
      await p.remove(k);
    }
  }
}

/// Cihaz kurulum kodu: KBK1.<base64url(JSON {o, r, t, f})>
/// Firma yöneticisi panelden üretir; telefon QR olarak okutur,
/// Windows'ta metin olarak yapıştırılır.
class KurulumKodu {
  final String sahip;
  final String depo;
  final String token;
  final String firmaKodu;
  const KurulumKodu(this.sahip, this.depo, this.token, this.firmaKodu);

  String get metin =>
      'KBK1.${base64Url.encode(utf8.encode(jsonEncode({'o': sahip, 'r': depo, 't': token, 'f': firmaKodu})))}';

  static KurulumKodu coz(String ham) {
    final t = ham.trim();
    if (!t.startsWith('KBK1.')) throw const BiletHata('Bu bir Koderra Bilet kurulum kodu değil.');
    try {
      var b = t.substring(5);
      while (b.length % 4 != 0) {
        b += '=';
      }
      final j = jsonDecode(utf8.decode(base64Url.decode(b))) as Map<String, dynamic>;
      return KurulumKodu(j['o'] as String, j['r'] as String, j['t'] as String, j['f'] as String? ?? '');
    } catch (_) {
      throw const BiletHata('Kurulum kodu bozuk.');
    }
  }
}
