import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'hata.dart';
import 'sabitler.dart';

/// Koderra lisans anahtarı (diğer Koderra programlarıyla aynı biçim):
/// KDR1.<base64url(JSON)>.<base64url(imza)>
/// JSON: {"no":"BILET-20261223-0001","urun":"BILET","firma":"...","maks":10,"bitis":"2027-12-31"}
class Lisans {
  final String no;
  final String urun;
  final String firma;
  final int maks;
  final String bitis; // YYYY-AA-GG
  final String anahtar;

  const Lisans({
    required this.no,
    required this.urun,
    required this.firma,
    required this.maks,
    required this.bitis,
    this.anahtar = '',
  });

  bool gecerli(DateTime simdi) {
    final b = DateTime.tryParse(bitis);
    if (b == null) return false;
    return !simdi.isAfter(DateTime.utc(b.year, b.month, b.day, 23, 59, 59));
  }

  Map<String, dynamic> toJson() =>
      {'no': no, 'urun': urun, 'firma': firma, 'maks': maks, 'bitis': bitis, 'anahtar': anahtar};

  factory Lisans.fromJson(Map<String, dynamic> j) => Lisans(
        no: j['no'] as String? ?? '',
        urun: j['urun'] as String? ?? Koderra.urunKodu,
        firma: j['firma'] as String? ?? '',
        maks: (j['maks'] as num?)?.toInt() ?? 5,
        bitis: j['bitis'] as String? ?? '',
        anahtar: j['anahtar'] as String? ?? '',
      );

  static String _b64(String s) {
    var t = s.replaceAll('-', '+').replaceAll('_', '/');
    while (t.length % 4 != 0) {
      t += '=';
    }
    return t;
  }

  /// KDR1 anahtarını çözer. Açık anahtar tanımlıysa Ed25519 imzasını denetler.
  static Future<Lisans> coz(String anahtar) async {
    final p = anahtar.trim().split('.');
    if (p.length != 3 || p[0] != 'KDR1') {
      throw const BiletHata('Lisans anahtarı KDR1 biçiminde değil.');
    }
    Map<String, dynamic> j;
    try {
      j = jsonDecode(utf8.decode(base64.decode(_b64(p[1])))) as Map<String, dynamic>;
    } catch (_) {
      throw const BiletHata('Lisans anahtarı okunamadı.');
    }
    if (Koderra.lisansAcikAnahtar.isNotEmpty) {
      final ok = await Ed25519().verify(
        utf8.encode('${p[0]}.${p[1]}'),
        signature: Signature(base64.decode(_b64(p[2])),
            publicKey: SimplePublicKey(base64.decode(Koderra.lisansAcikAnahtar),
                type: KeyPairType.ed25519)),
      );
      if (!ok) throw const BiletHata('Lisans imzası geçersiz.');
    }
    final l = Lisans.fromJson({...j, 'anahtar': anahtar.trim()});
    if (l.urun != Koderra.urunKodu) {
      throw BiletHata('Bu lisans "${l.urun}" ürünü için; Koderra Bilet lisansı gerekli.');
    }
    return l;
  }
}
