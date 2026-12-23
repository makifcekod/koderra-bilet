import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'arayuz/ortak.dart';
import 'cekirdek/sabitler.dart';
import 'cekirdek/servis.dart';
import 'cekirdek/yerel.dart';
import 'ekranlar/firma_ekrani.dart';
import 'ekranlar/giris_ekrani.dart';
import 'ekranlar/kapi_ekrani.dart';
import 'ekranlar/kurulum_ekrani.dart';
import 'ekranlar/super_ekrani.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr_TR');
  final yerel = await Yerel.oku();
  runApp(KoderraBiletUygulama(ilkYerel: yerel));
}

/// Uygulama durumu: depo bağlantısı ve oturum.
class UygulamaDurumu extends ChangeNotifier {
  Yerel yerel;
  BiletServis? servis;

  UygulamaDurumu(this.yerel) {
    if (yerel.bagli) servis = BiletServis.yerelden(yerel);
  }

  Oturum? get oturum => servis?.oturum;

  Future<void> yerelYenile() async {
    servis?.depo.kapat();
    yerel = await Yerel.oku();
    servis = yerel.bagli ? BiletServis.yerelden(yerel) : null;
    notifyListeners();
  }

  void girisYapildi() => notifyListeners();

  void cikis() {
    servis?.cikis();
    notifyListeners();
  }

  Future<void> baglantiyiKaldir() async {
    await Yerel.baglantiyiSil();
    await yerelYenile();
  }
}

class KoderraBiletUygulama extends StatefulWidget {
  final Yerel ilkYerel;
  const KoderraBiletUygulama({super.key, required this.ilkYerel});

  @override
  State<KoderraBiletUygulama> createState() => _KoderraBiletUygulamaState();
}

class _KoderraBiletUygulamaState extends State<KoderraBiletUygulama> {
  late final UygulamaDurumu durum = UygulamaDurumu(widget.ilkYerel);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Koderra.urunAdi,
      debugShowCheckedModeBanner: false,
      theme: koderraTema(),
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: ListenableBuilder(
        listenable: durum,
        builder: (context, _) {
          final s = durum.servis;
          if (s == null) return KurulumEkrani(durum: durum);
          final o = s.oturum;
          if (o == null) return GirisEkrani(durum: durum);
          // Rol ve firma hesaptan tanınır; herkes aynı uygulamayı kullanır.
          if (o.superMi) return SuperEkrani(durum: durum);
          if (o.kapiMi) return KapiEkrani(durum: durum);
          return FirmaEkrani(durum: durum);
        },
      ),
    );
  }
}
