/// قارئ ZIP صغير للاختبارات: بيقرا الملفات المخزّنة (بدون ضغط) من ملف xlsx
/// اللي `buildOraXlsx` بيطلعه.
///
/// مفيش حزمة ZIP في المشروع (وممنوع نضيف)، والكاتب بيستخدم طريقة التخزين،
/// فقراءة العناوين المحلية كافية: كل عنوان بيقول طول الاسم والطول الإضافي
/// وحجم المحتوى، وبعده المحتوى نفسه.
library;

import 'dart:convert';
import 'dart:typed_data';

Map<String, String> readStoredZip(Uint8List bytes) {
  final ByteData data = ByteData.sublistView(bytes);
  final Map<String, String> files = <String, String>{};
  int offset = 0;
  while (offset + 30 <= bytes.length &&
      data.getUint32(offset, Endian.little) == 0x04034b50) {
    final int method = data.getUint16(offset + 8, Endian.little);
    final int size = data.getUint32(offset + 18, Endian.little);
    final int nameLength = data.getUint16(offset + 26, Endian.little);
    final int extraLength = data.getUint16(offset + 28, Endian.little);
    final String name = utf8.decode(
      bytes.sublist(offset + 30, offset + 30 + nameLength),
    );
    final int start = offset + 30 + nameLength + extraLength;
    final List<int> content = bytes.sublist(start, start + size);
    files[name] = method == 0 ? utf8.decode(content) : '<deflated>';
    offset = start + size;
  }
  return files;
}
