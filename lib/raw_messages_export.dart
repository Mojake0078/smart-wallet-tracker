// تصدير الرسايل الخام: كل رسالة محفوظة في القاعدة بنصّها زي ما وصلت، ومرسلها،
// ووقتها، والنتيجة اللي المحلّل بيطلعها دلوقتي.
//
// الملف ده بيخرج من التطبيق بإيد المستخدم: التطبيق مالوش صلاحية إنترنت أصلاً،
// والملف بيوصل من منتقي النظام أو شيت المشاركة. مفيش رفع ومفيش إرسال تلقائي.
//
// الشكل: JSON Lines — كل رسالة سطر JSON واحد. مش CSV: نص الرسالة فيه فواصل
// وعلامات تنصيص وسطور جديدة، والنتيجة كائن صغير جوّاه، فالـCSV محتاج قواعد
// quoting + عمود JSON جوّه خانة، وأي علامة تنصيص غلط بتزحزح كل الأعمدة اللي
// بعدها. في JSONL السطر مستقل، والسطر الجديد جوّه النص بيتكتب `\n`، فمفيش
// إزاحة ومفيش التباس.
import 'dart:convert';

/// رسالة واحدة جاهزة للتصدير.
class RawMessage {
  const RawMessage({
    required this.kind,
    required this.id,
    required this.simulated,
    required this.sender,
    required this.raw,
    this.receivedAt,
    this.recordedAt,
    this.status,
    this.parsed,
  });

  /// `transaction` للرسالة اللي بقت معاملة، و`review_queue` لللي المحلّل
  /// رفضها ولسه في قايمة المراجعة.
  final String kind;
  final int id;
  final bool simulated;
  final String sender;

  /// وقت الرسالة نفسها زي ما هي مكتوبة في القاعدة (مش وقت التسجيل).
  final String? receivedAt;

  /// وقت ما التطبيق سجّل الصف. مش محتوى رسالة، بس بيفرّق بين نسختين من نفس
  /// الرسالة لو حصل.
  final String? recordedAt;
  final String raw;

  /// حالة الرسالة في قايمة المراجعة، وللمعاملات null.
  final String? status;

  /// النتيجة اللي المحلّل بيطلعها دلوقتي. كلها مستخرجة من نص الرسالة.
  final Map<String, Object?>? parsed;

  Map<String, Object?> toJson() => <String, Object?>{
        'kind': kind,
        'id': id,
        'simulated': simulated,
        'sender': sender,
        if (receivedAt != null) 'received_at': receivedAt,
        if (recordedAt != null) 'recorded_at': recordedAt,
        if (status != null) 'status': status,
        'raw': raw,
        'parsed': parsed,
      };

  String toJsonLine() => jsonEncode(toJson());
}

/// الملف بعد ما اتقسّم: كل عنصر في [parts] محتوى ملف كامل.
class RawMessagesFile {
  const RawMessagesFile({
    required this.parts,
    required this.messageCount,
    required this.byteCount,
  });

  final List<String> parts;
  final int messageCount;
  final int byteCount;

  bool get isEmpty => messageCount == 0;

  /// أكبر جزء، للعرض في شاشة التأكيد.
  int get largestPartBytes =>
      parts.fold<int>(0, (int m, String p) => p.length > m ? p.length : m);
}

/// أكبر حجم لجزء واحد. فوق كده بنقسّم بدل ما نقصّ: التصدير الناقص بصمت أسوأ
/// من ملفين.
const int kRawExportPartBytes = 8 * 1024 * 1024;

/// أول سطر في الملف: بيعرّف الملف بعدين، لو اتلاقى على جهاز أو في إيميل
/// من غير سياق. مش رسالة، و`kind` بتقول كده.
Map<String, Object?> rawMessagesHeader({
  required String appVersion,
  required DateTime exportedAt,
  required int messageCount,
}) =>
    <String, Object?>{
      'kind': 'header',
      'format': 'jsonl/1',
      'app_version': appVersion,
      'exported_at': exportedAt.toIso8601String(),
      'messages': messageCount,
    };

/// بيبني الملف من الرسايل. أول سطر تعريف بالملف، وبعده كل رسالة سطر واحد،
/// والأسطر بتتقسّم على أجزاء [partBytes] من غير ما يتقص أي سطر.
RawMessagesFile buildRawMessagesFile(
  Iterable<RawMessage> messages, {
  int partBytes = kRawExportPartBytes,
  String? appVersion,
  DateTime? exportedAt,
}) {
  final List<RawMessage> all = messages.toList();
  final List<String> parts = <String>[];
  final StringBuffer current = StringBuffer();
  int count = 0;
  int bytes = 0;

  if (appVersion != null && exportedAt != null) {
    final String header =
        '${jsonEncode(rawMessagesHeader(appVersion: appVersion, exportedAt: exportedAt, messageCount: all.length))}\n';
    current.write(header);
    bytes += utf8.encode(header).length;
  }

  void flush() {
    if (current.isEmpty) return;
    parts.add(current.toString());
    current.clear();
  }

  for (final RawMessage message in all) {
    final String line = '${message.toJsonLine()}\n';
    // الجزء اللي فيه سطر واحد أكبر من الحد بيفضل سطر واحد: السطر ما بيتقصّش.
    if (current.isNotEmpty && current.length + line.length > partBytes) {
      flush();
    }
    current.write(line);
    count++;
    bytes += utf8.encode(line).length;
  }
  flush();

  return RawMessagesFile(
    parts: parts,
    messageCount: count,
    byteCount: bytes,
  );
}

/// اسم الجزء: جزء واحد بياخد الاسم من غير رقم، وأكتر من جزء بياخدوا أرقام.
String rawMessagesFileName(int part, int totalParts, DateTime when) {
  String two(int v) => v.toString().padLeft(2, '0');
  final String stamp =
      '${when.year}-${two(when.month)}-${two(when.day)}';
  if (totalParts <= 1) return 'raw-messages-$stamp.jsonl';
  return 'raw-messages-$stamp-part-$part-of-$totalParts.jsonl';
}
