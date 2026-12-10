import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'export_csv.dart';
import 'export_pdf_text.dart';
import 'export_xlsx.dart';

enum StatementFormat { pdf, csv, xlsx }

class WalletStatements {
  static const _channel = MethodChannel('smart_wallet/statements');

  static Future<bool> save(
      StatementFormat format,
      List<Map<String, dynamic>> transactions,
      List<Map<String, dynamic>> accounts) async {
    final names = {
      for (final a in accounts) a['id']: a['bank_name'].toString()
    };
    final rows = transactions
        .map((tx) => ExportRow(
              date: DateTime.parse(tx['created_at'] as String),
              title: tx['title'] as String,
              type: tx['type'] == 'credit' ? 'دخل' : 'مصروف',
              amount: (tx['amount'] as num).toDouble(),
              category: tx['category'] as String,
              account: names[tx['account_id']] ?? '',
              rawSms: tx['raw_sms']?.toString() ?? '',
            ))
        .toList(growable: false);
    final Uint8List bytes;
    final String mime;
    switch (format) {
      case StatementFormat.csv:
        // Statement export is separate from backup. It need not carry raw SMS.
        bytes =
            Uint8List.fromList(utf8.encode(CsvExport.build(_withoutSms(rows))));
        mime = 'text/csv';
      case StatementFormat.xlsx:
        bytes = XlsxExport.build(_withoutSms(rows));
        mime =
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case StatementFormat.pdf:
        Future<Uint8List> font(String name) async =>
            (await rootBundle.load('assets/fonts/$name.ttf'))
                .buffer
                .asUint8List();
        bytes = await PdfTextExport.build(
            fontRegular: await font('NotoNaskhArabic-Regular'),
            fontBold: await font('NotoNaskhArabic-Bold'),
            fontFallback: await font('DejaVuSans'),
            rows: rows
                .map((r) => StatementRow(CsvExport.date(r.date), r.title,
                    r.type, '${r.amount.toStringAsFixed(2)} ج.م'))
                .toList());
        mime = 'application/pdf';
    }
    final cache = await _channel.invokeMethod<String>('cachePath');
    if (cache == null) throw StateError('No app cache path');
    final tmp = await Directory(cache).createTemp('wallet-statement-');
    try {
      final file = await File('${tmp.path}/statement.${format.name}')
          .writeAsBytes(bytes, flush: true);
      return (await _channel.invokeMethod<bool>('save', {
            'mime': mime,
            'path': file.path,
            'name': 'wallet-statement.${format.name}',
          })) ??
          false;
    } finally {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    }
  }

  static List<ExportRow> _withoutSms(List<ExportRow> rows) => [
        for (final r in rows)
          ExportRow(
              date: r.date,
              title: r.title,
              type: r.type,
              amount: r.amount,
              category: r.category,
              account: r.account,
              rawSms: ''),
      ];
}
