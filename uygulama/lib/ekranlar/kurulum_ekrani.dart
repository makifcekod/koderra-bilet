import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../arayuz/ortak.dart';
import '../cekirdek/github_depo.dart';
import '../cekirdek/sabitler.dart';
import '../cekirdek/yerel.dart';
import '../main.dart';

/// İlk açılış: cihazı Koderra Bilet deposuna bağlar.
/// Firma cihazları kurulum kodu (QR / metin) ile, Koderra yöneticisi depo bilgisiyle bağlanır.
class KurulumEkrani extends StatefulWidget {
  final UygulamaDurumu durum;
  const KurulumEkrani({super.key, required this.durum});

  @override
  State<KurulumEkrani> createState() => _KurulumEkraniState();
}

class _KurulumEkraniState extends State<KurulumEkrani> {
  final _kod = TextEditingController();
  final _sahip = TextEditingController();
  final _depo = TextEditingController(text: 'koderra-bilet-veri');
  final _token = TextEditingController();
  bool _yonetici = false;

  Future<void> _koddanBaglan(String ham) async {
    await islem(context, () async {
      final k = KurulumKodu.coz(ham);
      await GithubDepo(sahip: k.sahip, depo: k.depo, token: k.token).baglantiTest();
      await Yerel.depoKaydet(k.sahip, k.depo, k.token, firmaKodu: k.firmaKodu);
      await widget.durum.yerelYenile();
    });
  }

  Future<void> _depoyaBaglan() async {
    await islem(context, () async {
      await GithubDepo(sahip: _sahip.text.trim(), depo: _depo.text.trim(), token: _token.text.trim()).baglantiTest();
      await Yerel.depoKaydet(_sahip.text, _depo.text, _token.text, firmaKodu: Koderra.yonetimKodu);
      await widget.durum.yerelYenile();
    });
  }

  Future<void> _qrOkut() async {
    final ham = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const QrOkuyucuSayfasi()));
    if (ham != null && mounted) await _koddanBaglan(ham);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KoderraRenk.lacivert,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(children: [
                const BiletIkonu(boyut: 76),
                const SizedBox(height: 14),
                const Text(Koderra.urunAdi,
                    style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                const Text(Koderra.urunAciklama, style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 22),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: _yonetici ? _yoneticiFormu() : _kodFormu(),
                  ),
                ),
                const KoderraImza(acik: true),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _kodFormu() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Cihazı bağlayın', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('Firma yöneticinizden aldığınız kurulum kodunu okutun veya yapıştırın. '
            'Kod, Firma Ayarları > Cihaz kurulum kodu bölümündedir.'),
        const SizedBox(height: 16),
        if (Platform.isAndroid) ...[
          FilledButton.icon(onPressed: _qrOkut, icon: const Icon(Icons.qr_code_scanner), label: const Text('QR kodu okut')),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _kod,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: 'Kurulum kodu (KBK1...)',
            suffixIcon: IconButton(
              tooltip: 'Yapıştır',
              icon: const Icon(Icons.content_paste),
              onPressed: () async {
                final d = await Clipboard.getData(Clipboard.kTextPlain);
                if (d?.text != null) _kod.text = d!.text!;
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: () => _koddanBaglan(_kod.text), child: const Text('Kodla bağlan')),
        const Divider(height: 32),
        TextButton(
          onPressed: () => setState(() => _yonetici = true),
          child: const Text('Koderra yöneticisiyim: depo bilgisiyle bağlan'),
        ),
      ]);

  Widget _yoneticiFormu() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Koderra depo bağlantısı', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('Koderra yönetim sisteminin GİZLİ GitHub deposu ve '
            '"Contents: Read and write" izinli fine-grained token.'),
        const SizedBox(height: 16),
        TextField(controller: _sahip, decoration: const InputDecoration(labelText: 'GitHub hesabı (sahip)')),
        const SizedBox(height: 10),
        TextField(controller: _depo, decoration: const InputDecoration(labelText: 'Depo adı')),
        const SizedBox(height: 10),
        TextField(controller: _token, obscureText: true, decoration: const InputDecoration(labelText: 'Token')),
        const SizedBox(height: 16),
        FilledButton(onPressed: _depoyaBaglan, child: const Text('Bağlan')),
        TextButton(onPressed: () => setState(() => _yonetici = false), child: const Text('Geri')),
      ]);
}

/// Android kamerasıyla tek bir QR okur ve içeriğini döndürür.
class QrOkuyucuSayfasi extends StatefulWidget {
  final String baslik;
  const QrOkuyucuSayfasi({super.key, this.baslik = 'Kurulum QR kodunu okutun'});

  @override
  State<QrOkuyucuSayfasi> createState() => _QrOkuyucuSayfasiState();
}

class _QrOkuyucuSayfasiState extends State<QrOkuyucuSayfasi> {
  bool _bitti = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.baslik)),
        body: MobileScanner(
          onDetect: (c) {
            if (_bitti) return;
            final v = c.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
            if (v == null) return;
            _bitti = true;
            Navigator.pop(context, v);
          },
        ),
      );
}
