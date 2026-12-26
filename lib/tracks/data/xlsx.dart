/// كاتب ملفات Excel (xlsx) من غير أي حزمة.
///
/// `CONTRIBUTING-TRACKS.md` بيمنع إضافة حزم من غير سؤال، والتطبيق مالوش
/// إنترنت أصلاً. وملف xlsx هو مضغوط ZIP فيه شوية XML، فبنكتبه هنا:
///
///  * ZIP بطريقة «تخزين» (بدون ضغط): صالح تماماً، وإكسل وجوجل شيت بيفتحوه.
///    الضغط هيوفّر حجم بس، والملف أصلاً صغير.
///  * الخلايا الرقمية بتتكتب أرقام حقيقية (`t="n"`)، مش نص، فالجمع في إكسل
///    بيشتغل. الكسور بتاخد تنسيق `#,##0.00`، والأعداد الصحيحة بتتكتب من غير
///    كسور (عدد الحركات مش مبلغ).
///  * النصوص العربية بتتكتب inline (`t="inlineStr"`)، فمفيش جدول نصوص مشترك
///    محتاج يتزامن مع الخلايا.
library;

import 'dart:convert';
import 'dart:typed_data';

/// ورقة واحدة في الملف.
class OraXlsxSheet {
  const OraXlsxSheet({
    required this.name,
    required this.rows,
    this.columnWidths = const <double>[],
  });

  /// اسم التاب. إكسل بيرفض الأسماء اللي فيها `[]:*?/\` أو أطول من 31 حرف،
  /// فالأسماء هنا عربية قصيرة.
  final String name;

  /// الصفوف. أول صف بيتكتب عريض (عنوان الجدول).
  ///
  /// الخلية ممكن تكون نص أو رقم أو `null` (فاضية).
  final List<List<Object?>> rows;

  /// عرض الأعمدة بالحروف (وحدة إكسل). الفاضي يعني العرض الافتراضي.
  final List<double> columnWidths;
}

/// بيبني ملف xlsx كامل من الأوراق.
Uint8List buildOraXlsx(List<OraXlsxSheet> sheets) {
  if (sheets.isEmpty) {
    throw ArgumentError('ملف إكسل من غير أوراق مش ملف');
  }
  final List<_ZipEntry> entries = <_ZipEntry>[
    _ZipEntry('[Content_Types].xml', _utf8(_contentTypes(sheets.length))),
    _ZipEntry('_rels/.rels', _utf8(_rootRels())),
    _ZipEntry('xl/workbook.xml', _utf8(_workbook(sheets))),
    _ZipEntry(
      'xl/_rels/workbook.xml.rels',
      _utf8(_workbookRels(sheets.length)),
    ),
    _ZipEntry('xl/styles.xml', _utf8(_styles())),
  ];
  for (int i = 0; i < sheets.length; i++) {
    entries.add(
      _ZipEntry('xl/worksheets/sheet${i + 1}.xml', _utf8(_sheet(sheets[i]))),
    );
  }
  return _buildZip(entries);
}

List<int> _utf8(String text) => utf8.encode(text);

String _contentTypes(int sheetCount) {
  final StringBuffer overrides = StringBuffer();
  for (int i = 1; i <= sheetCount; i++) {
    overrides.write(
      '<Override PartName="/xl/worksheets/sheet$i.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.'
      'spreadsheetml.worksheet+xml"/>',
    );
  }
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '$overrides'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>';
}

String _rootRels() =>
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
    '</Relationships>';

String _workbook(List<OraXlsxSheet> sheets) {
  final StringBuffer body = StringBuffer();
  for (int i = 0; i < sheets.length; i++) {
    body.write(
      '<sheet name="${_escapeXml(_sheetName(sheets[i].name))}" '
      'sheetId="${i + 1}" r:id="rId${i + 1}"/>',
    );
  }
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets>$body</sheets></workbook>';
}

String _workbookRels(int sheetCount) {
  final StringBuffer body = StringBuffer();
  for (int i = 1; i <= sheetCount; i++) {
    body.write(
      '<Relationship Id="rId$i" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
      'Target="worksheets/sheet$i.xml"/>',
    );
  }
  body.write(
    '<Relationship Id="rId${sheetCount + 1}" '
    'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
    'Target="styles.xml"/>',
  );
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '$body</Relationships>';
}

/// التنسيقات: 0 عادي، 1 عريض (عنوان)، 2 مبلغ بخانتين عشريتين.
String _styles() =>
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<numFmts count="1"><numFmt numFmtId="164" formatCode="#,##0.00"/></numFmts>'
    '<fonts count="2">'
    '<font><sz val="11"/><name val="Calibri"/></font>'
    '<font><b/><sz val="11"/><name val="Calibri"/></font>'
    '</fonts>'
    '<fills count="2"><fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill></fills>'
    '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
    '<cellXfs count="3">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
    '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '</cellXfs>'
    '</styleSheet>';

String _sheet(OraXlsxSheet sheet) {
  final StringBuffer cols = StringBuffer();
  if (sheet.columnWidths.isNotEmpty) {
    cols.write('<cols>');
    for (int i = 0; i < sheet.columnWidths.length; i++) {
      cols.write(
        '<col min="${i + 1}" max="${i + 1}" '
        'width="${sheet.columnWidths[i]}" customWidth="1"/>',
      );
    }
    cols.write('</cols>');
  }

  final StringBuffer body = StringBuffer();
  for (int r = 0; r < sheet.rows.length; r++) {
    final List<Object?> row = sheet.rows[r];
    if (row.isEmpty) continue;
    final int rowNumber = r + 1;
    body.write('<row r="$rowNumber">');
    for (int c = 0; c < row.length; c++) {
      final Object? value = row[c];
      if (value == null) continue;
      final String ref = '${_columnName(c)}$rowNumber';
      if (value is int) {
        body.write('<c r="$ref" t="n"><v>$value</v></c>');
      } else if (value is double || value is num) {
        final String text = (value as num).toDouble().toStringAsFixed(2);
        body.write('<c r="$ref" t="n" s="2"><v>$text</v></c>');
      } else {
        final String style = r == 0 ? ' s="1"' : '';
        body.write(
          '<c r="$ref" t="inlineStr"$style><is><t xml:space="preserve">'
          '${_escapeXml(value.toString())}</t></is></c>',
        );
      }
    }
    body.write('</row>');
  }

  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '$cols<sheetData>$body</sheetData></worksheet>';
}

String _sheetName(String name) {
  final String cleaned = name
      .replaceAll(RegExp(r'[\[\]\:\*\?\/\\]'), ' ')
      .trim();
  final String trimmed = cleaned.length > 31
      ? cleaned.substring(0, 31)
      : cleaned;
  return trimmed.isEmpty ? 'ورقة' : trimmed;
}

/// اسم العمود من رقمه: 0 → A، 26 → AA.
String _columnName(int index) {
  int value = index;
  final StringBuffer out = StringBuffer();
  while (true) {
    out.write(String.fromCharCode(65 + value % 26));
    value = value ~/ 26 - 1;
    if (value < 0) break;
  }
  return out.toString().split('').reversed.join();
}

String _escapeXml(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

class _ZipEntry {
  _ZipEntry(this.name, this.bytes);

  final String name;
  final List<int> bytes;
}

/// ZIP بطريقة التخزين. الحسابات كلها على البايتات، فالملف اللي بيطلع ملف
/// مضغوط صالح، مش مجرد بايتات متشابهة.
Uint8List _buildZip(List<_ZipEntry> entries) {
  final BytesBuilder out = BytesBuilder();
  final List<int> central = <int>[];
  final int dosTime = _dosTime(DateTime.now());
  final int dosDate = _dosDate(DateTime.now());

  for (final _ZipEntry entry in entries) {
    final List<int> nameBytes = utf8.encode(entry.name);
    final int crc = _crc32(entry.bytes);
    final int offset = out.length;

    final ByteData local = ByteData(30);
    local.setUint32(0, 0x04034b50, Endian.little);
    local.setUint16(4, 20, Endian.little); // version needed
    local.setUint16(6, 0x0800, Endian.little); // UTF-8 names
    local.setUint16(8, 0, Endian.little); // stored
    local.setUint16(10, dosTime, Endian.little);
    local.setUint16(12, dosDate, Endian.little);
    local.setUint32(14, crc, Endian.little);
    local.setUint32(18, entry.bytes.length, Endian.little);
    local.setUint32(22, entry.bytes.length, Endian.little);
    local.setUint16(26, nameBytes.length, Endian.little);
    local.setUint16(28, 0, Endian.little);
    out.add(local.buffer.asUint8List());
    out.add(nameBytes);
    out.add(entry.bytes);

    final ByteData cd = ByteData(46);
    cd.setUint32(0, 0x02014b50, Endian.little);
    cd.setUint16(4, 20, Endian.little); // version made by
    cd.setUint16(6, 20, Endian.little); // version needed
    cd.setUint16(8, 0x0800, Endian.little);
    cd.setUint16(10, 0, Endian.little);
    cd.setUint16(12, dosTime, Endian.little);
    cd.setUint16(14, dosDate, Endian.little);
    cd.setUint32(16, crc, Endian.little);
    cd.setUint32(20, entry.bytes.length, Endian.little);
    cd.setUint32(24, entry.bytes.length, Endian.little);
    cd.setUint16(28, nameBytes.length, Endian.little);
    cd.setUint16(30, 0, Endian.little); // extra
    cd.setUint16(32, 0, Endian.little); // comment
    cd.setUint16(34, 0, Endian.little); // disk
    cd.setUint16(36, 0, Endian.little); // internal attrs
    cd.setUint32(38, 0, Endian.little); // external attrs
    cd.setUint32(42, offset, Endian.little);
    central.addAll(cd.buffer.asUint8List());
    central.addAll(nameBytes);
  }

  final int centralOffset = out.length;
  out.add(central);

  final ByteData end = ByteData(22);
  end.setUint32(0, 0x06054b50, Endian.little);
  end.setUint16(4, 0, Endian.little);
  end.setUint16(6, 0, Endian.little);
  end.setUint16(8, entries.length, Endian.little);
  end.setUint16(10, entries.length, Endian.little);
  end.setUint32(12, central.length, Endian.little);
  end.setUint32(16, centralOffset, Endian.little);
  end.setUint16(20, 0, Endian.little);
  out.add(end.buffer.asUint8List());

  return out.takeBytes();
}

int _dosTime(DateTime when) =>
    (when.hour << 11) | (when.minute << 5) | (when.second ~/ 2);

int _dosDate(DateTime when) =>
    ((when.year - 1980) << 9) | (when.month << 5) | when.day;

/// جدول CRC32 القياسي (نفس اللي ZIP بيستخدمه).
final List<int> _crcTable = _buildCrcTable();

List<int> _buildCrcTable() {
  final List<int> table = List<int>.filled(256, 0);
  for (int i = 0; i < 256; i++) {
    int c = i;
    for (int k = 0; k < 8; k++) {
      c = (c & 1) == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    table[i] = c;
  }
  return table;
}

int _crc32(List<int> bytes) {
  int crc = 0xFFFFFFFF;
  for (final int byte in bytes) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}
