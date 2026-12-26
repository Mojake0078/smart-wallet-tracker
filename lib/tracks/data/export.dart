/// تصدير الحركات: نفس الصفوف اللي بتتكتب في CSV وExcel، في مكان واحد.
///
/// تصدير الرسايل الخام موجود من قبل (`raw_messages_export.dart`) وبيصدّر نص
/// الرسالة زي ما وصل. اللي ناقص — وده اللي هنا — الحركات نفسها: التاريخ
/// والمبلغ والتصنيف والحساب، بصيغة تفتح في إكسل وجوجل شيت وتتجمّع.
library;

import 'dart:convert';

import '../../categories.dart' show categoryFor;
import 'labels.dart';
import 'period.dart';
import 'xlsx.dart';

/// أعمدة ملف الحركات، بنفس الترتيب في CSV وExcel.
const List<String> kOraTransactionHeaders = <String>[
  'التاريخ',
  'النوع',
  'المبلغ',
  'التصنيف',
  'الوصف',
  'الحساب',
  'المرسل',
  'مرجع',
  'محاكاة',
];

/// صفوف الحركات في الفترة.
///
/// [transactions] كل الحركات، و[accounts] الحسابات (عشان اسم الحساب يطلع زي
/// ما المستخدم شايفه مش رقم داخلي). [period] فاضي (`null`) يعني كل الحركات.
List<List<Object?>> oraTransactionRows(
  List<Map<String, dynamic>> transactions,
  List<Map<String, dynamic>> accounts, {
  OraPeriod? period,
}) {
  final Map<int, String> accountNames = <int, String>{};
  for (final Map<String, dynamic> account in accounts) {
    final Object? id = account['id'];
    if (id is num) accountNames[id.toInt()] = oraAccountLabel(account);
  }

  final List<Map<String, dynamic>> rows =
      <Map<String, dynamic>>[
        for (final Map<String, dynamic> tx in transactions)
          if (period == null || _inPeriod(tx, period)) tx,
      ]..sort((Map<String, dynamic> a, Map<String, dynamic> b) {
        final DateTime? wa = oraWhenOf(a);
        final DateTime? wb = oraWhenOf(b);
        if (wa == null && wb == null) return 0;
        if (wa == null) return 1;
        if (wb == null) return -1;
        return wa.compareTo(wb);
      });

  return <List<Object?>>[
    kOraTransactionHeaders,
    for (final Map<String, dynamic> tx in rows)
      <Object?>[
        _stamp(tx),
        oraMovementTypeLabel('${tx['type'] ?? ''}'),
        (tx['amount'] as num?)?.toDouble() ?? 0,
        categoryFor(tx['category']?.toString()).label,
        '${tx['title'] ?? ''}',
        tx['account_id'] is num
            ? (accountNames[(tx['account_id'] as num).toInt()] ?? 'حساب محذوف')
            : 'من غير حساب',
        '${tx['source_sender'] ?? ''}',
        '${tx['reference'] ?? ''}',
        oraIsSimulated(tx) ? 'نعم' : 'لا',
      ],
  ];
}

String _stamp(Map<String, dynamic> tx) {
  final DateTime? when = oraWhenOf(tx);
  return when == null ? 'من غير تاريخ' : oraStampForFile(when);
}

bool _inPeriod(Map<String, dynamic> tx, OraPeriod period) {
  final DateTime? when = oraWhenOf(tx);
  if (when == null) return false;
  return period.contains(when);
}

/// ملف CSV: UTF-8 بعلامة BOM في الأول، وسطور CRLF، وعلامات تنصيص على أي
/// خانة فيها فاصلة أو تنصيص أو سطر جديد (RFC 4180).
///
/// الـBOM مش تزيين: من غيره إكسل على ويندوز بيفتح العربي في ملف UTF-8 على
/// إنه ترميز النظام، فالعربي بيطلع رموز.
String buildOraCsv(List<List<Object?>> rows) {
  final StringBuffer out = StringBuffer('\uFEFF');
  for (final List<Object?> row in rows) {
    final List<String> cells = <String>[
      for (final Object? cell in row) _csvCell(cell),
    ];
    out.write(cells.join(','));
    out.write('\r\n');
  }
  return out.toString();
}

String _csvCell(Object? value) {
  if (value == null) return '';
  String text;
  if (value is num) {
    // المبالغ بخانتين عشريتين وبدون فواصل آلاف: إكسل بيقرا الرقم، والفاصلة
    // كانت هتتقري كعمود جديد.
    text = value is int ? '$value' : value.toDouble().toStringAsFixed(2);
  } else {
    text = '$value';
  }
  final bool needsQuotes =
      text.contains(',') ||
      text.contains('"') ||
      text.contains('\n') ||
      text.contains('\r') ||
      text.trim() != text;
  if (!needsQuotes) return text;
  return '"${text.replaceAll('"', '""')}"';
}

/// ورقة إكسل للحركات، بنفس الأعمدة.
OraXlsxSheet oraTransactionsSheet(
  List<List<Object?>> rows, {
  String name = 'الحركات',
}) => OraXlsxSheet(
  name: name,
  rows: rows,
  columnWidths: const <double>[18, 10, 14, 18, 30, 24, 18, 16, 8],
);

/// اسم ملف التصدير: النوع والتاريخ، وأرقام 123.
String oraExportFileName({
  required String prefix,
  required String extension,
  required DateTime when,
}) => '$prefix-${oraDateForFileName(when)}.$extension';

/// الترميز لبايتات جاهزة للحفظ.
List<int> oraUtf8Bytes(String text) => utf8.encode(text);
