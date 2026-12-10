// A statement PDF with real, selectable Arabic text. New file; lib/main.dart is
// untouched.
//
// The pdf package ships an Arabic shaper (lib/src/pdf/font/arabic.dart): it maps
// letters to their isolated/final/initial/medial presentation forms, resolves
// the lam-alef ligature, and reorders each word visually. It is only active
// when the app is built with --dart-define=useArabic=true, and that flag turns
// the package's bidi reordering off, so exactly one of the two runs.
//
// The font is embedded from the app's own assets: no network, no download.

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class StatementRow {
  const StatementRow(this.date, this.title, this.type, this.amount);
  final String date;
  final String title;
  final String type;
  final String amount;
}

class PdfTextExport {
  static pw.ThemeData theme(Uint8List regular, Uint8List bold, Uint8List fallback) =>
      pw.ThemeData.withFont(
        base: pw.Font.ttf(regular.buffer.asByteData()),
        bold: pw.Font.ttf(bold.buffer.asByteData()),
        // Noto Naskh Arabic has no '-', '/', '%', '(' or ')'. DejaVu Sans covers
        // them, so dates and punctuation stay real characters instead of empty
        // boxes, and stay in the extracted text.
        fontFallback: <pw.Font>[pw.Font.ttf(fallback.buffer.asByteData())],
      );

  static Future<Uint8List> build({
    required Uint8List fontRegular,
    required Uint8List fontBold,
    required Uint8List fontFallback,
    required List<StatementRow> rows,
    String title = 'محفظتي الذكية — كشف حساب',
    String subtitle = '',
    String totals = '',
  }) async {
    final doc = pw.Document(
      theme: theme(fontRegular, fontBold, fontFallback),
      title: 'كشف حساب',
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(28),
        header: (pw.Context context) => context.pageNumber == 1
            ? pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: <pw.Widget>[
                pw.Text(title, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
                if (subtitle.isNotEmpty) ...<pw.Widget>[
                  pw.SizedBox(height: 4),
                  pw.Text(subtitle, style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
                ],
                pw.SizedBox(height: 12),
                pw.Divider(thickness: 1, color: PdfColors.black),
                _headRow(),
                pw.SizedBox(height: 6),
              ])
            : pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: <pw.Widget>[
                pw.Text(title, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                pw.SizedBox(height: 6),
                _headRow(),
                pw.SizedBox(height: 6),
              ]),
        footer: (pw.Context context) => pw.Align(
          alignment: pw.Alignment.centerLeft,
          child: pw.Text('${context.pageNumber} / ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        ),
        build: (pw.Context context) => <pw.Widget>[
          for (final StatementRow row in rows) ...<pw.Widget>[
            pw.Row(children: <pw.Widget>[
              pw.Expanded(flex: 3, child: pw.Text(row.date, style: const pw.TextStyle(fontSize: 11))),
              pw.Expanded(flex: 6, child: pw.Text(row.title, style: const pw.TextStyle(fontSize: 11))),
              pw.Expanded(flex: 2, child: pw.Text(row.type, style: const pw.TextStyle(fontSize: 11))),
              pw.Expanded(flex: 3, child: pw.Text(row.amount, style: const pw.TextStyle(fontSize: 11))),
            ]),
            pw.SizedBox(height: 4),
            pw.Divider(thickness: 0.5, color: PdfColors.grey400),
            pw.SizedBox(height: 4),
          ],
          if (totals.isNotEmpty) ...<pw.Widget>[
            pw.SizedBox(height: 8),
            pw.Text(totals, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          ],
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _headRow() => pw.Row(children: <pw.Widget>[
        pw.Expanded(flex: 3, child: pw.Text('التاريخ', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold))),
        pw.Expanded(flex: 6, child: pw.Text('الوصف', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold))),
        pw.Expanded(flex: 2, child: pw.Text('النوع', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold))),
        pw.Expanded(flex: 3, child: pw.Text('المبلغ', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold))),
      ]);
}
