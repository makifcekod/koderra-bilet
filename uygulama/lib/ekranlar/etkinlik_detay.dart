import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../arayuz/ortak.dart';
import '../cekirdek/modeller.dart';
import '../cekirdek/pdf_bilet.dart';
import '../cekirdek/servis.dart';
import 'firma_ekrani.dart';

/// Etkinlik: bilet üretimi, baskı (A4 2'li / A5 tekli), iptal, rapor.
class EtkinlikDetay extends StatefulWidget {
  final BiletServis servis;
  final Etkinlik etkinlik;
  const EtkinlikDetay({super.key, required this.servis, required this.etkinlik});

  @override
  State<EtkinlikDetay> createState() => _EtkinlikDetayState();
}

class _EtkinlikDetayState extends State<EtkinlikDetay> {
  late Future<EtkinlikDurum> _durum = widget.servis.etkinlikDurum(widget.etkinlik.id);
  final Set<String> _secili = {};
  String _filtre = 'hepsi';

  BiletServis get s => widget.servis;

  void _yenile() => setState(() => _durum = s.etkinlikDurum(widget.etkinlik.id));

  @override
  Widget build(BuildContext context) {
    final yonetici = s.oturum!.yoneticiMi;
    return FutureBuilder<EtkinlikDurum>(
      future: _durum,
      builder: (context, sn) {
        final d = sn.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(d?.etkinlik.ad ?? widget.etkinlik.ad),
            actions: [
              if (yonetici && d != null)
                IconButton(
                  tooltip: 'Etkinliği düzenle',
                  icon: const Icon(Icons.edit),
                  onPressed: () async {
                    final e = await Navigator.push<Etkinlik>(context,
                        MaterialPageRoute(builder: (_) => EtkinlikFormu(servis: s, etkinlik: d.etkinlik)));
                    if (e != null) _yenile();
                  },
                ),
              IconButton(tooltip: 'Yenile', icon: const Icon(Icons.refresh), onPressed: _yenile),
            ],
          ),
          floatingActionButton: d == null
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _uret(d),
                  icon: const Icon(Icons.confirmation_number),
                  label: const Text('Bilet üret'),
                ),
          body: sn.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : sn.hasError
                  ? BosDurum(ikon: Icons.cloud_off, metin: '${sn.error}', eylem: OutlinedButton(onPressed: _yenile, child: const Text('Tekrar dene')))
                  : _govde(d!),
        );
      },
    );
  }

  List<Bilet> _filtrele(EtkinlikDurum d) => d.biletler.where((b) {
        switch (_filtre) {
          case 'basilmamis':
            return (d.baski[b.id] ?? 0) == 0 && !d.iptaller.contains(b.id);
          case 'giris':
            return d.girisler.contains(b.id);
          case 'iptal':
            return d.iptaller.contains(b.id);
          default:
            return true;
        }
      }).toList();

  Widget _govde(EtkinlikDurum d) {
    final e = d.etkinlik;
    final f = DateFormat('d MMMM y EEEE · HH:mm', 'tr_TR');
    final liste = _filtrele(d);
    final para = NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 0);
    final ciro = d.biletler.where((b) => !d.iptaller.contains(b.id)).fold<double>(0, (t, b) => t + b.fiyat);

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${f.format(e.tarih)} · kapı ${DateFormat('HH:mm').format(e.kapiAcilis)}'),
              Text(e.mekan, style: const TextStyle(color: KoderraRenk.gri)),
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 10, children: [
                _sayac('Geçerli bilet', '${d.gecerliSayi}', KoderraRenk.lacivert),
                _sayac('İçeride', '${d.iceride}', KoderraRenk.yesil),
                _sayac('İptal', '${d.iptaller.length}', KoderraRenk.kirmizi),
                _sayac('Tutar', para.format(ciro), KoderraRenk.mor),
                for (final k in e.kategoriler)
                  _sayac(k.ad, '${d.kategoriSayisi(k.ad)}${k.kontenjan > 0 ? ' / ${k.kontenjan}' : ''}', Color(k.renk)),
              ]),
            ]),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final (k, ad) in [('hepsi', 'Tümü'), ('basilmamis', 'Basılmamış'), ('giris', 'Giriş yapan'), ('iptal', 'İptal')])
            ChoiceChip(label: Text(ad), selected: _filtre == k, onSelected: (_) => setState(() => _filtre = k)),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () => setState(() {
              final secilebilir = liste.where((b) => !d.iptaller.contains(b.id)).map((b) => b.id);
              if (_secili.containsAll(secilebilir)) {
                _secili.clear();
              } else {
                _secili.addAll(secilebilir);
              }
            }),
            child: const Text('Listeyi seç / bırak'),
          ),
          FilledButton.icon(
            onPressed: _secili.isEmpty ? null : () => _bas(d, d.biletler.where((b) => _secili.contains(b.id)).toList()),
            icon: const Icon(Icons.print),
            label: Text('Yazdır (${_secili.length})'),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      Expanded(
        child: liste.isEmpty
            ? const BosDurum(ikon: Icons.confirmation_number_outlined, metin: 'Bu listede bilet yok.')
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                itemCount: liste.length,
                itemBuilder: (_, i) => _satir(d, liste[i]),
              ),
      ),
    ]);
  }

  Widget _sayac(String ad, String deger, Color renk) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: renk.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: renk.withValues(alpha: 0.3)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(deger, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: renk)),
          Text(ad, style: const TextStyle(fontSize: 11.5)),
        ]),
      );

  Widget _satir(EtkinlikDurum d, Bilet b) {
    final iptal = d.iptaller.contains(b.id);
    final giris = d.girisler.contains(b.id);
    final baski = d.baski[b.id] ?? 0;
    final kat = d.etkinlik.kategori(b.kategori);
    final yonetici = s.oturum!.yoneticiMi;
    final (durumAd, durumRenk) = iptal
        ? ('İptal', KoderraRenk.kirmizi)
        : giris
            ? ('Giriş yaptı', KoderraRenk.yesil)
            : ('Aktif', KoderraRenk.mavi);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        dense: true,
        leading: Checkbox(
          value: _secili.contains(b.id),
          onChanged: iptal ? null : (v) => setState(() => v == true ? _secili.add(b.id) : _secili.remove(b.id)),
        ),
        title: Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: Color(kat?.renk ?? 0xFF14B8A6), shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text('No ${b.no}', style: const TextStyle(fontWeight: FontWeight.w700, fontFamily: 'monospace')),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              [b.kategori, if (b.koltuk.isNotEmpty) 'Koltuk ${b.koltuk}', if (b.adSoyad.isNotEmpty) b.adSoyad].join(' · '),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ]),
        subtitle: Text(baski == 0 ? 'Basılmadı' : '$baski kez basıldı'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Chip(
            label: Text(durumAd, style: TextStyle(color: durumRenk, fontSize: 12)),
            side: BorderSide(color: durumRenk.withValues(alpha: 0.4)),
            backgroundColor: durumRenk.withValues(alpha: 0.06),
            visualDensity: VisualDensity.compact,
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              switch (v) {
                case 'bas':
                  await _bas(d, [b]);
                case 'gorbak':
                  final g = await islem(context, () => s.girisOku(d.etkinlik.id, b.id));
                  if (g != null && mounted) {
                    bildir(context, 'Giriş: ${DateFormat('d MMM HH:mm:ss', 'tr_TR').format(g.zaman)} · ${g.kapi} (${g.gorevli})');
                  }
                case 'iptal':
                  final neden = await metinSor(context, 'Bileti iptal et · ${b.no}', etiket: 'İptal nedeni');
                  if (neden == null || !mounted) return;
                  await islem(context, () => s.biletIptal(d.etkinlik.id, b, neden),
                      basari: 'Bilet iptal edildi; QR kalıcı olarak geçersiz.');
                  _yenile();
                case 'geri':
                  final g = await metinSor(context, 'Girişi geri al · ${b.no}', etiket: 'Gerekçe (zorunlu)');
                  if (g == null || g.trim().isEmpty || !mounted) return;
                  await islem(context, () => s.girisGeriAl(d.etkinlik.id, b, g),
                      basari: 'Giriş geri alındı; bilet yeniden okutulabilir.');
                  _yenile();
              }
            },
            itemBuilder: (_) => [
              if (!iptal) const PopupMenuItem(value: 'bas', child: Text('Bu bileti yazdır')),
              if (giris) const PopupMenuItem(value: 'gorbak', child: Text('Giriş bilgisini gör')),
              if (yonetici && !iptal) const PopupMenuItem(value: 'iptal', child: Text('İptal et')),
              if (yonetici && giris) const PopupMenuItem(value: 'geri', child: Text('Girişi geri al')),
            ],
          ),
        ]),
      ),
    );
  }

  Future<void> _uret(EtkinlikDurum d) async {
    final e = d.etkinlik;
    var kategori = e.kategoriler.first.ad;
    final adet = TextEditingController(text: '1');
    final ad = TextEditingController();
    final onek = TextEditingController();
    final baslangic = TextEditingController();
    final fiyat = TextEditingController();
    var hemenBas = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, ss) {
          final tek = (int.tryParse(adet.text) ?? 1) == 1;
          return AlertDialog(
            title: const Text('Bilet üret'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  DropdownButtonFormField<String>(
                    initialValue: kategori,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: [
                      for (final k in e.kategoriler)
                        DropdownMenuItem(
                          value: k.ad,
                          child: Text('${k.ad} · ${k.fiyat.toStringAsFixed(0)} ₺'
                              '${k.kontenjan > 0 ? ' (${d.kategoriSayisi(k.ad)}/${k.kontenjan})' : ''}'),
                        ),
                    ],
                    onChanged: (v) => ss(() => kategori = v!),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: adet,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Adet'),
                    onChanged: (_) => ss(() {}),
                  ),
                  const SizedBox(height: 10),
                  if (tek) ...[
                    TextField(controller: ad, decoration: const InputDecoration(labelText: 'Bilet sahibi (isteğe bağlı)')),
                    const SizedBox(height: 10),
                  ],
                  Row(children: [
                    Expanded(child: TextField(controller: onek, decoration: InputDecoration(labelText: tek ? 'Koltuk (örn. A-12)' : 'Koltuk ön eki (örn. A-)'))),
                    if (!tek) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: baslangic,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'İlk numara (örn. 1)'),
                        ),
                      ),
                    ],
                  ]),
                  if (!tek)
                    const Text('İlk numara girilirse koltuklar sırayla numaralanır: A-1, A-2, ...',
                        style: TextStyle(fontSize: 11.5, color: KoderraRenk.gri)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: fiyat,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Fiyat ₺ (boş = kategori fiyatı)'),
                  ),
                  CheckboxListTile(
                    value: hemenBas,
                    onChanged: (v) => ss(() => hemenBas = v ?? false),
                    title: const Text('Üretince hemen yazdır'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ]),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Üret')),
            ],
          );
        },
      ),
    );
    if (ok != true || !mounted) return;
    final n = int.tryParse(adet.text.trim()) ?? 0;
    final uretilen = await islem(
      context,
      () => s.biletUret(
        durum: d,
        kategori: kategori,
        adet: n,
        adSoyad: ad.text,
        koltukOnek: onek.text,
        koltukBaslangic: n > 1 ? (int.tryParse(baslangic.text.trim()) ?? 0) : 0,
        fiyat: fiyat.text.trim().isEmpty ? null : double.tryParse(fiyat.text.replaceAll(',', '.')),
      ),
      basari: '$n bilet üretildi.',
    );
    if (uretilen == null || !mounted) return;
    _yenile();
    if (hemenBas) {
      final yeni = await _durum;
      if (mounted) await _bas(yeni, uretilen);
    }
  }

  Future<void> _bas(EtkinlikDurum d, List<Bilet> biletler) async {
    if (biletler.isEmpty) return;
    var format = biletler.length == 1 ? BaskiFormati.a5Tekli : BaskiFormati.a4Ikili;
    final secim = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, ss) => AlertDialog(
          title: Text('${biletler.length} bilet yazdır'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            RadioGroup<BaskiFormati>(
              groupValue: format,
              onChanged: (v) => ss(() => format = v!),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                RadioListTile<BaskiFormati>(
                  value: BaskiFormati.a4Ikili,
                  title: const Text('A4 · sayfaya 2 bilet'),
                  subtitle: Text('${(biletler.length / 2).ceil()} sayfa · ortadaki kesik çizgiden kesin'),
                ),
                RadioListTile<BaskiFormati>(
                  value: BaskiFormati.a5Tekli,
                  title: const Text('A5 yatay · sayfaya 1 bilet'),
                  subtitle: Text('${biletler.length} sayfa'),
                ),
              ]),
            ),
            const SizedBox(height: 6),
            const Text('Yazıcıda ölçek %100 (gerçek boyut) seçin.', style: TextStyle(fontSize: 12, color: KoderraRenk.gri)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
            OutlinedButton(onPressed: () => Navigator.pop(c, 'pdf'), child: const Text('PDF kaydet / paylaş')),
            FilledButton(onPressed: () => Navigator.pop(c, 'yaz'), child: const Text('Yazdır')),
          ],
        ),
      ),
    );
    if (secim == null || !mounted) return;
    final pdf = await islem(context, () async {
      final kopyalar = await s.baskiKaydet(d.etkinlik.id, biletler);
      final firma = s.oturum!.firma!;
      return BiletPdf.olustur(
        firma: firma,
        logo: await s.logo(),
        etkinlik: d.etkinlik,
        format: format,
        biletler: [for (final b in biletler) BaskiBileti(b, s.qr(b), kopyalar[b.id] ?? 1)],
      );
    });
    if (pdf == null) return;
    final ad = '${d.etkinlik.ad} - ${biletler.length} bilet';
    if (secim == 'pdf') {
      await BiletPdf.paylas(pdf, '${ad.replaceAll(RegExp(r'[^\w\- ]'), '')}.pdf');
    } else {
      await BiletPdf.yazdir(pdf, format, ad);
    }
    _secili.clear();
    _yenile();
  }
}
