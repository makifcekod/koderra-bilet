/// Kullanıcıya gösterilebilir hata.
class BiletHata implements Exception {
  final String mesaj;
  final bool baglantiHatasi;
  final bool cakisma;
  const BiletHata(this.mesaj, {this.baglantiHatasi = false, this.cakisma = false});

  @override
  String toString() => mesaj;
}

String hataMetni(Object e) => e is BiletHata ? e.mesaj : 'Beklenmeyen hata: $e';
