import 'package:material_ui/material_ui.dart';

import '../cekirdek/hata.dart';
import '../cekirdek/sabitler.dart';

/// Koderra kurumsal renkleri (diğer Koderra programlarıyla aynı).
class KoderraRenk {
  KoderraRenk._();
  static const Color lacivert = Color(0xFF0F2A44);
  static const Color lacivertAcik = Color(0xFF1C3D5E);
  static const Color turkuaz = Color(0xFF14B8A6);
  static const Color yesil = Color(0xFF16A34A);
  static const Color kirmizi = Color(0xFFDC2626);
  static const Color turuncu = Color(0xFFEA8A0C);
  static const Color mavi = Color(0xFF2563EB);
  static const Color mor = Color(0xFF7C3AED);
  static const Color gri = Color(0xFF64748B);
  static const Color zemin = Color(0xFFF4F6F9);

  static const List<Color> kategoriRenkleri = [turkuaz, mor, turuncu, mavi, kirmizi, yesil, lacivert, gri];
}

ThemeData koderraTema() {
  final sema = ColorScheme.fromSeed(
    seedColor: KoderraRenk.lacivert,
    primary: KoderraRenk.lacivert,
    secondary: KoderraRenk.turkuaz,
  );
  final kenar = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return ThemeData(
    useMaterial3: true,
    colorScheme: sema,
    scaffoldBackgroundColor: KoderraRenk.zemin,
    appBarTheme: const AppBarTheme(
      backgroundColor: KoderraRenk.lacivert,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      color: Colors.white,
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: kenar, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: kenar, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Koderra Bilet program ikonu.
class BiletIkonu extends StatelessWidget {
  final double boyut;
  const BiletIkonu({super.key, this.boyut = 40});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(boyut * 0.22),
        child: Image.asset('assets/app_icon.png', width: boyut, height: boyut),
      );
}

/// Ekranların altındaki Koderra imzası.
class KoderraImza extends StatelessWidget {
  final bool acik;
  const KoderraImza({super.key, this.acik = false});

  @override
  Widget build(BuildContext context) {
    final renk = acik ? Colors.white70 : KoderraRenk.gri;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const BiletIkonu(boyut: 18),
        const SizedBox(width: 8),
        Text('${Koderra.urunAdi} ${Koderra.surum} · ${Koderra.gelistirici}',
            style: TextStyle(fontSize: 11.5, color: renk)),
      ]),
    );
  }
}

void bildir(BuildContext context, String mesaj, {bool hata = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(mesaj),
      backgroundColor: hata ? KoderraRenk.kirmizi : null,
    ));
}

/// Uzun işlemi bekleme göstergesiyle çalıştırır; hatayı kullanıcıya gösterir.
Future<T?> islem<T>(BuildContext context, Future<T> Function() f, {String? basari}) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  try {
    final r = await f();
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      if (basari != null) bildir(context, basari);
    }
    return r;
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      bildir(context, hataMetni(e), hata: true);
    }
    return null;
  }
}

Future<bool> onayla(BuildContext context, String baslik, String metin, {String evet = 'Evet'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(baslik),
      content: Text(metin),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(evet)),
      ],
    ),
  );
  return r ?? false;
}

Future<String?> metinSor(BuildContext context, String baslik, {String etiket = '', bool gizli = false, String ilk = ''}) {
  final c = TextEditingController(text: ilk);
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(baslik),
      content: TextField(
        controller: c,
        obscureText: gizli,
        autofocus: true,
        decoration: InputDecoration(labelText: etiket),
        onSubmitted: (v) => Navigator.pop(d, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Tamam')),
      ],
    ),
  );
}

class BosDurum extends StatelessWidget {
  final IconData ikon;
  final String metin;
  final Widget? eylem;
  const BosDurum({super.key, required this.ikon, required this.metin, this.eylem});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(ikon, size: 56, color: KoderraRenk.gri),
            const SizedBox(height: 12),
            Text(metin, textAlign: TextAlign.center, style: const TextStyle(color: KoderraRenk.gri)),
            if (eylem != null) ...[const SizedBox(height: 16), eylem!],
          ]),
        ),
      );
}

/// Yükleme / hata / içerik durumlarını tek yerde yöneten FutureBuilder.
class Yukleyici<T> extends StatelessWidget {
  final Future<T> gelecek;
  final Widget Function(T veri) icerik;
  final VoidCallback? yenile;
  const Yukleyici({super.key, required this.gelecek, required this.icerik, this.yenile});

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: gelecek,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) {
            return BosDurum(
              ikon: Icons.cloud_off,
              metin: hataMetni(s.error!),
              eylem: yenile == null ? null : OutlinedButton(onPressed: yenile, child: const Text('Tekrar dene')),
            );
          }
          return icerik(s.data as T);
        },
      );
}
