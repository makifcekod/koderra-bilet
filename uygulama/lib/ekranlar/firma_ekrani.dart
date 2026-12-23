import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../arayuz/hesap.dart';
import '../arayuz/ortak.dart';
import '../cekirdek/modeller.dart';
import '../cekirdek/sabitler.dart';
import '../cekirdek/servis.dart';
import '../main.dart';
import 'etkinlik_detay.dart';

/// Firma yöneticisi ve bilet operatörü ana ekranı.
/// Operatör yalnızca Etkinlikler sekmesini görür.
class FirmaEkrani extends StatefulWidget {
  final UygulamaDurumu durum;
  const FirmaEkrani({super.key, required this.durum});

  @override
  State<FirmaEkrani> createState() => _FirmaEkraniState();
}

class _FirmaEkraniState extends State<FirmaEkrani> {
  int _sekme = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.durum.servis!;
    final o = s.oturum!;
    final sekmeler = <(IconData, String, Widget)>[
      (Icons.event, 'Etkinlikler', EtkinliklerSekmesi(servis: s)),
      if (o.yoneticiMi) (Icons.group, 'Kullanıcılar', KullanicilarSekmesi(servis: s)),
      if (o.yoneticiMi) (Icons.settings, 'Firma', FirmaAyarSekmesi(servis: s)),
    ];
    final genis = MediaQuery.sizeOf(context).width >= 760;
    final govde = sekmeler[_sekme.clamp(0, sekmeler.length - 1)].$3;

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          const BiletIkonu(boyut: 28),
          const SizedBox(width: 10),
          Flexible(child: Text(o.firma?.ad ?? Koderra.urunAdi, overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          Center(
            child: Text(Rol.ad(o.rol), style: const TextStyle(fontSize: 12, color: Colors.white70)),
          ),
          HesapMenusu(durum: widget.durum),
        ],
      ),
      body: genis && sekmeler.length > 1
          ? Row(children: [
              NavigationRail(
                selectedIndex: _sekme,
                onDestinationSelected: (i) => setState(() => _sekme = i),
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final t in sekmeler) NavigationRailDestination(icon: Icon(t.$1), label: Text(t.$2)),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: govde),
            ])
          : govde,
      bottomNavigationBar: !genis && sekmeler.length > 1
          ? NavigationBar(
              selectedIndex: _sekme,
              onDestinationSelected: (i) => setState(() => _sekme = i),
              destinations: [for (final t in sekmeler) NavigationDestination(icon: Icon(t.$1), label: t.$2)],
            )
          : null,
    );
  }
}

// ==================================================================== Etkinlikler

class EtkinliklerSekmesi extends StatefulWidget {
  final BiletServis servis;
  const EtkinliklerSekmesi({super.key, required this.servis});

  @override
  State<EtkinliklerSekmesi> createState() => _EtkinliklerSekmesiState();
}

class _EtkinliklerSekmesiState extends State<EtkinliklerSekmesi> {
  late Future<List<Etkinlik>> _liste = widget.servis.etkinlikler();
  void _yenile() => setState(() => _liste = widget.servis.etkinlikler());

  @override
  Widget build(BuildContext context) {
    final yonetici = widget.servis.oturum!.yoneticiMi;
    final f = DateFormat('d MMMM y EEEE · HH:mm', 'tr_TR');
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: yonetici
          ? FloatingActionButton.extended(
              onPressed: () async {
                final e = await Navigator.push<Etkinlik>(
                    context, MaterialPageRoute(builder: (_) => EtkinlikFormu(servis: widget.servis)));
                if (e != null) _yenile();
              },
              icon: const Icon(Icons.add),
              label: const Text('Etkinlik oluştur'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async => _yenile(),
        child: Yukleyici<List<Etkinlik>>(
          gelecek: _liste,
          yenile: _yenile,
          icerik: (liste) => liste.isEmpty
              ? BosDurum(
                  ikon: Icons.event_busy,
                  metin: yonetici
                      ? 'Henüz etkinlik yok. "Etkinlik oluştur" ile başlayın.'
                      : 'Henüz etkinlik yok. Firma yöneticiniz etkinlik oluşturunca burada görünür.')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: liste.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final e = liste[i];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        leading: CircleAvatar(
                          backgroundColor: e.kapali ? KoderraRenk.gri : KoderraRenk.lacivert,
                          child: Text('${e.tarih.day}', style: const TextStyle(color: Colors.white)),
                        ),
                        title: Text(e.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${f.format(e.tarih)}\n${e.mekan}${e.kapali ? ' · KAPALI' : ''}'),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.push(context,
                              MaterialPageRoute(builder: (_) => EtkinlikDetay(servis: widget.servis, etkinlik: e)));
                          _yenile();
                        },
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// Etkinlik oluşturma / düzenleme (yalnızca firma yöneticisi).
class EtkinlikFormu extends StatefulWidget {
  final BiletServis servis;
  final Etkinlik? etkinlik;
  const EtkinlikFormu({super.key, required this.servis, this.etkinlik});

  @override
  State<EtkinlikFormu> createState() => _EtkinlikFormuState();
}

class _KategoriSatiri {
  final ad = TextEditingController();
  final fiyat = TextEditingController();
  final kontenjan = TextEditingController();
  int renk;
  _KategoriSatiri(this.renk);
}

class _EtkinlikFormuState extends State<EtkinlikFormu> {
  late final Etkinlik? e = widget.etkinlik;
  late final _ad = TextEditingController(text: e?.ad ?? '');
  late final _mekan = TextEditingController(text: e?.mekan ?? '');
  late final _adres = TextEditingController(text: e?.adres ?? '');
  late final _aciklama = TextEditingController(text: e?.aciklama ?? '');
  late DateTime _tarih = e?.tarih ?? DateTime.now().add(const Duration(days: 7)).copyWith(hour: 20, minute: 0);
  late DateTime _kapi = e?.kapiAcilis ?? _tarih.subtract(const Duration(hours: 1));
  late bool _kapali = e?.kapali ?? false;
  final List<_KategoriSatiri> _kategoriler = [];

  @override
  void initState() {
    super.initState();
    for (final k in e?.kategoriler ?? const <Kategori>[]) {
      final s = _KategoriSatiri(k.renk);
      s.ad.text = k.ad;
      s.fiyat.text = k.fiyat.toStringAsFixed(k.fiyat % 1 == 0 ? 0 : 2);
      s.kontenjan.text = k.kontenjan == 0 ? '' : '${k.kontenjan}';
      _kategoriler.add(s);
    }
    if (_kategoriler.isEmpty) {
      _kategoriler.add(_KategoriSatiri(KoderraRenk.turkuaz.toARGB32())..ad.text = 'Genel');
    }
  }

  Future<DateTime?> _tarihSec(DateTime ilk, {bool sadeceSaat = false}) async {
    DateTime gun = ilk;
    if (!sadeceSaat) {
      final d = await showDatePicker(
          context: context, initialDate: ilk, firstDate: DateTime(2024), lastDate: DateTime(2100));
      if (d == null || !mounted) return null;
      gun = d;
    }
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(ilk));
    if (t == null) return null;
    return DateTime(gun.year, gun.month, gun.day, t.hour, t.minute);
  }

  Future<void> _kaydet() async {
    final kategoriler = <Kategori>[];
    for (final k in _kategoriler) {
      if (k.ad.text.trim().isEmpty) continue;
      kategoriler.add(Kategori(
        ad: k.ad.text.trim(),
        fiyat: double.tryParse(k.fiyat.text.replaceAll(',', '.').trim()) ?? 0,
        kontenjan: int.tryParse(k.kontenjan.text.trim()) ?? 0,
        renk: k.renk,
      ));
    }
    final yeni = Etkinlik(
      id: e?.id ?? BiletServis.yeniEtkinlikId(_tarih),
      ad: _ad.text.trim(),
      tarih: _tarih,
      kapiAcilis: _kapi,
      mekan: _mekan.text.trim(),
      adres: _adres.text.trim(),
      aciklama: _aciklama.text.trim(),
      kategoriler: kategoriler,
      kapali: _kapali,
    );
    final r = await islem(context, () => widget.servis.etkinlikKaydet(yeni), basari: 'Etkinlik kaydedildi.');
    if (r != null && mounted) Navigator.pop(context, r);
  }

  @override
  Widget build(BuildContext context) {
    final f = DateFormat('d MMM y EEE HH:mm', 'tr_TR');
    return Scaffold(
      appBar: AppBar(title: Text(e == null ? 'Yeni etkinlik' : 'Etkinliği düzenle')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            TextField(controller: _ad, decoration: const InputDecoration(labelText: 'Etkinlik adı')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.event),
                  label: Text('Başlangıç: ${f.format(_tarih)}'),
                  onPressed: () async {
                    final d = await _tarihSec(_tarih);
                    if (d != null) setState(() => _tarih = d);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.door_front_door),
                  label: Text('Kapı açılış: ${f.format(_kapi)}'),
                  onPressed: () async {
                    final d = await _tarihSec(_kapi);
                    if (d != null) setState(() => _kapi = d);
                  },
                ),
              ),
            ]),
            const SizedBox(height: 10),
            TextField(controller: _mekan, decoration: const InputDecoration(labelText: 'Mekan / salon')),
            const SizedBox(height: 10),
            TextField(controller: _adres, decoration: const InputDecoration(labelText: 'Adres')),
            const SizedBox(height: 10),
            TextField(controller: _aciklama, maxLines: 2, decoration: const InputDecoration(labelText: 'Açıklama (isteğe bağlı)')),
            const SizedBox(height: 20),
            Row(children: [
              const Expanded(child: Text('Bilet kategorileri', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              TextButton.icon(
                onPressed: () => setState(() => _kategoriler.add(_KategoriSatiri(
                    KoderraRenk.kategoriRenkleri[_kategoriler.length % KoderraRenk.kategoriRenkleri.length].toARGB32()))),
                icon: const Icon(Icons.add),
                label: const Text('Kategori ekle'),
              ),
            ]),
            for (final k in _kategoriler)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(children: [
                      Row(children: [
                        Expanded(flex: 3, child: TextField(controller: k.ad, decoration: const InputDecoration(labelText: 'Ad (VIP, Tribün...)'))),
                        const SizedBox(width: 8),
                        Expanded(flex: 2, child: TextField(controller: k.fiyat, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Fiyat ₺'))),
                        const SizedBox(width: 8),
                        Expanded(flex: 2, child: TextField(controller: k.kontenjan, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Kontenjan'))),
                        IconButton(
                          tooltip: 'Sil',
                          onPressed: _kategoriler.length == 1 ? null : () => setState(() => _kategoriler.remove(k)),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        for (final r in KoderraRenk.kategoriRenkleri)
                          InkWell(
                            onTap: () => setState(() => k.renk = r.toARGB32()),
                            child: CircleAvatar(
                              radius: 13,
                              backgroundColor: r,
                              child: k.renk == r.toARGB32() ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                            ),
                          ),
                      ]),
                    ]),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            SwitchListTile(
              value: _kapali,
              onChanged: (v) => setState(() => _kapali = v),
              title: const Text('Etkinliği kapat'),
              subtitle: const Text('Kapalı etkinlikte bilet üretilmez ve kapıda okutma reddedilir.'),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _kaydet, child: const Text('Kaydet')),
          ]),
        ),
      ),
    );
  }
}

// ==================================================================== Kullanıcılar

class KullanicilarSekmesi extends StatefulWidget {
  final BiletServis servis;
  const KullanicilarSekmesi({super.key, required this.servis});

  @override
  State<KullanicilarSekmesi> createState() => _KullanicilarSekmesiState();
}

class _KullanicilarSekmesiState extends State<KullanicilarSekmesi> {
  late Future<List<Kullanici>> _liste = widget.servis.kullanicilar();
  void _yenile() => setState(() => _liste = widget.servis.kullanicilar());

  Future<void> _ekle() async {
    final kadi = TextEditingController(), ad = TextEditingController(), sifre = TextEditingController();
    var rol = Rol.kapi;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, ss) => AlertDialog(
          title: const Text('Kullanıcı aç'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              RadioGroup<String>(
                groupValue: rol,
                onChanged: (v) => ss(() => rol = v!),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final r in [Rol.kapi, Rol.operator, Rol.firmaYoneticisi])
                    RadioListTile<String>(
                      value: r,
                      title: Text(Rol.ad(r)),
                      subtitle: Text(Rol.aciklama(r), style: const TextStyle(fontSize: 12)),
                      dense: true,
                    ),
                ]),
              ),
              const SizedBox(height: 8),
              TextField(controller: ad, decoration: const InputDecoration(labelText: 'Ad soyad')),
              const SizedBox(height: 10),
              TextField(controller: kadi, decoration: const InputDecoration(labelText: 'Kullanıcı adı')),
              const SizedBox(height: 10),
              TextField(controller: sifre, obscureText: true, decoration: const InputDecoration(labelText: 'Şifre (en az 6)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Aç')),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      final r = await islem(context, () async {
        await widget.servis.kullaniciEkle(kadi.text, ad.text, rol, sifre.text);
        return true;
      }, basari: 'Kullanıcı açıldı. Firma kodu: ${widget.servis.oturum!.firmaKodu}');
      if (r == true) _yenile();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.servis;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _ekle,
        icon: const Icon(Icons.person_add),
        label: const Text('Kullanıcı aç'),
      ),
      body: Yukleyici<List<Kullanici>>(
        gelecek: _liste,
        yenile: _yenile,
        icerik: (liste) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text('Lisans: ${liste.where((k) => k.aktif).length} / ${s.oturum!.firma?.lisans.maks ?? '-'} aktif kullanıcı'),
                subtitle: Text('Giriş için firma kodu: ${s.oturum!.firmaKodu}'),
              ),
            ),
            const SizedBox(height: 10),
            for (final k in liste)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: !k.aktif
                          ? KoderraRenk.gri
                          : k.rol == Rol.kapi
                              ? KoderraRenk.turkuaz
                              : k.rol == Rol.operator
                                  ? KoderraRenk.mavi
                                  : KoderraRenk.lacivert,
                      child: Icon(
                          k.rol == Rol.kapi
                              ? Icons.qr_code_scanner
                              : k.rol == Rol.operator
                                  ? Icons.print
                                  : Icons.admin_panel_settings,
                          color: Colors.white),
                    ),
                    title: Text('${k.adSoyad} (${k.kadi})', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${Rol.ad(k.rol)}${k.aktif ? '' : ' · KAPALI'}'
                        '${k.rol == Rol.kapi ? (k.cihazId == null ? ' · telefon bağlı değil' : ' · telefona kilitli') : ''}'),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        Future<void> f() async {
                          switch (v) {
                            case 'sifre':
                              final y = await metinSor(context, 'Yeni şifre · ${k.kadi}', etiket: 'Şifre', gizli: true);
                              if (y == null || !context.mounted) return;
                              await islem(context, () => s.kullaniciSifreSifirla(k, y), basari: 'Şifre sıfırlandı.');
                            case 'cihaz':
                              await islem(context, () => s.kullaniciDegistir(k, cihazSifirla: true),
                                  basari: 'Cihaz kilidi kaldırıldı; ilk giriş yapılan telefona yeniden kilitlenecek.');
                            case 'aktif':
                              await islem(context, () => s.kullaniciDegistir(k, aktif: !k.aktif));
                            default:
                              if (v.startsWith('rol:')) {
                                await islem(context, () => s.kullaniciDegistir(k, rol: v.substring(4)));
                              }
                          }
                        }

                        await f();
                        _yenile();
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'sifre', child: Text('Şifre sıfırla')),
                        if (k.rol == Rol.kapi) const PopupMenuItem(value: 'cihaz', child: Text('Cihazı sıfırla')),
                        for (final r in Rol.firmaRolleri)
                          if (r != k.rol) PopupMenuItem(value: 'rol:$r', child: Text('Rolü yap: ${Rol.ad(r)}')),
                        PopupMenuItem(value: 'aktif', child: Text(k.aktif ? 'Hesabı kapat' : 'Hesabı aç')),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ==================================================================== Firma ayarları

class FirmaAyarSekmesi extends StatefulWidget {
  final BiletServis servis;
  const FirmaAyarSekmesi({super.key, required this.servis});

  @override
  State<FirmaAyarSekmesi> createState() => _FirmaAyarSekmesiState();
}

class _FirmaAyarSekmesiState extends State<FirmaAyarSekmesi> {
  late final Firma f = widget.servis.oturum!.firma!;
  late final _tel = TextEditingController(text: f.telefon);
  late final _adres = TextEditingController(text: f.adres);
  late final _web = TextEditingController(text: f.web);
  late Future<List<int>?> _logo = widget.servis.logo();

  Future<void> _logoSec() async {
    final secim = await FilePicker.pickFiles(type: FileType.image, dialogTitle: 'Firma logosu seçin');
    if (secim.isEmpty || !mounted) return;
    final bayt = await secim.first.xFile.readAsBytes();
    if (!mounted) return;
    await islem(context, () => widget.servis.logoYukle(bayt), basari: 'Logo yüklendi; biletlerin üst kısmına basılacak.');
    setState(() => _logo = widget.servis.logo());
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.servis;
    final lisans = s.oturum!.firma!.lisans;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Bilet logosu', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Biletin üst kısmına bu logo basılır. Yatay, şeffaf zeminli PNG önerilir (en fazla 800 KB).',
                style: TextStyle(fontSize: 12.5, color: KoderraRenk.gri)),
            const SizedBox(height: 12),
            Row(children: [
              Container(
                width: 200,
                height: 72,
                decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(8)),
                alignment: Alignment.center,
                child: FutureBuilder<List<int>?>(
                  future: _logo,
                  builder: (_, sn) => sn.data == null
                      ? const Text('Logo yok', style: TextStyle(color: KoderraRenk.gri))
                      : Padding(padding: const EdgeInsets.all(6), child: Image.memory(Uint8List.fromList(sn.data!))),
                ),
              ),
              const SizedBox(width: 16),
              FilledButton.icon(onPressed: _logoSec, icon: const Icon(Icons.upload), label: const Text('Logo yükle')),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Bilet üzerindeki iletişim bilgileri', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            TextField(controller: _tel, decoration: const InputDecoration(labelText: 'Telefon')),
            const SizedBox(height: 10),
            TextField(controller: _web, decoration: const InputDecoration(labelText: 'Web / Instagram')),
            const SizedBox(height: 10),
            TextField(controller: _adres, decoration: const InputDecoration(labelText: 'Adres')),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => islem(context,
                    () => s.firmaBilgiKaydet(telefon: _tel.text, adres: _adres.text, web: _web.text),
                    basari: 'Kaydedildi.'),
                child: const Text('Kaydet'),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: ListTile(
          leading: const Icon(Icons.qr_code_2, size: 32),
          title: const Text('Cihaz kurulum kodu'),
          subtitle: const Text('Kapı telefonlarını ve diğer bilgisayarları firmanıza bağlamak için.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => kurulumKoduGoster(context, s.kurulumKodu(), f.ad),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: ListTile(
          leading: Icon(Icons.verified, color: lisans.gecerli(s.simdi) ? KoderraRenk.yesil : KoderraRenk.kirmizi),
          title: Text('Lisans ${lisans.no.isEmpty ? '' : lisans.no}'),
          subtitle: Text('${lisans.maks} kullanıcı · bitiş ${lisans.bitis}'
              '${lisans.gecerli(s.simdi) ? '' : ' · SÜRESİ DOLDU, Koderra ile iletişime geçin'}'),
        ),
      ),
      const Center(child: KoderraImza()),
    ]);
  }
}
