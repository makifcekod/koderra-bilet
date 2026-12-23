import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../arayuz/hesap.dart';
import '../arayuz/ortak.dart';
import '../cekirdek/hata.dart';
import '../cekirdek/modeller.dart';
import '../cekirdek/servis.dart';
import '../main.dart';

/// Kapı görevlisi (yalnızca Android): etkinlik seçer, QR okutur.
/// Bilet listesi, arama veya elle numara girişi yoktur; doğrulamanın tek yolu QR'dır.
class KapiEkrani extends StatefulWidget {
  final UygulamaDurumu durum;
  const KapiEkrani({super.key, required this.durum});

  @override
  State<KapiEkrani> createState() => _KapiEkraniState();
}

class _KapiEkraniState extends State<KapiEkrani> {
  late Future<List<Etkinlik>> _liste = _getir();

  Future<List<Etkinlik>> _getir() async {
    final tum = await widget.durum.servis!.etkinlikler();
    final dun = DateTime.now().subtract(const Duration(days: 1));
    final liste = tum.where((e) => !e.kapali && e.tarih.isAfter(dun)).toList()
      ..sort((a, b) => a.tarih.compareTo(b.tarih));
    return liste;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.durum.servis!;
    final f = DateFormat('d MMMM EEEE · HH:mm', 'tr_TR');
    return Scaffold(
      appBar: AppBar(
        title: Text(s.oturum!.firma?.ad ?? 'Kapı kontrolü'),
        actions: [HesapMenusu(durum: widget.durum)],
      ),
      body: Yukleyici<List<Etkinlik>>(
        gelecek: _liste,
        yenile: () => setState(() => _liste = _getir()),
        icerik: (liste) => liste.isEmpty
            ? BosDurum(
                ikon: Icons.event_busy,
                metin: 'Bugün veya ileri tarihte açık etkinlik yok.',
                eylem: OutlinedButton(onPressed: () => setState(() => _liste = _getir()), child: const Text('Yenile')),
              )
            : ListView(padding: const EdgeInsets.all(16), children: [
                const Text('Kontrol edeceğiniz etkinliği seçin',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                for (final e in liste)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(14),
                        leading: const CircleAvatar(
                          radius: 26,
                          backgroundColor: KoderraRenk.turkuaz,
                          child: Icon(Icons.qr_code_scanner, color: Colors.white),
                        ),
                        title: Text(e.ad, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        subtitle: Text('${f.format(e.tarih)}\n${e.mekan}'),
                        isThreeLine: true,
                        onTap: () => Navigator.push(
                            context, MaterialPageRoute(builder: (_) => KapiTarayici(kontrol: s.kapiKontrol(e)))),
                      ),
                    ),
                  ),
                const Center(child: KoderraImza()),
              ]),
      ),
    );
  }
}

class KapiTarayici extends StatefulWidget {
  final KapiKontrol kontrol;
  const KapiTarayici({super.key, required this.kontrol});

  @override
  State<KapiTarayici> createState() => _KapiTarayiciState();
}

class _KapiTarayiciState extends State<KapiTarayici> {
  final _kamera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _hazir = false;
  String? _yuklemeHatasi;
  bool _isleniyor = false;
  String _sonQr = '';
  DateTime _sonZaman = DateTime.fromMillisecondsSinceEpoch(0);
  DogrulamaSonucu? _sonuc;
  Timer? _sayac;

  KapiKontrol get k => widget.kontrol;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      await k.yukle();
      if (mounted) setState(() => _hazir = true);
    } catch (e) {
      if (mounted) setState(() => _yuklemeHatasi = hataMetni(e));
    }
  }

  @override
  void dispose() {
    _sayac?.cancel();
    _kamera.dispose();
    super.dispose();
  }

  Future<void> _okundu(BarcodeCapture c) async {
    if (!_hazir || _isleniyor || _sonuc != null) return;
    final ham = c.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
    if (ham == null) return;
    // Aynı QR kameranın önünde kalırsa 3 sn içinde tekrar gönderilmez.
    if (ham == _sonQr && DateTime.now().difference(_sonZaman).inSeconds < 3) return;
    _sonQr = ham;
    _sonZaman = DateTime.now();
    setState(() => _isleniyor = true);
    final r = await k.dogrula(ham);
    if (!mounted) return;
    if (r.olumlu) {
      HapticFeedback.mediumImpact();
      SystemSound.play(SystemSoundType.click);
    } else {
      HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
    }
    setState(() {
      _isleniyor = false;
      _sonuc = r;
    });
    _sayac?.cancel();
    _sayac = Timer(Duration(milliseconds: r.olumlu ? 1800 : 3000), () {
      if (mounted) setState(() => _sonuc = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final e = k.etkinlik;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(e.ad, style: const TextStyle(fontSize: 16)),
          Text('İçeride ${k.iceride} / ${k.toplam}', style: const TextStyle(fontSize: 12.5, color: Colors.white70)),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.flashlight_on), onPressed: () => _kamera.toggleTorch(), tooltip: 'Fener'),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _yukle, tooltip: 'Bilet listesini yenile'),
        ],
      ),
      body: _yuklemeHatasi != null
          ? BosDurum(ikon: Icons.cloud_off, metin: _yuklemeHatasi!, eylem: OutlinedButton(onPressed: _yukle, child: const Text('Tekrar dene')))
          : Stack(fit: StackFit.expand, children: [
              MobileScanner(controller: _kamera, onDetect: _okundu),
              Center(
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white70, width: 3),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              if (!_hazir || _isleniyor)
                Container(color: Colors.black45, child: const Center(child: CircularProgressIndicator(color: Colors.white))),
              if (_sonuc != null) _sonucKatmani(_sonuc!),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 24,
                child: Center(
                  child: Text('Bileti QR kodu çerçeveye gelecek şekilde tutun',
                      style: TextStyle(color: Colors.white, fontSize: 14)),
                ),
              ),
            ]),
    );
  }

  Widget _sonucKatmani(DogrulamaSonucu r) {
    final (renk, ikon, baslik) = switch (r.tur) {
      SonucTuru.gecerli => (KoderraRenk.yesil, Icons.check_circle, 'GEÇERLİ'),
      SonucTuru.kullanildi => (KoderraRenk.kirmizi, Icons.block, 'ZATEN KULLANILDI'),
      SonucTuru.sahte => (KoderraRenk.kirmizi, Icons.gpp_bad, 'SAHTE BİLET'),
      SonucTuru.iptal => (KoderraRenk.kirmizi, Icons.cancel, 'İPTAL EDİLMİŞ'),
      SonucTuru.yanlisFirma => (KoderraRenk.kirmizi, Icons.business, 'YANLIŞ FİRMA'),
      SonucTuru.yanlisEtkinlik => (KoderraRenk.kirmizi, Icons.event_busy, 'YANLIŞ ETKİNLİK'),
      SonucTuru.erken => (KoderraRenk.turuncu, Icons.schedule, 'KAPILAR AÇILMADI'),
      SonucTuru.kapali => (KoderraRenk.turuncu, Icons.lock, 'ETKİNLİK KAPALI'),
      SonucTuru.baglanti => (KoderraRenk.turuncu, Icons.wifi_off, 'BAĞLANTI YOK'),
    };
    final b = r.bilet;
    final kat = b == null ? null : k.etkinlik.kategori(b.kategori);
    final saat = DateFormat('HH:mm:ss', 'tr_TR');
    return GestureDetector(
      onTap: () => setState(() => _sonuc = null),
      child: Container(
        color: renk,
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(ikon, color: Colors.white, size: 120),
          const SizedBox(height: 12),
          Text(baslik,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900)),
          const SizedBox(height: 16),
          if (b != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: kat == null ? Colors.white24 : Color(kat.renk),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text(b.kategori.toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 10),
            if (b.koltuk.isNotEmpty)
              Text('Koltuk ${b.koltuk}', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
            if (b.adSoyad.isNotEmpty) Text(b.adSoyad, style: const TextStyle(color: Colors.white, fontSize: 20)),
            Text('No ${b.no}', style: const TextStyle(color: Colors.white70, fontSize: 15)),
          ],
          if (r.ilkGiris != null) ...[
            const SizedBox(height: 14),
            Text('İlk giriş: ${saat.format(r.ilkGiris!.zaman)}\n${r.ilkGiris!.kapi} (${r.ilkGiris!.gorevli})',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
          ],
          if (r.mesaj.isNotEmpty && r.ilkGiris == null) ...[
            const SizedBox(height: 14),
            Text(r.mesaj, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17)),
          ],
          const SizedBox(height: 24),
          const Text('Devam etmek için dokunun', style: TextStyle(color: Colors.white70)),
        ]),
      ),
    );
  }
}
