// PDF export without a package: one A4 page carrying the statement as an image.
//
// Why an image and not text: an Arabic PDF needs an embedded font plus Arabic
// shaping (letter joining and bidi). Flutter already does both when it draws a
// widget, so the app renders the statement and this file wraps those pixels in
// a real PDF. The trade-off is honest: the page prints and shares correctly,
// but its text cannot be selected or searched. A text PDF needs a shaping
// engine and a font file in the app, which is a bigger decision than this item.
//
// New file; lib/main.dart is untouched.

import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

class PdfExport {
  static const double a4Width = 595.28;
  static const double a4Height = 841.89;

  static Uint8List _ascii(String text) => Uint8List.fromList(utf8.encode(text));

  /// A PDF text string is PDFDocEncoding unless it starts with the UTF-16BE
  /// byte-order mark, so an Arabic title is written as a hex UTF-16BE string.
  static String _utf16Hex(String text) {
    final buffer = StringBuffer('FEFF');
    for (final int unit in text.codeUnits) {
      buffer.write(unit.toRadixString(16).padLeft(4, '0').toUpperCase());
    }
    return buffer.toString();
  }

  /// [rgb] is width * height * 3 bytes, top row first, no padding.
  static Uint8List imagePage({
    required int width,
    required int height,
    required Uint8List rgb,
    String title = 'كشف حساب',
    double margin = 24,
  }) {
    if (rgb.length != width * height * 3) {
      throw ArgumentError('rgb is ${rgb.length} bytes, expected ${width * height * 3}');
    }

    final image = Uint8List.fromList(ZLibCodec(level: 6).encode(rgb));

    final maxW = a4Width - margin * 2;
    final maxH = a4Height - margin * 2;
    final scale = (maxW / width) < (maxH / height) ? maxW / width : maxH / height;
    final drawW = width * scale;
    final drawH = height * scale;
    final x = (a4Width - drawW) / 2;
    final y = (a4Height - drawH) / 2;

    final content = 'q\n'
        '${drawW.toStringAsFixed(2)} 0 0 ${drawH.toStringAsFixed(2)} '
        '${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} cm\n'
        '/Im0 Do\n'
        'Q\n';
    final contentBytes = _ascii(content);

    final out = BytesBuilder();
    final offsets = <int, int>{};

    void write(String text) => out.add(_ascii(text));

    void startObject(int number) {
      offsets[number] = out.length;
      write('$number 0 obj\n');
    }

    write('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');

    startObject(1);
    write('<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

    startObject(2);
    write('<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n');

    startObject(3);
    write('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 '
        '${a4Width.toStringAsFixed(2)} ${a4Height.toStringAsFixed(2)}] '
        '/Resources << /XObject << /Im0 4 0 R >> >> /Contents 5 0 R >>\nendobj\n');

    startObject(4);
    write('<< /Type /XObject /Subtype /Image /Width $width /Height $height '
        '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode '
        '/Length ${image.length} >>\nstream\n');
    out.add(image);
    write('\nendstream\nendobj\n');

    startObject(5);
    write('<< /Length ${contentBytes.length} >>\nstream\n');
    out.add(contentBytes);
    write('endstream\nendobj\n');

    startObject(6);
    write('<< /Title <${_utf16Hex(title)}> /Producer (Smart Wallet Tracker) >>\nendobj\n');

    final xrefOffset = out.length;
    final count = offsets.length + 1;
    write('xref\n0 $count\n');
    write('0000000000 65535 f \n');
    for (var i = 1; i <= offsets.length; i++) {
      write('${offsets[i]!.toString().padLeft(10, '0')} 00000 n \n');
    }
    write('trailer\n<< /Size $count /Root 1 0 R /Info 6 0 R >>\n');
    write('startxref\n$xrefOffset\n%%EOF\n');

    return out.takeBytes();
  }

  /// Drops the alpha channel of RGBA bytes, which is what a Flutter capture
  /// returns. The caller paints an opaque background, so alpha is not needed.
  static Uint8List rgbFromRgba(Uint8List rgba) {
    final pixels = rgba.length ~/ 4;
    final rgb = Uint8List(pixels * 3);
    for (var i = 0; i < pixels; i++) {
      rgb[i * 3] = rgba[i * 4];
      rgb[i * 3 + 1] = rgba[i * 4 + 1];
      rgb[i * 3 + 2] = rgba[i * 4 + 2];
    }
    return rgb;
  }
}
