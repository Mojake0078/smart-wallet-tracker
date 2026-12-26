// قراية كشف حساب من ملف CSV.
//
// أول صيغة بنستوردها هي CSV لأنها أسهل حاجة البنك بيطلعها: تاريخ ومبلغ ووصف،
// وبعدها معاينة وتأكيد قبل أي تسجيل. الملف ده بيقرا الملف ويرجّع كل سطر بحالته:
// اللي اتقرا، واللي ما اتقراش وليه — مفيش سطر بيتسجل من غير ما يبان للمستخدم،
// ومفيش رقم بيتخمّن.
//
// الصيغة مش صيغة واحدة: فيه ملفات بعناوين (تاريخ/مبلغ/وصف)، وفيه ملفات من
// غير عناوين، وفيه اللي بيفصل مدين عن دائن في عمودين. التلاتة بيتقروا هنا.
library;

import '../../digits.dart';

/// سطر واحد من الكشف.
class StatementLine {
  const StatementLine({
    required this.lineNumber,
    this.date,
    this.amount,
    this.description = '',
    this.type = 'debit',
    this.issue,
  });

  /// رقم السطر في الملف زي ما المستخدم هيشوفه في محرر النصوص.
  final int lineNumber;
  final DateTime? date;
  final double? amount;
  final String description;

  /// 'debit' أو 'credit'.
  final String type;

  /// سبب عربي لما السطر مايتسجلش.
  final String? issue;

  bool get ok => issue == null && date != null && amount != null;
}

/// الملف كله بعد القراية.
class StatementReading {
  const StatementReading({
    this.lines = const <StatementLine>[],
    this.fileReason,
    this.notes = const <String>[],
  });

  final List<StatementLine> lines;

  /// سبب عربي لما الملف كله مايتقريش.
  final String? fileReason;

  /// ملاحظات على طريقة القراية (مفيش عناوين، اتجاه الأرقام، صيغة التاريخ).
  final List<String> notes;

  List<StatementLine> get ready =>
      lines.where((StatementLine line) => line.ok).toList();

  int get readyCount => ready.length;

  int get skippedCount => lines.length - readyCount;

  /// مجموع اللي هيتسجل، بالإشارة اللي هتتسجل بيها.
  double get readyTotal => ready.fold<double>(
    0,
    (double sum, StatementLine line) => sum + (line.amount ?? 0),
  );
}

const String kStatementEmptyReason = 'الملف فاضي';
const String kStatementNoRowsReason = 'مفيش سطور مفهومة في الملف';
const String kStatementNoDateReason = 'مفيش تاريخ مفهوم في السطر';
const String kStatementNoAmountReason = 'مفيش مبلغ مفهوم في السطر';
const String kStatementZeroAmountReason = 'المبلغ صفر';

const Set<String> _dateHeaders = <String>{
  'التاريخ',
  'تاريخ',
  'تاريخ العملية',
  'تاريخ الحركة',
  'date',
  'transaction date',
  'value date',
  'posting date',
};

const Set<String> _amountHeaders = <String>{
  'المبلغ',
  'مبلغ',
  'القيمة',
  'قيمة',
  'amount',
  'value',
  'transaction amount',
};

const Set<String> _debitHeaders = <String>{
  'مدين',
  'مصروف',
  'مسحوب',
  'سحب',
  'debit',
  'withdrawal',
  'out',
  'paid out',
};

const Set<String> _creditHeaders = <String>{
  'دائن',
  'إيداع',
  'ايداع',
  'وارد',
  'credit',
  'deposit',
  'in',
  'paid in',
};

const Set<String> _descriptionHeaders = <String>{
  'الوصف',
  'وصف',
  'البيان',
  'بيان',
  'التفاصيل',
  'تفاصيل',
  'وصف العملية',
  'description',
  'details',
  'narration',
  'remarks',
  'reference',
};

final RegExp _currencyTokens = RegExp(
  r'ج\.م|جنيه|جم|EGP|LE|USD|\$',
  caseSensitive: false,
);

/// بيقرا ملف كشف حساب.
///
/// [direction]: 'auto' بيقرا السالب مصروف والموجب دخل، و'debit' بياخد كل
/// الأرقام مصاريف، و'credit' بياخدها دخل. الاختيار ده للمستخدم في الشاشة،
/// والافتراضي هو اللي الملف بيقوله.
StatementReading readStatementCsv(String text, {String direction = 'auto'}) {
  final String body = text.replaceAll('\uFEFF', '');
  final List<String> rawLines = body.split(RegExp(r'\r\n|\r|\n'));
  final List<int> numbers = <int>[];
  final List<String> lines = <String>[];
  for (int i = 0; i < rawLines.length; i++) {
    if (rawLines[i].trim().isEmpty) continue;
    numbers.add(i + 1);
    lines.add(rawLines[i]);
  }
  if (lines.isEmpty)
    return const StatementReading(fileReason: kStatementEmptyReason);

  final String delimiter = _delimiterOf(lines.first);
  final List<List<String>> rows = <List<String>>[
    for (final String line in lines) _mergeThousands(_split(line, delimiter)),
  ];

  final Map<String, int>? header = _headerMap(rows.first);
  final List<String> notes = <String>[];
  int start = 0;
  if (header != null) {
    start = 1;
    notes.add('العناوين اتقريت من أول سطر في الملف.');
  } else {
    notes.add(
      'مفيش سطر عناوين، فبنقرا كل سطر: أول تاريخ فيه، وبعده أول مبلغ، والباقي وصف.',
    );
  }
  notes.add('التواريخ اتقريت يوم/شهر/سنة.');

  final List<StatementLine> parsed = <StatementLine>[];
  for (int i = start; i < rows.length; i++) {
    parsed.add(
      header != null
          ? _lineFromHeaderRow(rows[i], numbers[i], header, direction)
          : _lineFromLooseRow(rows[i], numbers[i], direction),
    );
  }
  if (parsed.isEmpty) {
    return StatementReading(
      lines: parsed,
      notes: notes,
      fileReason: kStatementNoRowsReason,
    );
  }
  final List<StatementLine> ready = parsed
      .where((StatementLine line) => line.ok)
      .toList();
  if (ready.isEmpty) {
    notes.add('كل السطور فيها مشكلة، فمفيش حاجة هتتسجل من الملف ده.');
  } else if (direction == 'auto' &&
      ready.every((StatementLine line) => line.type == 'credit')) {
    notes.add(
      'كل الأرقام في الملف موجبة فاتقريت دخل. لو دي مصاريف، اختار «كل الأرقام مصاريف».',
    );
  }
  return StatementReading(lines: parsed, notes: notes);
}

String _delimiterOf(String line) {
  final int commas = ','.allMatches(line).length;
  final int semis = ';'.allMatches(line).length;
  final int tabs = '\t'.allMatches(line).length;
  if (semis >= commas && semis >= tabs && semis > 0) return ';';
  if (tabs >= commas && tabs > 0) return '\t';
  return ',';
}

List<String> _split(String line, String delimiter) {
  final List<String> cells = <String>[];
  final StringBuffer current = StringBuffer();
  bool quoted = false;
  for (int i = 0; i < line.length; i++) {
    final String ch = line[i];
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < line.length && line[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        current.write(ch);
      }
      continue;
    }
    if (ch == '"') {
      quoted = true;
    } else if (ch == delimiter) {
      cells.add(current.toString().trim());
      current.clear();
    } else {
      current.write(ch);
    }
  }
  cells.add(current.toString().trim());
  return cells;
}

/// «1,240.50» غير محاطة بعلامات اقتباس بتتقسم خانتين. الخانتين دول بيرجعوا
/// رقم واحد، لأن التاني تلات أرقام بالظبط.
final RegExp _groupOfThree = RegExp(r'^\d{3}(\.\d{1,2})?$');
final RegExp _wholeNumber = RegExp(r'^-?\d+$');

List<String> _mergeThousands(List<String> cells) {
  final List<String> merged = <String>[];
  for (final String cell in cells) {
    if (merged.isNotEmpty &&
        _wholeNumber.hasMatch(merged.last) &&
        _groupOfThree.hasMatch(cell)) {
      merged[merged.length - 1] = '${merged.last},$cell';
      continue;
    }
    merged.add(cell);
  }
  return merged;
}

Map<String, int>? _headerMap(List<String> row) {
  final Map<String, int> map = <String, int>{};
  for (int i = 0; i < row.length; i++) {
    final String cell = row[i].toLowerCase().trim();
    if (cell.isEmpty) continue;
    if (!map.containsKey('date') && _dateHeaders.contains(cell)) {
      map['date'] = i;
    } else if (!map.containsKey('amount') && _amountHeaders.contains(cell)) {
      map['amount'] = i;
    } else if (!map.containsKey('debit') && _debitHeaders.contains(cell)) {
      map['debit'] = i;
    } else if (!map.containsKey('credit') && _creditHeaders.contains(cell)) {
      map['credit'] = i;
    } else if (!map.containsKey('description') &&
        _descriptionHeaders.contains(cell)) {
      map['description'] = i;
    }
  }
  if (!map.containsKey('date')) return null;
  if (!map.containsKey('amount') &&
      !map.containsKey('debit') &&
      !map.containsKey('credit')) {
    return null;
  }
  return map;
}

String _cell(List<String> row, Map<String, int> header, String key) {
  final int? index = header[key];
  if (index == null || index >= row.length) return '';
  return row[index];
}

StatementLine _lineFromHeaderRow(
  List<String> row,
  int lineNumber,
  Map<String, int> header,
  String direction,
) {
  final DateTime? date = parseStatementDate(_cell(row, header, 'date'));
  final double? debit = header.containsKey('debit')
      ? parseStatementAmount(_cell(row, header, 'debit'))
      : null;
  final double? credit = header.containsKey('credit')
      ? parseStatementAmount(_cell(row, header, 'credit'))
      : null;
  final double? amount = header.containsKey('amount')
      ? parseStatementAmount(_cell(row, header, 'amount'))
      : null;
  final String description = _cell(row, header, 'description');

  if (date == null) {
    return StatementLine(
      lineNumber: lineNumber,
      description: description,
      issue: kStatementNoDateReason,
    );
  }
  final double? value = _pickAmount(
    debit: debit,
    credit: credit,
    amount: amount,
  );
  if (value == null) {
    return StatementLine(
      lineNumber: lineNumber,
      date: date,
      description: description,
      issue: kStatementNoAmountReason,
    );
  }
  if (value == 0) {
    return StatementLine(
      lineNumber: lineNumber,
      date: date,
      description: description,
      issue: kStatementZeroAmountReason,
    );
  }
  return StatementLine(
    lineNumber: lineNumber,
    date: date,
    amount: value.abs(),
    description: description,
    type: _resolveType(
      debit: debit,
      credit: credit,
      amount: value,
      direction: direction,
    ),
  );
}

StatementLine _lineFromLooseRow(
  List<String> row,
  int lineNumber,
  String direction,
) {
  DateTime? date;
  int dateIndex = -1;
  for (int i = 0; i < row.length; i++) {
    final DateTime? parsed = parseStatementDate(row[i]);
    if (parsed != null) {
      date = parsed;
      dateIndex = i;
      break;
    }
  }
  double? amount;
  int amountIndex = -1;
  for (int i = 0; i < row.length; i++) {
    if (i == dateIndex) continue;
    final double? parsed = parseStatementAmount(row[i]);
    if (parsed != null) {
      amount = parsed;
      amountIndex = i;
      break;
    }
  }
  String description = '';
  for (int i = 0; i < row.length; i++) {
    if (i == dateIndex || i == amountIndex) continue;
    final String cell = row[i].trim();
    if (cell.isEmpty || parseStatementAmount(cell) != null) continue;
    if (cell.length > description.length) description = cell;
  }
  if (date == null) {
    return StatementLine(
      lineNumber: lineNumber,
      description: description,
      issue: kStatementNoDateReason,
    );
  }
  if (amount == null) {
    return StatementLine(
      lineNumber: lineNumber,
      date: date,
      description: description,
      issue: kStatementNoAmountReason,
    );
  }
  if (amount == 0) {
    return StatementLine(
      lineNumber: lineNumber,
      date: date,
      description: description,
      issue: kStatementZeroAmountReason,
    );
  }
  return StatementLine(
    lineNumber: lineNumber,
    date: date,
    amount: amount.abs(),
    description: description,
    type: _resolveType(amount: amount, direction: direction),
  );
}

double? _pickAmount({double? debit, double? credit, double? amount}) {
  if (debit != null && debit != 0) return debit;
  if (credit != null && credit != 0) return credit;
  if (amount != null) return amount;
  return null;
}

String _resolveType({
  double? debit,
  double? credit,
  required double amount,
  required String direction,
}) {
  if (debit != null && debit != 0) return 'debit';
  if (credit != null && credit != 0) return 'credit';
  if (direction == 'debit') return 'debit';
  if (direction == 'credit') return 'credit';
  return amount < 0 ? 'debit' : 'credit';
}

/// المبلغ من خانة في الكشف: أرقام عربية، فواصل آلاف، عملة، أقواس للسالب.
double? parseStatementAmount(String raw) {
  String text = normalizeDigits(raw).trim();
  if (text.isEmpty) return null;
  bool negative = false;
  if (text.startsWith('(') && text.endsWith(')')) {
    negative = true;
    text = text.substring(1, text.length - 1).trim();
  }
  text = text.replaceAll(_currencyTokens, '');
  // الفاصلة العشرية العربية بتبقى نقطة قبل كده في `normalizeDigits`، فالسطر
  // ده بيشيل فاصلة الآلاف والمسافات بس.
  text = text.replaceAll(RegExp(r'[\s\u00A0,\u066C]'), '');
  if (text.endsWith('-')) {
    negative = true;
    text = text.substring(0, text.length - 1);
  }
  if (text.startsWith('-')) {
    negative = true;
    text = text.substring(1);
  }
  if (text.startsWith('+')) text = text.substring(1);
  final double? value = double.tryParse(text);
  if (value == null || !value.isFinite) return null;
  return negative ? -value : value;
}

/// التاريخ من خانة في الكشف. الصيغة المصرية (يوم/شهر/سنة) هي الافتراض.
DateTime? parseStatementDate(String raw) {
  final String text = normalizeDigits(raw).trim();
  if (text.isEmpty) return null;
  final RegExpMatch? iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})')
      .firstMatch(text);
  if (iso != null) {
    return _buildDate(
      int.parse(iso[1]!),
      int.parse(iso[2]!),
      int.parse(iso[3]!),
    );
  }
  final RegExpMatch? dmy = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})')
      .firstMatch(text);
  if (dmy != null) {
    int year = int.parse(dmy[3]!);
    if (year < 100) year += 2000;
    return _buildDate(year, int.parse(dmy[2]!), int.parse(dmy[1]!));
  }
  return null;
}

DateTime? _buildDate(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final DateTime value = DateTime(year, month, day);
  if (value.year != year || value.month != month || value.day != day) {
    return null;
  }
  return value;
}
