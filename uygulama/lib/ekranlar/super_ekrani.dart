import 'package:material_ui/material_ui.dart';

import '../arayuz/hesap.dart';
import '../arayuz/ortak.dart';
import '../cekirdek/lisans.dart';
import '../cekirdek/modeller.dart';
import '../cekirdek/sabitler.dart';
import '../main.dart';

/// Koderra süper yöneticisi: firmalar, lisanslar, firma yöneticileri.
class SuperEkrani extends StatefulWidget {
  final UygulamaDurumu durum;
  const SuperEkrani({super.key, required this.durum});

  @override
  State<SuperEkrani> createState() => _SuperEkraniState();
}

class _SuperEkraniState extends State<SuperEkrani> {
  late Future<List<Firma>> _firmalar = widget.durum.servis!.firmalar();

  void _yenile() => setState(() => _firmalar = widget.durum.servis!.firmalar());

  @override
  Widget build(BuildContext context) {
    final s = widget.durum.servis!;
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [BiletIkonu(boyut: 28), SizedBox(width: 10), Text('Koderra Bilet · Firmalar')]),
        actions: [
          IconButton(onPressed: _yenile, icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
          HesapMenusu(durum: widget.durum),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          if (await firmaFormu(context, null) == true) _yenile();
        },
        icon: const Icon(Icons.add_business),
        label: const Text('Firma aç'),
      ),
      body: Yukleyici<List<Firma>>(
        gelecek: _firmalar,
        yenile: _yenile,
        icerik: (liste) => liste.isEmpty
            ? const BosDurum(ikon: Icons.apartment, metin: 'Henüz firma yok. "Firma aç" ile ilk firmayı oluşturun.')
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: liste.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final f = liste[i];
                  final gecerli = f.lisans.gecerli(s.simdi);
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: f.aktif ? KoderraRenk.turkuaz : KoderraRenk.gri,
                        child: const Icon(Icons.apartment, color: Colors.white),
                      ),
                      title: Text(f.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${f.kod} · ${f.lisans.maks} kullanıcı · lisans ${f.lisans.bitis}'
                          '${gecerli ? '' : ' (SÜRESİ DOLDU)'}${f.aktif ? '' : ' · ASKIDA'}'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) async {
                          switch (v) {
                            case 'duzenle':
                              if (await firmaFormu(context, f) == true) _yenile();
                            case 'yonetici':
                              await _yoneticiAyarla(f);
                            case 'kod':
                              await kurulumKoduGoster(context, s.firmaKurulumKodu(f.kod), f.ad);
                            case 'kullanicilar':
                              await _kullanicilar(f);
                            case 'askiya':
                              await islem(context, () => s.firmaGuncelle(f.kopya(aktif: !f.aktif)));
                              _yenile();
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'duzenle', child: Text('Firma ve lisans')),
                          const PopupMenuItem(value: 'yonetici', child: Text('Firma yöneticisi ekle / şifre sıfırla')),
                          const PopupMenuItem(value: 'kod', child: Text('Cihaz kurulum kodu')),
                          const PopupMenuItem(value: 'kullanicilar', child: Text('Kullanıcılar')),
                          PopupMenuItem(value: 'askiya', child: Text(f.aktif ? 'Askıya al' : 'Askıdan çıkar')),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _yoneticiAyarla(Firma f) async {
    final kadi = TextEditingController(), ad = TextEditingController(), sifre = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Firma yöneticisi · ${f.ad}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Var olan kullanıcı adı yazılırsa şifresi sıfırlanır.', style: TextStyle(fontSize: 12.5)),
          const SizedBox(height: 10),
          TextField(controller: kadi, decoration: const InputDecoration(labelText: 'Kullanıcı adı')),
          const SizedBox(height: 10),
          TextField(controller: ad, decoration: const InputDecoration(labelText: 'Ad soyad')),
          const SizedBox(height: 10),
          TextField(controller: sifre, obscureText: true, decoration: const InputDecoration(labelText: 'Şifre')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kaydet')),
        ],
      ),
    );
    if (ok == true && mounted) {
      await islem(context, () => widget.durum.servis!.firmaYoneticisiAyarla(f.kod, kadi.text, ad.text, sifre.text),
          basari: 'Firma yöneticisi kaydedildi.');
    }
  }

  Future<void> _kullanicilar(Firma f) async {
    final liste = await islem(context, () => widget.durum.servis!.kullanicilar(f.kod));
    if (liste == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${f.ad} · kullanıcılar'),
        content: SizedBox(
          width: 420,
          child: ListView(shrinkWrap: true, children: [
            for (final k in liste)
              ListTile(
                dense: true,
                title: Text('${k.adSoyad} (${k.kadi})'),
                subtitle: Text('${Rol.ad(k.rol)}${k.aktif ? '' : ' · kapalı'}'),
              ),
          ]),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Kapat'))],
      ),
    );
  }

  /// Firma açma / düzenleme formu (lisans KDR1 anahtarıyla ya da elle).
  Future<bool?> firmaFormu(BuildContext context, Firma? f) {
    final s = widget.durum.servis!;
    final kod = TextEditingController(text: f?.kod ?? '');
    final ad = TextEditingController(text: f?.ad ?? '');
    final lisansKey = TextEditingController(text: f?.lisans.anahtar ?? '');
    final maks = TextEditingController(text: '${f?.lisans.maks ?? 10}');
    final bitis = TextEditingController(
        text: f?.lisans.bitis ?? '${DateTime.now().year + 1}-12-31');
    final yKadi = TextEditingController(), yAd = TextEditingController(), ySifre = TextEditingController();
    return showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(f == null ? 'Yeni firma' : 'Firma ve lisans · ${f.kod}'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: kod,
                enabled: f == null,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Firma kodu (örn. F0042)'),
              ),
              const SizedBox(height: 10),
              TextField(controller: ad, decoration: const InputDecoration(labelText: 'Firma adı')),
              const SizedBox(height: 16),
              const Text('Lisans', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(
                controller: lisansKey,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'KDR1 lisans anahtarı (Koderra yönetim programından, isteğe bağlı)'),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextField(
                      controller: maks,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Azami kullanıcı')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(controller: bitis, decoration: const InputDecoration(labelText: 'Bitiş (YYYY-AA-GG)')),
                ),
              ]),
              const Text('Lisans anahtarı girilirse kullanıcı sayısı ve bitiş anahtardan okunur.',
                  style: TextStyle(fontSize: 11.5, color: KoderraRenk.gri)),
              if (f == null) ...[
                const SizedBox(height: 16),
                const Text('İlk firma yöneticisi', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(controller: yKadi, decoration: const InputDecoration(labelText: 'Kullanıcı adı')),
                const SizedBox(height: 10),
                TextField(controller: yAd, decoration: const InputDecoration(labelText: 'Ad soyad')),
                const SizedBox(height: 10),
                TextField(controller: ySifre, obscureText: true, decoration: const InputDecoration(labelText: 'Şifre')),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () async {
              final ok = await islem(c, () async {
                final Lisans lisans;
                if (lisansKey.text.trim().isNotEmpty) {
                  lisans = await Lisans.coz(lisansKey.text);
                } else {
                  lisans = Lisans(
                    no: f?.lisans.no.isNotEmpty == true ? f!.lisans.no : 'BILET-${kod.text.trim().toUpperCase()}',
                    urun: Koderra.urunKodu,
                    firma: ad.text.trim(),
                    maks: int.tryParse(maks.text.trim()) ?? 10,
                    bitis: bitis.text.trim(),
                  );
                }
                if (f == null) {
                  await s.firmaOlustur(
                    kod: kod.text,
                    ad: ad.text,
                    lisans: lisans,
                    yoneticiKadi: yKadi.text,
                    yoneticiAd: yAd.text,
                    yoneticiSifre: ySifre.text,
                  );
                } else {
                  await s.firmaGuncelle(f.kopya(ad: ad.text.trim(), lisans: lisans));
                }
                return true;
              }, basari: f == null ? 'Firma açıldı.' : 'Firma güncellendi.');
              if (ok == true && c.mounted) Navigator.pop(c, true);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}
