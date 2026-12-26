// قراية رسالة بنك ملصوقة وتحويلها لحركة مقترحة.
//
// المحلّل نفسه هو اللي بيقرا رسايل البنوك في التطبيق (`SmsReaderV2`)، والملف
// ده بيلفّه بس: بياخد النص، ويرجّع اللي المحلّل فهمه في شكل جاهز للمراجعة،
// وكل حاجة المحلّل ما قالهاش بتتكتب كملاحظة عربية بدل ما تتخمّن.
//
// مفيش تعبير نمطي واحد هنا: أي قراية للمبلغ أو النوع أو المتجر بتيجي من
// المحلّل، عشان الرسالة تتقري بنفس الطريقة اللي التطبيق بيقرا بيها.
library;

import '../../sms_reader_v2.dart';

/// اللي اتقرا من الرسالة، جاهز للمراجعة قبل الحفظ.
class PastedReading {
  const PastedReading({
    this.amount,
    this.type,
    this.title,
    this.categoryId,
    this.accountTail,
    this.balance,
    this.notes = const <String>[],
    this.reason,
    this.rawText = '',
  });

  final double? amount;

  /// 'debit' أو 'credit'.
  final String? type;
  final String? title;
  final String? categoryId;

  /// آخر أربع خانات زي ما الرسالة كتبتهم (ممكن يكون فيها حرف مقنّع).
  final String? accountTail;

  /// الرصيد بعد الحركة لو الرسالة كتبته.
  final double? balance;

  /// كل حاجة المحلّل ما قالهاش، بصيغة المستخدم يقراها.
  final List<String> notes;

  /// سبب عربي لما الرسالة ما اتقريتش كحركة.
  final String? reason;

  /// نص الرسالة زي ما اتلزق، بيتحفظ مع الحركة عشان تفضل معروفة مصدرها.
  final String rawText;

  bool get ok => reason == null && amount != null;
}

const String kPastedNoMovementReason =
    'المحلّل مقدرش يقرا حركة من الرسالة دي: يا إما مفيش مبلغ فيها، يا إما رسالة تحقق، يا إما عملية مرفوضة.';

/// تصنيفات المحلّل العربية (نصوص بيحفظها في عمود التصنيف) ومعرّفاتها عندنا.
const Map<String, String> _parserCategoryIds = <String, String>{
  'طعام وبقالة': 'food',
  'فواتير واتصالات': 'bills',
  'مواصلات ووقود': 'transport',
  'تسوق واشتراكات': 'shopping',
  'تحويلات': 'transfers',
  'دخل واسترداد': 'income',
  'مصاريف عامة': 'other',
};

String categoryIdForParserLabel(String label) =>
    _parserCategoryIds[label] ?? 'other';

/// تصنيف مقترح لنص حركة (وصف كشف أو اسم متجر).
///
/// بيستخدم نفس مصنّف المحلّل (`SmsReaderV2.classify`) بدل قايمة كلمات تانية،
/// فالسطر اللي جاي من كشف بيتصنّف زي ما الرسالة اللي جاية من البنك بتتصنّف.
String categoryIdForText(String text, String type) =>
    categoryIdForParserLabel(SmsReaderV2.classify(text, text, type));

/// بيقرا رسالة بنك ملصوقة.
PastedReading readPastedBankMessage(String raw) {
  final String text = raw.trim();
  if (text.isEmpty) {
    return const PastedReading(reason: 'الصق نص الرسالة الأول');
  }
  // مفيش مُرسِل هنا: النص ملصوق، فالمحلّل بياخد المرسل فاضي وبيستخدم نص
  // الرسالة نفسه في اسم المتجر والتصنيف.
  final ParsedMessage? parsed = SmsReaderV2.parse('', text);
  if (parsed == null) {
    return const PastedReading(reason: kPastedNoMovementReason);
  }

  final List<String> notes = <String>[];
  if (parsed.last4Digits == null) {
    notes.add('الرسالة مفيهاش رقم حساب، فاختار الحساب بنفسك قبل الحفظ.');
  }
  if (parsed.newBalance == null) {
    notes.add(
      'الرسالة مفيهاش الرصيد بعد الحركة، فالرصيد مش هيتحدّث من القراية دي.',
    );
  }
  notes.add(
    'التاريخ مش مقروء من نص الرسالة، فمسجّل بتاريخ النهارده — عدّله لو الرسالة قديمة.',
  );

  return PastedReading(
    rawText: text,
    amount: parsed.amount,
    type: parsed.type,
    title: parsed.merchant,
    categoryId: categoryIdForParserLabel(parsed.category),
    accountTail: parsed.last4Digits,
    balance: parsed.newBalance,
    notes: notes,
  );
}
