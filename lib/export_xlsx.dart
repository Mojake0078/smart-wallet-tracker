// Minimal .xlsx writer: no package, one sheet, inline strings, numbers as
// numbers, and the sheet view set to right-to-left so the columns line up the
// way the app reads. New file; lib/main.dart is untouched.
//
// An .xlsx is a zip of XML parts. This writer stores the entries uncompressed
// (method 0), which the format allows and every reader accepts.

import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

import 'export_csv.dart' show CsvExport, ExportRow;

class _ZipEntry {
  _ZipEntry(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

class _Packed {
  _Packed(this.method, this.data, this.crc, this.rawSize);
  final int method;
  final Uint8List data;
  final int crc;
  final int rawSize;
}

class XlsxExport {
  static const String sheetName = 'المعاملات';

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

  static int _crc32(List<int> bytes) {
    var crc = 0xFFFFFFFF;
    for (final int byte in bytes) {
      crc ^= byte;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
      }
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  static Uint8List _zip(List<_ZipEntry> entries) {
    final out = BytesBuilder();
    final central = BytesBuilder();
    var offset = 0;

    for (final _ZipEntry entry in entries) {
      final nameBytes = utf8.encode(entry.name);
      final crc = _crc32(entry.bytes);
      final deflated = Uint8List.fromList(ZLibCodec(level: 6, raw: true).encode(entry.bytes));
      final useDeflate = deflated.length < entry.bytes.length;
      final packed = _Packed(useDeflate ? 8 : 0, useDeflate ? deflated : entry.bytes, crc, entry.bytes.length);
      final size = packed.data.length;
      final local = ByteData(30);
      local.setUint32(0, 0x04034b50, Endian.little); // local file header
      local.setUint16(4, 20, Endian.little); // version needed
      local.setUint16(6, 0x0800, Endian.little); // UTF-8 names
      local.setUint16(8, packed.method, Endian.little); // 8 deflate, 0 stored
      local.setUint16(10, 0, Endian.little); // time
      local.setUint16(12, 0, Endian.little); // date
      local.setUint32(14, packed.crc, Endian.little);
      local.setUint32(18, size, Endian.little);
      local.setUint32(22, packed.rawSize, Endian.little);
      local.setUint16(26, nameBytes.length, Endian.little);
      local.setUint16(28, 0, Endian.little);
      out.add(local.buffer.asUint8List());
      out.add(nameBytes);
      out.add(packed.data);

      final centralHeader = ByteData(46);
      centralHeader.setUint32(0, 0x02014b50, Endian.little); // central directory
      centralHeader.setUint16(4, 20, Endian.little);
      centralHeader.setUint16(6, 20, Endian.little);
      centralHeader.setUint16(8, 0x0800, Endian.little);
      centralHeader.setUint16(10, packed.method, Endian.little);
      centralHeader.setUint16(12, 0, Endian.little);
      centralHeader.setUint16(14, 0, Endian.little);
      centralHeader.setUint32(16, packed.crc, Endian.little);
      centralHeader.setUint32(20, size, Endian.little);
      centralHeader.setUint32(24, packed.rawSize, Endian.little);
      centralHeader.setUint16(28, nameBytes.length, Endian.little);
      centralHeader.setUint32(42, offset, Endian.little);
      central.add(centralHeader.buffer.asUint8List());
      central.add(nameBytes);

      offset += 30 + nameBytes.length + size;
    }

    final centralBytes = central.takeBytes();
    out.add(centralBytes);
    final end = ByteData(22);
    end.setUint32(0, 0x06054b50, Endian.little);
    end.setUint16(8, entries.length, Endian.little);
    end.setUint16(10, entries.length, Endian.little);
    end.setUint32(12, centralBytes.length, Endian.little);
    end.setUint32(16, offset, Endian.little);
    out.add(end.buffer.asUint8List());
    return out.takeBytes();
  }

  static String _escape(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static String _column(int index) {
    var n = index + 1;
    final buffer = StringBuffer();
    while (n > 0) {
      final rem = (n - 1) % 26;
      buffer.write(String.fromCharCode(65 + rem));
      n = (n - 1) ~/ 26;
    }
    return buffer.toString().split('').reversed.join();
  }

  static String _sheetXml(List<ExportRow> rows) {
    final sheet = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">')
      ..write('<sheetViews><sheetView rightToLeft="1" workbookViewId="0"/></sheetViews>')
      ..write('<cols>')
      ..write('<col min="1" max="2" width="12" customWidth="1"/>')
      ..write('<col min="3" max="3" width="16" customWidth="1"/>')
      ..write('<col min="4" max="4" width="28" customWidth="1"/>')
      ..write('<col min="5" max="7" width="14" customWidth="1"/>')
      ..write('<col min="8" max="8" width="60" customWidth="1"/>')
      ..write('</cols><sheetData>');

    sheet.write('<row r="1">');
    for (var c = 0; c < header.length; c++) {
      sheet.write('<c r="${_column(c)}1" t="inlineStr"><is><t>${_escape(header[c])}</t></is></c>');
    }
    sheet.write('</row>');

    for (var i = 0; i < rows.length; i++) {
      final ExportRow row = rows[i];
      final r = i + 2;
      sheet.write('<row r="$r">');
      final cells = <String>[
        CsvExport.date(row.date),
        CsvExport.time(row.date),
        row.account,
        row.title,
        row.type,
      ];
      for (var c = 0; c < cells.length; c++) {
        sheet.write('<c r="${_column(c)}$r" t="inlineStr"><is><t>${_escape(cells[c])}</t></is></c>');
      }
      sheet.write('<c r="F$r"><v>${row.amount.toStringAsFixed(2)}</v></c>');
      sheet.write('<c r="G$r" t="inlineStr"><is><t>${_escape(row.category)}</t></is></c>');
      sheet.write('<c r="H$r" t="inlineStr"><is><t>${_escape(row.rawSms)}</t></is></c>');
      sheet.write('</row>');
    }
    sheet.write('</sheetData></worksheet>');
    return sheet.toString();
  }

  static Uint8List build(List<ExportRow> rows) {
    const contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '</Types>';

    const rootRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>';

    final workbook = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="${_escape(sheetName)}" sheetId="1" r:id="rId1"/></sheets>'
        '</workbook>';

    const workbookRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
        '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
        '</Relationships>';

    const styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts>'
        '<fills count="1"><fill><patternFill patternType="none"/></fill></fills>'
        '<borders count="1"><border/></borders>'
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        '<cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs>'
        '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
        '</styleSheet>';

    final entries = <_ZipEntry>[
      _ZipEntry('[Content_Types].xml', Uint8List.fromList(utf8.encode(contentTypes))),
      _ZipEntry('_rels/.rels', Uint8List.fromList(utf8.encode(rootRels))),
      _ZipEntry('xl/workbook.xml', Uint8List.fromList(utf8.encode(workbook))),
      _ZipEntry('xl/_rels/workbook.xml.rels', Uint8List.fromList(utf8.encode(workbookRels))),
      _ZipEntry('xl/styles.xml', Uint8List.fromList(utf8.encode(styles))),
      _ZipEntry('xl/worksheets/sheet1.xml', Uint8List.fromList(utf8.encode(_sheetXml(rows)))),
    ];
    return _zip(entries);
  }
}
