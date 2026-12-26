/// كاتب PDF صغير: بيحوّل صفحات صور RGB مضغوطة لملف PDF واحد.
///
/// ليه صور مش نص: التطبيق ممنوع عليه يضيف حزم، وكتابة نص عربي في PDF محتاجة
/// تشكيل الحروف (وصل وفصل) وتضمين خط وترتيب ثنائي الاتجاه — الشغل ده كله
/// بيعمله محرك الرسم بتاع Flutter صح. فالصفحة بتترسم بالخط الحقيقي
/// (`ora_pdf.dart`) وبتتحوّل صورة، والملف هنا بيغلّفها في PDF قياسي.
///
/// اللي بيتحفظ في الملف: صفحة A4، صورة RGB مضغوطة بـFlate (zlib)، ومعلومات
/// الملف. مفيش أي مكتبة خارجية ومفيش أي اتصال بالشبكة.
///
/// حدود معروفة: النص في الملف صورة، فمش بيتحدد بالماوس ولا بيتنسخ من قارئ
/// PDF. ده مذكور للمستخدم في شاشة التصدير، مش مخفي.
library;

import 'dart:convert';
import 'dart:typed_data';

/// بيبني ملف PDF من صفحات جاهزة.
///
/// [rgbFlatePages] بايتات RGB (3 بايت للبكسل) مضغوطة بـzlib لكل صفحة،
/// و[width]/[height] مقاس الصورة بالبكسل، والصفحة بتتعرض بمقاس A4 بالنقاط.
Uint8List buildOraPdfFromRgbPages(
  List<Uint8List> rgbFlatePages, {
  required int width,
  required int height,
  String title = 'تقرير',
}) {
  if (rgbFlatePages.isEmpty) {
    throw ArgumentError('PDF من غير صفحات مش ملف');
  }
  const double pageWidthPt = 595.276;
  const double pageHeightPt = 841.89;
  final int pageCount = rgbFlatePages.length;

  // ترتيب الكائنات: 1 كتالوج، 2 صفحات، 3 معلومات، وبعدهم لكل صفحة
  // (صورة، محتوى، صفحة) — يعني 3 كائنات للصفحة.
  final List<int> imageIds = <int>[
    for (int i = 0; i < pageCount; i++) 4 + 3 * i,
  ];
  final List<int> contentIds = <int>[
    for (int i = 0; i < pageCount; i++) 5 + 3 * i,
  ];
  final List<int> pageIds = <int>[
    for (int i = 0; i < pageCount; i++) 6 + 3 * i,
  ];

  final BytesBuilder out = BytesBuilder();
  final List<int> offsets = <int>[];

  void writeText(String text) => out.add(latin1.encode(text));

  void startObject() {
    offsets.add(out.length);
    writeText('${offsets.length} 0 obj\n');
  }

  writeText('%PDF-1.4\n%\u00E2\u00E3\u00CF\u00D3\n');

  startObject();
  writeText('<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

  startObject();
  final StringBuffer kids = StringBuffer();
  for (final int id in pageIds) {
    kids.write('$id 0 R ');
  }
  writeText('<< /Type /Pages /Count $pageCount /Kids [ $kids] >>\nendobj\n');

  startObject();
  writeText(
    '<< /Producer (Smart Wallet) /Title ${_pdfText(title)} >>\nendobj\n',
  );

  for (int i = 0; i < pageCount; i++) {
    final Uint8List data = rgbFlatePages[i];
    startObject();
    writeText(
      '<< /Type /XObject /Subtype /Image /Width $width /Height $height '
      '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode '
      '/Length ${data.length} >>\nstream\n',
    );
    out.add(data);
    writeText('\nendstream\nendobj\n');

    final String content =
        'q\n'
        '${_num(pageWidthPt)} 0 0 ${_num(pageHeightPt)} 0 0 cm\n'
        '/Im0 Do\nQ\n';
    final List<int> contentBytes = latin1.encode(content);
    startObject();
    writeText('<< /Length ${contentBytes.length} >>\nstream\n');
    out.add(contentBytes);
    writeText('endstream\nendobj\n');

    startObject();
    writeText(
      '<< /Type /Page /Parent 2 0 R '
      '/MediaBox [0 0 ${_num(pageWidthPt)} ${_num(pageHeightPt)}] '
      '/Resources << /XObject << /Im0 ${imageIds[i]} 0 R >> >> '
      '/Contents ${contentIds[i]} 0 R >>\nendobj\n',
    );
  }

  final int xrefOffset = out.length;
  writeText('xref\n0 ${offsets.length + 1}\n');
  writeText('0000000000 65535 f \n');
  for (final int offset in offsets) {
    writeText('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  writeText(
    'trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R /Info 3 0 R >>\n'
    'startxref\n$xrefOffset\n%%EOF\n',
  );

  return out.takeBytes();
}

String _num(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(3);

/// نص PDF لليونيكود: بيتكتب UTF-16BE بصيغة hex، عشان العربي يطلع صح في
/// خصائص الملف بدل ما يتشوّه.
String _pdfText(String text) {
  final StringBuffer units = StringBuffer('<FEFF');
  for (final int unit in text.codeUnits) {
    units.write(unit.toRadixString(16).padLeft(4, '0').toUpperCase());
  }
  units.write('>');
  return units.toString();
}
