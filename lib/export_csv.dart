// CSV export of a statement. New file; lib/main.dart is untouched.
//
// Two details decide whether the file opens correctly in Excel on an Arabic
// Windows: the UTF-8 byte-order mark (without it Excel reads the file as
// Windows-1256 and every Arabic letter becomes garbage) and CRLF line ends.
// Amounts are written with a plain dot and no thousands separator, so the cell
// is a number and not text.

class ExportRow {
  const ExportRow({
    required this.date,
    required this.title,
    required this.type,
    required this.amount,
    required this.category,
    required this.account,
    required this.rawSms,
  });

  final DateTime date;
  final String title;
  final String type;
  final double amount;
  final String category;
  final String account;
  final String rawSms;
}

class CsvExport {
  static const String bom = '\uFEFF';
  static const String crlf = '\r\n';

  static const List<String> header = <String>[
    'التاريخ',
    'الوقت',
    'الحساب',
    'الوصف',
    'النوع',
    'المبلغ',
    'الفئة',
    'نص الرسالة',
  ];

  /// RFC 4180: a field with a comma, a quote or a line break is quoted, and a
  /// quote inside it is doubled.
  static String escape(String value, String separator) {
    final needsQuote = value.contains(separator) ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuote) return value;
    return '"${value.replaceAll('"', '""')}"';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

  static String time(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}:${_two(d.second)}';

  /// A dot decimal and no grouping: `1234.56`, never `1,234.56` and never
  /// `1234,56` (which is what an Arabic locale would produce).
  static String amount(double value) => value.toStringAsFixed(2);

  static String build(List<ExportRow> rows, {String separator = ','}) {
    final buffer = StringBuffer()
      ..write(bom)
      ..write(header.map((String h) => escape(h, separator)).join(separator))
      ..write(crlf);
    for (final ExportRow row in rows) {
      buffer
        ..write(<String>[
          date(row.date),
          time(row.date),
          escape(row.account, separator),
          escape(row.title, separator),
          escape(row.type, separator),
          amount(row.amount),
          escape(row.category, separator),
          escape(row.rawSms, separator),
        ].join(separator))
        ..write(crlf);
    }
    return buffer.toString();
  }
}
