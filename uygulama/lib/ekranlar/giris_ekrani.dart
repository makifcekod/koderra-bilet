import 'package:material_ui/material_ui.dart';

import '../arayuz/ortak.dart';
import '../cekirdek/sabitler.dart';
import '../main.dart';

/// Tek giriş ekranı: firma kodu + kullanıcı adı + şifre.
/// Rol (süper yönetici, firma yöneticisi, bilet operatörü, kapı görevlisi)
/// ve firma, giriş yapılan hesaptan tanınır.
class GirisEkrani extends StatefulWidget {
  final UygulamaDurumu durum;
  const GirisEkrani({super.key, required this.durum});

  @override
  State<GirisEkrani> createState() => _GirisEkraniState();
}

class _GirisEkraniState extends State<GirisEkrani> {
  late final _firma = TextEditingController(text: widget.durum.yerel.firmaKodu);
  late final _kadi = TextEditingController(text: widget.durum.yerel.sonKullanici);
  final _sifre = TextEditingController();
  final _ad = TextEditingController();
  final _sifre2 = TextEditingController();
  bool? _kurulu;

  @override
  void initState() {
    super.initState();
    widget.durum.servis!.kuruluMu().then((v) {
      if (mounted) setState(() => _kurulu = v);
    }).catchError((Object e) {
      if (mounted) setState(() => _kurulu = true);
    });
  }

  Future<void> _giris() async {
    final s = widget.durum.servis!;
    final o = await islem(context, () => s.giris(_firma.text, _kadi.text, _sifre.text));
    if (o != null) {
      _sifre.clear();
      widget.durum.girisYapildi();
    }
  }

  Future<void> _ilkKurulum() async {
    if (_sifre.text != _sifre2.text) {
      bildir(context, 'Şifreler aynı değil.', hata: true);
      return;
    }
    final s = widget.durum.servis!;
    final ok = await islem(context, () async {
      await s.ilkKurulum(kadi: _kadi.text, adSoyad: _ad.text, sifre: _sifre.text);
      return true;
    }, basari: 'Kurulum tamamlandı. Süper yönetici olarak giriş yapın.');
    if (ok == true && mounted) {
      setState(() {
        _kurulu = true;
        _firma.text = Koderra.yonetimKodu;
      });
    }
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
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(children: [
                const BiletIkonu(boyut: 72),
                const SizedBox(height: 12),
                const Text(Koderra.urunAdi,
                    style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: _kurulu == null
                        ? const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
                        : _kurulu!
                            ? _girisFormu()
                            : _kurulumFormu(),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () async {
                    if (await onayla(context, 'Bağlantıyı kaldır',
                        'Bu cihazın depo bağlantısı silinecek. Yeniden bağlanmak için kurulum kodu gerekir.')) {
                      await widget.durum.baglantiyiKaldir();
                    }
                  },
                  child: Text('Bağlı depo: ${widget.durum.yerel.sahip}/${widget.durum.yerel.depo}  ·  bağlantıyı kaldır',
                      style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ),
                const KoderraImza(acik: true),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _girisFormu() => AutofillGroup(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Giriş', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          TextField(
            controller: _firma,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Firma kodu', prefixIcon: Icon(Icons.apartment)),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _kadi,
            autofillHints: const [AutofillHints.username],
            decoration: const InputDecoration(labelText: 'Kullanıcı adı', prefixIcon: Icon(Icons.person)),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _sifre,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Şifre', prefixIcon: Icon(Icons.lock)),
            onSubmitted: (_) => _giris(),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _giris, child: const Text('Giriş yap')),
          const SizedBox(height: 10),
          const Text(
            'Firma yöneticisi, bilet operatörü ve kapı görevlisi aynı uygulamayı kullanır; '
            'yetkiniz hesabınızdan tanınır. Kapı görevlisi yalnızca Android telefondan giriş yapar.',
            style: TextStyle(fontSize: 12, color: KoderraRenk.gri),
          ),
        ]),
      );

  Widget _kurulumFormu() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('İlk kurulum', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('Depo boş. Koderra süper yönetici hesabını oluşturun. '
            'Bu hesap firmaları açar ve lisanslarını yönetir. Şifre kaybolursa firma anahtarlarına erişilemez.'),
        const SizedBox(height: 16),
        TextField(controller: _ad, decoration: const InputDecoration(labelText: 'Ad soyad')),
        const SizedBox(height: 10),
        TextField(controller: _kadi, decoration: const InputDecoration(labelText: 'Kullanıcı adı')),
        const SizedBox(height: 10),
        TextField(controller: _sifre, obscureText: true, decoration: const InputDecoration(labelText: 'Şifre (en az 8)')),
        const SizedBox(height: 10),
        TextField(controller: _sifre2, obscureText: true, decoration: const InputDecoration(labelText: 'Şifre tekrar')),
        const SizedBox(height: 16),
        FilledButton(onPressed: _ilkKurulum, child: const Text('Kurulumu tamamla')),
      ]);
}
