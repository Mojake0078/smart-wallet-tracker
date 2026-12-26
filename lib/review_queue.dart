// رسايل بنكية المحلّل ما قدرش يحوّلها لمعاملة.
//
// قبل كده الرسالة دي كانت بتفضل في صندوق النظام والتطبيق بيكتب في اللوج عددها
// بس، فالمستخدم ما كانش يشوفها أبداً. الملف ده بيمسك النص **زي ما هو** (مفيش
// تنضيف ولا إعادة كتابة) وبيستخرج اللي النص بيقوله صريح، عشان نموذج التسجيل
// يبدأ مليان. أي قيمة النص ما قالهاش بتفضل null — النموذج بيسيب الخانة فاضية
// بدل ما يخمّن رقم.
import 'digits.dart';
import 'last4.dart';

/// حالة الرسالة في قايمة المراجعة.
///
/// `pending` ظاهرة للمستخدم ومستنية شغله، و`created` بقت معاملة، و`dismissed`
/// اتشالت بسبب مكتوب، و`ignored` نسخة محفوظة ومش محتاجة شغله: رسالة رفضها
/// المحلّل وكلمة من كلمات «مش فلوس» بتمنعها (كود تحقق، إشعار رصيد)،
/// و`possibleDuplicate` شبه مكررة مستنية قراره: محفوظة بنصها، ومش داخلة في أي
/// مجموع ولا رصيد لحد ما يقول هي حركة تانية ولا إشعار مكرر. الخمسة بيفضلوا في
/// الجدول، فالمرفوضة ما ترجعش تاني حتى لو نفس الرسالة اتقرت من الصندوق في
/// فتحة تانية.
enum ReviewStatus { pending, created, dismissed, ignored, possibleDuplicate }

/// سبب الإهمال اللي بيتعرض للمستخدم. النص هو اللي بيتخزن.
const List<String> kDismissReasons = <String>[
  'مش رسالة بنكية',
  'رسالة تحقق أو عملية مرفوضة',
  'رسالة مكررة',
  'مش عايز أسجلها',
  'سبب تاني',
];

/// رسالة واحدة في قايمة المراجعة، من صف الجدول.
class ReviewMessage {
  const ReviewMessage({
    required this.id,
    required this.messageKey,
    required this.sender,
    required this.body,
    required this.receivedAt,
    required this.status,
    this.dismissReason,
  });

  final int id;

  /// نفس المعرّف اللي صندوق الرسائل بيديه للرسالة، وهو اللي بيمنع التكرار.
  final String messageKey;
  final String sender;

  /// نص الرسالة كما وصل. ده اللي بيتعرض وبيتنسخ للمعاملة، ومفيش حاجة بتعدّله.
  final String body;
  final DateTime? receivedAt;
  final ReviewStatus status;
  final String? dismissReason;

  static ReviewMessage fromRow(Map<String, Object?> row) {
    final String rawStatus = (row['status'] ?? 'pending').toString();
    return ReviewMessage(
      id: row['id'] as int,
      messageKey: (row['message_key'] ?? '').toString(),
      sender: (row['sender'] ?? '').toString(),
      body: (row['body'] ?? '').toString(),
      receivedAt: DateTime.tryParse((row['received_at'] ?? '').toString()),
      status: switch (rawStatus) {
        'created' => ReviewStatus.created,
        'dismissed' => ReviewStatus.dismissed,
        // نسخة محفوظة بس. لو وقعت على `pending` كانت هتتحسب شغل مستني منه،
        // وهي رسالة قررنا إنها مش محتاجة شغله.
        'ignored' => ReviewStatus.ignored,
        // شبه مكررة: محفوظة ومستنية قراره، ومش داخلة في أي مجموع لحد ما
        // يقرر. لو وقعت على `pending` كانت هتتعامل زي أي رسالة عادية.
        'possible_duplicate' => ReviewStatus.possibleDuplicate,
        _ => ReviewStatus.pending,
      },
      dismissReason: row['dismiss_reason']?.toString(),
    );
  }
}

/// اللي النص بيقوله صريح، عشان نموذج التسجيل يفتح بيه.
///
/// كل حقل ممكن يكون null، وده مش عيب: الرسالة اللي المحلّل رفضها غالباً ناقصة
/// أو مش بنكية أصلاً، فالتخمين فيها هو اللي بيضر.
class ReviewPrefill {
  const ReviewPrefill({
    this.amount,
    this.date,
    this.type,
    this.last4,
    this.title,
  });

  final double? amount;
  final DateTime? date;

  /// `debit` أو `credit`. الرسالة اللي ما تقولش اتجاه تفضل debit، وده اللي
  /// التطبيق بيعمله في أي رسالة تانية.
  final String? type;
  final String? last4;
  final String? title;

  bool get isEmpty =>
      amount == null && date == null && last4 == null && title == null;
}

/// بيقرا النص من غير ما يغيّره، ويرجّع اللي فيه بوضوح.
///
/// [receivedAt] هو وقت وصول الرسالة، وبيستخدم كتاريخ افتراضي لما النص ما
/// يقولش تاريخ.
ReviewPrefill prefillFromReviewMessage(String body, {DateTime? receivedAt}) {
  final String text = normalizeDigits(body)
      .replaceAll(RegExp(r'[\u200e\u200f\u061c\u202a-\u202e]'), ' ')
      .trim();
  if (text.isEmpty) {
    return ReviewPrefill(date: receivedAt);
  }

  return ReviewPrefill(
    amount: _amount(text),
    date: _date(text) ?? receivedAt,
    type: _direction(text),
    last4: _last4(text),
    title: _title(text),
  );
}

/// رقم المبلغ: لازم يكون ملزوق بعملة أو بكلمة مبلغ، وإلا أي رقم في الرسالة
/// (رقم مرجع، رقم موبايل، رقم محفظة) كان هيبقى مبلغ.
double? _amount(String text) {
  final List<RegExp> patterns = <RegExp>[
    RegExp(
      r'(?:EGP|LE|جم|جنيه(?:\s*مصري)?)\s*([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ),
    RegExp(
      r'([\d,]+(?:\.\d{1,2})?)\s*(?:EGP|LE|جم|جنيه)',
      caseSensitive: false,
    ),
    RegExp(
      r'(?:بمبلغ|مبلغ|بقيمة|قدره|قيمة|for|of|amount)\s*(?:EGP|LE)?\s*([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ),
  ];
  for (final RegExp pattern in patterns) {
    for (final RegExpMatch match in pattern.allMatches(text)) {
      final String digits = match.group(1)!.replaceAll(',', '');
      final double? value = double.tryParse(digits);
      if (value == null || value <= 0 || value >= 1000000000) continue;
      return value;
    }
  }
  return null;
}

/// تاريخ العملية: 10/12/2026 أو 10-12-2026 (يوم/شهر/سنة، الشكل المصري) أو
/// 2026-12-10. تاريخ مستحيل (32/13) بيترجع null بدل ما يتصلّح بالتخمين.
DateTime? _date(String text) {
  final RegExpMatch? iso = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
  if (iso != null) {
    return _safeDate(
      int.parse(iso.group(1)!),
      int.parse(iso.group(2)!),
      int.parse(iso.group(3)!),
    );
  }
  final RegExpMatch? dmy = RegExp(r'(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})')
      .firstMatch(text);
  if (dmy != null) {
    return _safeDate(
      int.parse(dmy.group(3)!),
      int.parse(dmy.group(2)!),
      int.parse(dmy.group(1)!),
    );
  }
  return null;
}

DateTime? _safeDate(int year, int month, int day) {
  if (year < 2000 ||
      year > 2100 ||
      month < 1 ||
      month > 12 ||
      day < 1 ||
      day > 31) {
    return null;
  }
  final DateTime date = DateTime(year, month, day);
  if (date.month != month || date.day != day) return null;
  return date;
}

String? _direction(String text) {
  if (RegExp(
    r'(رد مبلغ|لقد تم رد|تم رد|استرداد|كاش باك|إضافة|قيد مبلغ|إيداع|استلام مبلغ|تحويل وارد|تم استلام|إلى حسابك|إلى حسابكم|استقبلت|Refund|Reversal|Cashback|credited|received|Deposit|Top-up)',
    caseSensitive: false,
  ).hasMatch(text)) {
    return 'credit';
  }
  return 'debit';
}

String? _last4(String text) {
  // نفس القاعدة اللي في last4.dart: القناع بيحكم لوحده — آخر قناع في النص،
  // والأرقام اللي بعده لازم تكون أربعة بالظبط، وإلا ما نعرفش الرقم.
  if (hasMaskedTail(text)) return maskedTailLast4(text);
  final RegExpMatch? named = RegExp(
    r'(?:المنتهي|المنتهية|المنتهى|ينتهي|تنتهي|ending|card|بطاقة|حساب)[^\d]{0,12}(\d{4})(?!\d)',
    caseSensitive: false,
  ).firstMatch(text);
  return named?.group(1);
}

/// اسم الطرف اللي الرسالة سمّته (متجر أو مستفيد). مش اسم البنك: ده بيقول
/// البنك، ومش اسم عملية.
String? _title(String text) {
  final RegExpMatch? email = RegExp(r'([a-zA-Z0-9._-]+@[a-zA-Z0-9]+)')
      .firstMatch(text);
  if (email != null) return email.group(1);
  final RegExpMatch? named = RegExp(
    r'(?:لدى|عند|للشراء من|سداد فاتورة|إلى المستفيد|من التاجر|التاجر|من متجر|at|merchant\s*:)\s+(?!حسابك|حسابكم|بطاقتك|بطاقة)([A-Za-z0-9\u0600-\u06FF][A-Za-z0-9\u0600-\u06FF\s._-]{1,40}?)(?=\s+(?:بتاريخ|عبر|بمبلغ|باستخدام|برقم|رقم|في|يوم|الساعة|on|via|for|at)\b|$|[.,،؛])',
    caseSensitive: false,
  ).firstMatch(text);
  final String? value = named?.group(1)?.trim();
  if (value == null || value.length < 2) return null;
  return value;
}
