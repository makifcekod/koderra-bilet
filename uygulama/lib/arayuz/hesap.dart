import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../cekirdek/sabitler.dart';
import '../cekirdek/servis.dart';
import '../cekirdek/yerel.dart';
import '../main.dart';
import 'ortak.dart';

/// Telefonların okuttuğu cihaz kurulum kodu (QR + kopyalanabilir metin).
Future<void> kurulumKoduGoster(BuildContext context, KurulumKodu k, String firmaAdi) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Cihaz kurulum kodu · $firmaAdi'),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(8),
              child: QrImageView(data: k.metin, size: 260),
            ),
            const SizedBox(height: 12),
            const Text(
              'Telefonda Koderra Bilet uygulamasını açın ve "QR kodu okut" deyin. '
              'Windows bilgisayarlarda kodu kopyalayıp yapıştırın.\n\n'
              'Bu kod depo erişim anahtarını içerir; yalnızca firmanızın cihazlarıyla paylaşın.',
              style: TextStyle(fontSize: 12.5),
            ),
          ]),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Kodu kopyala'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: k.metin));
              bildir(c, 'Kurulum kodu kopyalandı.');
            },
          ),
          FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Kapat')),
        ],
      ),
    );

Future<void> sifreDegistir(BuildContext context, BiletServis s) async {
  final eski = TextEditingController(), yeni = TextEditingController(), yeni2 = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Şifre değiştir'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: eski, obscureText: true, decoration: const InputDecoration(labelText: 'Mevcut şifre')),
        const SizedBox(height: 10),
        TextField(controller: yeni, obscureText: true, decoration: const InputDecoration(labelText: 'Yeni şifre')),
        const SizedBox(height: 10),
        TextField(controller: yeni2, obscureText: true, decoration: const InputDecoration(labelText: 'Yeni şifre tekrar')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Değiştir')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  if (yeni.text != yeni2.text) {
    bildir(context, 'Yeni şifreler aynı değil.', hata: true);
    return;
  }
  await islem(context, () => s.sifreDegistir(eski.text, yeni.text), basari: 'Şifre değiştirildi.');
}

/// Üst çubuktaki hesap menüsü: kullanıcı, rol, firma, şifre, çıkış.
class HesapMenusu extends StatelessWidget {
  final UygulamaDurumu durum;
  const HesapMenusu({super.key, required this.durum});

  @override
  Widget build(BuildContext context) {
    final o = durum.oturum!;
    return PopupMenuButton<String>(
      tooltip: 'Hesap',
      icon: const Icon(Icons.account_circle),
      onSelected: (v) async {
        if (v == 'sifre') await sifreDegistir(context, durum.servis!);
        if (v == 'cikis') durum.cikis();
        if (v == 'hakkinda' && context.mounted) {
          showAboutDialog(
            context: context,
            applicationName: Koderra.urunAdi,
            applicationVersion: Koderra.surum,
            applicationIcon: const BiletIkonu(boyut: 48),
            applicationLegalese: '${Koderra.gelistirici}\n${Koderra.eposta} · @${Koderra.instagram}',
          );
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o.adSoyad, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.black87)),
            Text('${Rol.ad(o.rol)} · ${o.firma?.ad ?? o.firmaKodu}',
                style: const TextStyle(fontSize: 12, color: KoderraRenk.gri)),
          ]),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'sifre', child: Text('Şifre değiştir')),
        const PopupMenuItem(value: 'hakkinda', child: Text('Hakkında')),
        const PopupMenuItem(value: 'cikis', child: Text('Çıkış yap')),
      ],
    );
  }
}
