import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'modeller.dart';
import 'sabitler.dart';

enum BaskiFormati { a4Ikili, a5Tekli }

class BaskiBileti {
  final Bilet bilet;
  final String qr;
  final int kopya; // 1 = ilk baskı
  const BaskiBileti(this.bilet, this.qr, this.kopya);
}

/// Bilet PDF'i. Bilet tek ölçüde tasarlanır: A5 yatay (210 x 148 mm).
/// A4 dikey sayfaya ölçeklenmeden üst üste 2 adet sığar; A5'e 1 adet basılır.
class BiletPdf {
  BiletPdf._();

  static const _mm = PdfPageFormat.mm;
  static pw.Font? _normal;
  static pw.Font? _kalin;

  static Future<void> _fontYukle() async {
    if (_normal != null) return;
    final adaylar = Platform.isWindows
        ? [
            ['C:/Windows/Fonts/arial.ttf', 'C:/Windows/Fonts/arialbd.ttf'],
            ['C:/Windows/Fonts/segoeui.ttf', 'C:/Windows/Fonts/segoeuib.ttf'],
          ]
        : [
            ['/system/fonts/NotoSans-Regular.ttf', '/system/fonts/NotoSans-Bold.ttf'],
            ['/system/fonts/DroidSans.ttf', '/system/fonts/DroidSans-Bold.ttf'],
          ];
    for (final a in adaylar) {
      final n = File(a[0]), k = File(a[1]);
      if (n.existsSync() && k.existsSync()) {
        _normal = pw.Font.ttf((await n.readAsBytes()).buffer.asByteData());
        _kalin = pw.Font.ttf((await k.readAsBytes()).buffer.asByteData());
        return;
      }
    }
    // Türkçe karakterler için yedek: Google Noto Sans (internet gerekir)
    _normal = await PdfGoogleFonts.notoSansRegular();
    _kalin = await PdfGoogleFonts.notoSansBold();
  }

  static Future<Uint8List> olustur({
    required Firma firma,
    required List<int>? logo,
    required Etkinlik etkinlik,
    required List<BaskiBileti> biletler,
    required BaskiFormati format,
  }) async {
    await _fontYukle();
    final ikon = (await rootBundle.load('assets/app_icon.png')).buffer.asUint8List();
    final ikonImg = pw.MemoryImage(ikon);
    pw.ImageProvider? logoImg;
    if (logo != null && logo.isNotEmpty) {
      try {
        logoImg = pw.MemoryImage(Uint8List.fromList(logo));
      } catch (_) {}
    }
    final doc = pw.Document(
      title: '${etkinlik.ad} - Biletler',
      author: firma.ad,
      creator: '${Koderra.urunAdi} · ${Koderra.gelistirici}',
      theme: pw.ThemeData.withFont(base: _normal!, bold: _kalin!),
    );

    pw.Widget bilet(BaskiBileti b, double yukseklikMm) =>
        _bilet(firma, logoImg, ikonImg, etkinlik, b, yukseklikMm);

    if (format == BaskiFormati.a5Tekli) {
      for (final b in biletler) {
        doc.addPage(pw.Page(
          pageFormat: PdfPageFormat.a5.landscape.copyWith(
              marginLeft: 0, marginRight: 0, marginTop: 0, marginBottom: 0),
          build: (_) => bilet(b, 148),
        ));
      }
    } else {
      for (var i = 0; i < biletler.length; i += 2) {
        final ust = biletler[i];
        final alt = i + 1 < biletler.length ? biletler[i + 1] : null;
        doc.addPage(pw.Page(
          pageFormat: PdfPageFormat.a4.copyWith(marginLeft: 0, marginRight: 0, marginTop: 0, marginBottom: 0),
          build: (_) => pw.Column(children: [
            bilet(ust, 148.5),
            _kesimCizgisi(),
            if (alt != null) bilet(alt, 148.5),
          ]),
        ));
      }
    }
    return doc.save();
  }

  static pw.Widget _kesimCizgisi() => pw.Container(
        height: 0.6,
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: PdfColors.grey500, width: 0.6, style: pw.BorderStyle.dashed)),
        ),
      );

  static PdfColor _renk(int argb) => PdfColor.fromInt(argb);

  static pw.Widget _alan(String baslik, String deger, {double boyut = 12}) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(baslik.toUpperCase(),
              style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey600, letterSpacing: 0.6)),
          pw.SizedBox(height: 1.5),
          pw.Text(deger.isEmpty ? '-' : deger,
              style: pw.TextStyle(fontSize: boyut, fontWeight: pw.FontWeight.bold), maxLines: 1),
        ],
      );

  static pw.Widget _bilet(Firma firma, pw.ImageProvider? logo, pw.ImageProvider ikon, Etkinlik e,
      BaskiBileti b, double yukseklikMm) {
    final kategori = e.kategori(b.bilet.kategori);
    final renk = _renk(kategori?.renk ?? 0xFF14B8A6);
    final tarih = DateFormat('d MMMM y EEEE', 'tr_TR').format(e.tarih);
    final saat = DateFormat('HH:mm', 'tr_TR').format(e.tarih);
    final kapi = DateFormat('HH:mm', 'tr_TR').format(e.kapiAcilis);
    final fiyat = NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 2).format(b.bilet.fiyat);
    const lacivert = PdfColor.fromInt(0xFF0F2A44);

    final ust = pw.Container(
      height: 20 * _mm,
      padding: const pw.EdgeInsets.only(bottom: 2 * _mm),
      decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.6))),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        if (logo != null)
          pw.Container(
            width: 50 * _mm,
            height: 16 * _mm,
            alignment: pw.Alignment.centerLeft,
            child: pw.Image(logo, fit: pw.BoxFit.contain),
          ),
        if (logo != null) pw.SizedBox(width: 4 * _mm),
        pw.Expanded(
          child: pw.Text(firma.ad,
              style: pw.TextStyle(fontSize: logo != null ? 10 : 15, fontWeight: pw.FontWeight.bold, color: lacivert),
              maxLines: 2),
        ),
        if (b.kopya > 1)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.red700, width: 0.8),
                borderRadius: pw.BorderRadius.circular(3)),
            child: pw.Text('KOPYA ${b.kopya}',
                style: pw.TextStyle(fontSize: 8, color: PdfColors.red700, fontWeight: pw.FontWeight.bold)),
          ),
      ]),
    );

    final govde = pw.Expanded(
      child: pw.Padding(
        padding: const pw.EdgeInsets.only(top: 4 * _mm),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(e.ad, style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold, color: lacivert), maxLines: 2),
          pw.SizedBox(height: 3 * _mm),
          pw.Text('$tarih · $saat', style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 1 * _mm),
          pw.Text('Kapı açılış $kapi', style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700)),
          pw.SizedBox(height: 2.5 * _mm),
          pw.Text(e.mekan, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold), maxLines: 1),
          if (e.adres.isNotEmpty)
            pw.Text(e.adres, style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700), maxLines: 2),
          pw.Spacer(),
          pw.Row(children: [
            pw.Expanded(child: _alan('Kategori', b.bilet.kategori)),
            pw.Expanded(child: _alan('Koltuk', b.bilet.koltuk)),
            pw.Expanded(child: _alan('Fiyat', fiyat)),
          ]),
          pw.SizedBox(height: 3 * _mm),
          _alan('Bilet sahibi', b.bilet.adSoyad, boyut: 11),
        ]),
      ),
    );

    final kocan = pw.Container(
      width: 56 * _mm,
      padding: const pw.EdgeInsets.only(left: 5 * _mm),
      decoration: const pw.BoxDecoration(
        border: pw.Border(left: pw.BorderSide(color: PdfColors.grey500, width: 0.6, style: pw.BorderStyle.dashed)),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text('GİRİŞ', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, letterSpacing: 2)),
          pw.SizedBox(height: 2 * _mm),
          pw.Container(
            width: 42 * _mm,
            height: 42 * _mm,
            padding: const pw.EdgeInsets.all(1.5 * _mm),
            color: PdfColors.white,
            child: pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium),
              data: b.qr,
              drawText: false,
            ),
          ),
          pw.SizedBox(height: 2 * _mm),
          pw.Text('No ${b.bilet.no}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, letterSpacing: 1)),
          pw.SizedBox(height: 2 * _mm),
          pw.Container(
            width: 42 * _mm,
            padding: const pw.EdgeInsets.symmetric(vertical: 1.5 * _mm),
            decoration: pw.BoxDecoration(color: renk, borderRadius: pw.BorderRadius.circular(3)),
            alignment: pw.Alignment.center,
            child: pw.Text(b.bilet.kategori.toUpperCase(),
                style: pw.TextStyle(fontSize: 9, color: PdfColors.white, fontWeight: pw.FontWeight.bold), maxLines: 1),
          ),
          if (b.bilet.koltuk.isNotEmpty) ...[
            pw.SizedBox(height: 1.5 * _mm),
            pw.Text('Koltuk ${b.bilet.koltuk}', style: const pw.TextStyle(fontSize: 8.5)),
          ],
        ],
      ),
    );

    final alt = pw.Container(
      height: 11 * _mm,
      padding: const pw.EdgeInsets.only(top: 2 * _mm),
      decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: 0.6))),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text('Bu bilet tek girişlik geçerlidir. QR kodu paylaşmayınız; ilk okutulan bilet geçerli sayılır.',
                  style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700), maxLines: 1),
              if (firma.iletisim.isNotEmpty || firma.adres.isNotEmpty)
                pw.Text([firma.ad, firma.iletisim].where((s) => s.isNotEmpty).join(' · '),
                    style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700), maxLines: 1),
            ],
          ),
        ),
        pw.SizedBox(width: 3 * _mm),
        // Koderra Bilet imzası: program ikonu, adı ve geliştiricisi (tüm firmalarda aynı)
        pw.Image(ikon, width: 7 * _mm, height: 7 * _mm),
        pw.SizedBox(width: 1.5 * _mm),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.center,
          children: [
            pw.Text(Koderra.urunAdi, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: lacivert)),
            pw.Text(Koderra.gelistirici, style: const pw.TextStyle(fontSize: 5.5, color: PdfColors.grey700)),
          ],
        ),
      ]),
    );

    return pw.Container(
      width: 210 * _mm,
      height: yukseklikMm * _mm - (yukseklikMm == 148.5 ? 1.5 : 0),
      padding: const pw.EdgeInsets.fromLTRB(7 * _mm, 7 * _mm, 7 * _mm, 6 * _mm),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Container(width: 3.5 * _mm, decoration: pw.BoxDecoration(color: renk, borderRadius: pw.BorderRadius.circular(2))),
        pw.SizedBox(width: 4 * _mm),
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
            pw.Expanded(
              child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
                pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [ust, govde])),
                pw.SizedBox(width: 5 * _mm),
                kocan,
              ]),
            ),
            alt,
          ]),
        ),
      ]),
    );
  }

  static Future<void> yazdir(Uint8List pdf, BaskiFormati f, String ad) => Printing.layoutPdf(
        name: ad,
        format: f == BaskiFormati.a4Ikili ? PdfPageFormat.a4 : PdfPageFormat.a5.landscape,
        onLayout: (_) async => pdf,
      );

  static Future<void> paylas(Uint8List pdf, String dosyaAdi) => Printing.sharePdf(bytes: pdf, filename: dosyaAdi);
}
