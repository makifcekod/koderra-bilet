import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'hata.dart';

class DepoDosya {
  final String icerik;
  final String sha;
  const DepoDosya(this.icerik, this.sha);
}

class DepoOge {
  final String ad;
  final String yol;
  final String sha;
  final bool klasor;
  const DepoOge(this.ad, this.yol, this.sha, this.klasor);
}

class _Onbellek<T> {
  final String etag;
  final T deger;
  _Onbellek(this.etag, this.deger);
}

/// GitHub deposunu sunucusuz veritabanı olarak kullanan katman
/// (Koderra Destek / PDKS ile aynı yaklaşım). Contents API ile okur/yazar,
/// ETag önbelleği kullanır; 304 yanıtları GitHub istek kotasından düşmez.
class GithubDepo {
  final String sahip;
  final String depo;
  final String token;

  final http.Client _istemci = http.Client();
  final Map<String, _Onbellek<DepoDosya>> _dosyaOnbellek = {};
  final Map<String, _Onbellek<List<DepoOge>>> _listeOnbellek = {};
  final Map<String, List<int>> _blobOnbellek = {};

  DateTime? _sunucuZamani;
  DateTime? _sunucuOkumaYerel;

  GithubDepo({required this.sahip, required this.depo, required this.token});

  Map<String, String> get _basliklar => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'User-Agent': 'Koderra-Bilet',
      };

  Uri _icerikUri(String yol) =>
      Uri.https('api.github.com', '/repos/$sahip/$depo/contents/$yol');

  void _saatAl(http.BaseResponse r) {
    final d = r.headers['date'];
    if (d == null) return;
    try {
      _sunucuZamani = HttpDate.parse(d).toUtc();
      _sunucuOkumaYerel = DateTime.now();
    } catch (_) {}
  }

  /// GitHub sunucu saatine göre şimdiki zaman (UTC). Telefon saati
  /// değiştirilerek kapı açılış kontrolü atlatılamaz.
  DateTime get simdi {
    final s = _sunucuZamani;
    final y = _sunucuOkumaYerel;
    if (s == null || y == null) return DateTime.now().toUtc();
    return s.add(DateTime.now().difference(y));
  }

  Future<http.Response> _istek(Future<http.Response> Function() f) async {
    try {
      final r = await f().timeout(const Duration(seconds: 20));
      _saatAl(r);
      return r;
    } on SocketException {
      throw const BiletHata('İnternet bağlantısı yok.', baglantiHatasi: true);
    } on TimeoutException {
      throw const BiletHata('Sunucu yanıt vermedi (zaman aşımı).', baglantiHatasi: true);
    } on http.ClientException {
      throw const BiletHata('Sunucuya ulaşılamadı.', baglantiHatasi: true);
    } on HandshakeException {
      throw const BiletHata('Güvenli bağlantı kurulamadı.', baglantiHatasi: true);
    }
  }

  Never _hata(http.Response r) {
    String mesaj = '';
    try {
      mesaj = (jsonDecode(r.body) as Map)['message']?.toString() ?? '';
    } catch (_) {}
    switch (r.statusCode) {
      case 401:
        throw const BiletHata('GitHub erişim anahtarı (token) geçersiz veya süresi dolmuş.');
      case 403:
      case 429:
        if (mesaj.toLowerCase().contains('rate limit')) {
          throw const BiletHata('GitHub istek sınırına ulaşıldı. Birkaç dakika sonra tekrar deneyin.');
        }
        throw const BiletHata('Bu depoya yazma izni yok (Contents: Read and write gerekli).');
      case 404:
        throw const BiletHata('Depo bulunamadı ya da token bu depoya erişemiyor.');
      case 409:
        throw const BiletHata('Kayıt aynı anda değişti, tekrar deneniyor.', cakisma: true);
      case 422:
        if (mesaj.contains('sha')) {
          throw const BiletHata('Kayıt aynı anda değişti, tekrar deneniyor.', cakisma: true);
        }
        throw BiletHata('GitHub isteği reddetti: $mesaj');
      default:
        throw BiletHata('GitHub hatası (${r.statusCode}) $mesaj');
    }
  }

  /// Bağlantıyı, yazma iznini ve deponun gizli olduğunu doğrular.
  Future<void> baglantiTest() async {
    final r = await _istek(() => _istemci.get(
        Uri.https('api.github.com', '/repos/$sahip/$depo'),
        headers: _basliklar));
    if (r.statusCode != 200) _hata(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final izin = (j['permissions'] as Map?)?.cast<String, dynamic>();
    if (izin != null && izin['push'] != true) {
      throw const BiletHata('Token bu depoyu okuyabiliyor ama yazamıyor.');
    }
    if (j['private'] != true) {
      throw const BiletHata('Güvenlik için depo GİZLİ (private) olmalı.');
    }
  }

  /// Metin dosyası okur; yoksa null.
  Future<DepoDosya?> oku(String yol) async {
    final eski = _dosyaOnbellek[yol];
    final h = Map<String, String>.from(_basliklar);
    if (eski != null) h['If-None-Match'] = eski.etag;
    final r = await _istek(() => _istemci.get(_icerikUri(yol), headers: h));
    if (r.statusCode == 304 && eski != null) return eski.deger;
    if (r.statusCode == 404) {
      _dosyaOnbellek.remove(yol);
      return null;
    }
    if (r.statusCode != 200) _hata(r);
    final j = jsonDecode(r.body);
    if (j is! Map) throw const BiletHata('Beklenmeyen depo yanıtı.');
    final sha = j['sha'] as String? ?? '';
    final ham = (j['content'] as String? ?? '').replaceAll('\n', '');
    String icerik;
    if (ham.isEmpty && (j['size'] as num? ?? 0) > 0) {
      icerik = utf8.decode(await _hamOku(yol), allowMalformed: true);
    } else {
      icerik = utf8.decode(base64.decode(ham), allowMalformed: true);
    }
    final dosya = DepoDosya(icerik, sha);
    final etag = r.headers['etag'];
    if (etag != null) _dosyaOnbellek[yol] = _Onbellek(etag, dosya);
    return dosya;
  }

  Future<List<int>> _hamOku(String yol) async {
    final h = Map<String, String>.from(_basliklar);
    h['Accept'] = 'application/vnd.github.raw+json';
    final r = await _istek(() => _istemci.get(_icerikUri(yol), headers: h));
    if (r.statusCode != 200) _hata(r);
    return r.bodyBytes;
  }

  /// İkili dosya okur (logo); yoksa null.
  Future<List<int>?> okuBayt(String yol) async {
    final h = Map<String, String>.from(_basliklar);
    h['Accept'] = 'application/vnd.github.raw+json';
    final r = await _istek(() => _istemci.get(_icerikUri(yol), headers: h));
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) _hata(r);
    return r.bodyBytes;
  }

  Future<http.Response> _put(String yol, List<int> bayt, String mesaj, String? sha) {
    final govde = <String, dynamic>{
      'message': mesaj,
      'content': base64.encode(bayt),
      'committer': {'name': 'Koderra Bilet', 'email': 'bilet@koderra.local'},
    };
    if (sha != null && sha.isNotEmpty) govde['sha'] = sha;
    return _istek(() => _istemci.put(_icerikUri(yol),
        headers: {..._basliklar, 'Content-Type': 'application/json'},
        body: jsonEncode(govde)));
  }

  /// Dosya yazar (sha verilirse günceller); yeni sha döner.
  Future<String> yaz(String yol, String icerik, {String? sha, required String mesaj}) =>
      yazBayt(yol, utf8.encode(icerik), sha: sha, mesaj: mesaj);

  Future<String> yazBayt(String yol, List<int> bayt, {String? sha, required String mesaj}) async {
    final r = await _put(yol, bayt, mesaj, sha);
    _dosyaOnbellek.remove(yol);
    if (r.statusCode != 200 && r.statusCode != 201) _hata(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return ((j['content'] as Map?)?['sha'] as String?) ?? '';
  }

  /// "Dosya yoksa oluştur" — tek seferlik kullanımın temeli.
  /// true: dosya bu çağrıyla oluşturuldu. false: dosya zaten vardı (HTTP 422).
  /// Dal aynı anda değiştiyse (409) birkaç kez yeniden dener.
  Future<bool> olustur(String yol, String icerik, {required String mesaj}) async {
    for (var deneme = 0; deneme < 4; deneme++) {
      final r = await _put(yol, utf8.encode(icerik), mesaj, null);
      if (r.statusCode == 201 || r.statusCode == 200) return true;
      if (r.statusCode == 422) return false;
      if (r.statusCode == 409) {
        await Future<void>.delayed(Duration(milliseconds: 250 + deneme * 400));
        continue;
      }
      _hata(r);
    }
    throw const BiletHata('Kayıt yazılamadı, tekrar okutun.');
  }

  /// Klasör içeriği (ETag önbellekli; değişmediyse istek kotası harcanmaz).
  Future<List<DepoOge>> listele(String klasor) async {
    final eski = _listeOnbellek[klasor];
    final h = Map<String, String>.from(_basliklar);
    if (eski != null) h['If-None-Match'] = eski.etag;
    final r = await _istek(() => _istemci.get(_icerikUri(klasor), headers: h));
    if (r.statusCode == 304 && eski != null) return eski.deger;
    if (r.statusCode == 404) {
      _listeOnbellek.remove(klasor);
      return const [];
    }
    if (r.statusCode != 200) _hata(r);
    final j = jsonDecode(r.body);
    if (j is! List) return const [];
    final liste = j
        .whereType<Map>()
        .map((e) => DepoOge(e['name'] as String, e['path'] as String,
            e['sha'] as String? ?? '', e['type'] == 'dir'))
        .toList();
    final etag = r.headers['etag'];
    if (etag != null) _listeOnbellek[klasor] = _Onbellek(etag, liste);
    return liste;
  }

  /// Bir klasörün altındaki tüm dosyalar (göreli yol -> blob sha), tek istekte.
  /// Contents API'nin 1000 dosya sınırına takılmaz.
  Future<Map<String, String>> altAgac(String klasor) async {
    final i = klasor.lastIndexOf('/');
    final ust = i < 0 ? '' : klasor.substring(0, i);
    final ad = i < 0 ? klasor : klasor.substring(i + 1);
    final oge = (await listele(ust)).where((e) => e.klasor && e.ad == ad).firstOrNull;
    if (oge == null) return {};
    final r = await _istek(() => _istemci.get(
        Uri.https('api.github.com', '/repos/$sahip/$depo/git/trees/${oge.sha}', {'recursive': '1'}),
        headers: _basliklar));
    if (r.statusCode == 404) return {};
    if (r.statusCode != 200) _hata(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final m = <String, String>{};
    for (final e in (j['tree'] as List? ?? const [])) {
      if (e is Map && e['type'] == 'blob') m[e['path'] as String] = e['sha'] as String;
    }
    return m;
  }

  /// Blob içeriği. Bloblar değişmez; kalıcı olarak önbelleğe alınır.
  Future<String> blob(String sha) async {
    final o = _blobOnbellek[sha];
    if (o != null) return utf8.decode(o);
    final r = await _istek(() => _istemci.get(
        Uri.https('api.github.com', '/repos/$sahip/$depo/git/blobs/$sha'),
        headers: _basliklar));
    if (r.statusCode != 200) _hata(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final b = base64.decode((j['content'] as String? ?? '').replaceAll('\n', ''));
    _blobOnbellek[sha] = b;
    return utf8.decode(b);
  }

  Future<void> sil(String yol, String sha, {required String mesaj}) async {
    final r = await _istek(() => _istemci.delete(_icerikUri(yol),
        headers: {..._basliklar, 'Content-Type': 'application/json'},
        body: jsonEncode({'message': mesaj, 'sha': sha})));
    _dosyaOnbellek.remove(yol);
    if (r.statusCode != 200 && r.statusCode != 404) _hata(r);
  }

  Future<dynamic> jsonOku(String yol) async {
    final d = await oku(yol);
    if (d == null || d.icerik.trim().isEmpty) return null;
    try {
      return jsonDecode(d.icerik);
    } catch (_) {
      throw BiletHata('Depodaki $yol dosyası bozuk.');
    }
  }

  Future<void> jsonYaz(String yol, Object deger, {required String mesaj}) async {
    final d = await oku(yol);
    await yaz(yol, const JsonEncoder.withIndent('  ').convert(deger), sha: d?.sha, mesaj: mesaj);
  }

  /// Oku-değiştir-yaz; çakışmada otomatik tekrar dener.
  Future<T> guncelleJson<T>(String yol, T Function(dynamic mevcut) degistir,
      {required String mesaj}) async {
    BiletHata? son;
    for (var deneme = 0; deneme < 5; deneme++) {
      final d = await oku(yol);
      dynamic mevcut;
      if (d != null && d.icerik.trim().isNotEmpty) mevcut = jsonDecode(d.icerik);
      final yeni = degistir(mevcut);
      try {
        await yaz(yol, const JsonEncoder.withIndent('  ').convert(yeni), sha: d?.sha, mesaj: mesaj);
        return yeni;
      } on BiletHata catch (e) {
        if (!e.cakisma) rethrow;
        son = e;
        _dosyaOnbellek.remove(yol);
        await Future<void>.delayed(Duration(milliseconds: 300 + deneme * 500));
      }
    }
    throw son ?? const BiletHata('Kayıt yazılamadı.');
  }

  void kapat() => _istemci.close();
}
