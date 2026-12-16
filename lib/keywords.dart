// قايمة الكلمات: كل كلمة ليها معنى (مصروف / دخل / مش فلوس) وحساب اختياري،
// وهي اللي بتقرر الرسالة دي حركة مالية ولا لأ، ولو حركة تروح على أي حساب.
//
// القايمة بتبدأ من الكلمات اللي المحلّل بيستخدمها النهاردة، مش بدالها: يوم ما
// التحديث يركب، كل رسالة كانت بتتسجّل بتفضل بتتسجّل، وكل رسالة كانت بتترمي
// بتفضل بتترمي. الفرق إن الكلمات بقت مكتوبة وقدّام المستخدم، ويقدر يضيف كلمة
// من عنده أو يشيل واحدة.
//
// والقواعد اللي الكلمات بتشتغل بيها:
// - الكلمة اللي من عند المستخدم أقوى من الكلمة الجاهزة: كلمته قرار.
// - الكلمة الأطول أقوى من الأقصر: «رد مبلغ» قبل «رد»، و«استلام مبلغ» قبل
//   «استلام». من غير كده «تم استلام مبلغ» كانت هتتقرا مصروف.
// - الترتيب بين المعاني زي ما المحلّل بيعمله: «مش فلوس» و«ما تمتش» بيتقروا
//   الأول، وبعدهم «دخل»، وأخيراً «مصروف». ده اللي بيمنع رسالة فيها «إيداع»
//   إنها تتقرا مصروف، لأن الكلمة موجودة في المعنيين والقديم بيفوز بالدخل.
// - الكلمة مش بتعمل حساب: لو الكلمة بتشاور على حساب مش موجود أو مقفول، الحركة
//   بتتسجل من غير حساب وبتظهر في «معاملات من غير حساب»، ومحدش بيتخترع حساب.
import 'package:flutter/material.dart';

/// معنى الكلمة: الحركة دي إيه.
enum KeywordMeaning { expense, income, notMoney, declined }

extension KeywordMeaningText on KeywordMeaning {
  String get labelAr => switch (this) {
        KeywordMeaning.expense => 'مصروف',
        KeywordMeaning.income => 'دخل',
        KeywordMeaning.notMoney => 'مش فلوس',
        KeywordMeaning.declined => 'ما تمتش',
      };

  /// لون الشريحة: أحمر للمصروف، أخضر للدخل، رمادي للحالتين اللي مش حركة.
  Color color(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return switch (this) {
      KeywordMeaning.expense =>
        dark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
      KeywordMeaning.income =>
        dark ? const Color(0xFF34D399) : const Color(0xFF047857),
      KeywordMeaning.notMoney || KeywordMeaning.declined =>
        dark ? const Color(0xFF9CA3AF) : const Color(0xFF52606D),
    };
  }
}

/// كلمة واحدة في القايمة، كما هي مخزّنة أو كما هي جاهزة من التطبيق.
class KeywordEntry {
  const KeywordEntry({
    this.id,
    required this.word,
    required this.meaning,
    this.accountId,
    this.accountLabel,
    this.builtIn = false,
    this.onlyWithoutMovement = false,
  });

  /// معرّف الصف في قاعدة البيانات. الجاهزة معرّفها null لحد ما المستخدم
  /// يعدّل فيها أو يشيلها.
  final int? id;
  final String word;
  final KeywordMeaning meaning;

  /// الحساب اللي الكلمة بتربط الحركة بيه. null معناها «الكلمة بتقرر المعنى
  /// بس» — وده حال كل الكلمات الجاهزة.
  final int? accountId;
  final String? accountLabel;
  final bool builtIn;

  /// كلمة «مش فلوس» بس بشرط: بترفض الرسالة لو مفيش فيها حركة حقيقية.
  ///
  /// إشعار الرصيد والعرض بيلزمهم الشرط ده، لأن رسالة الخصم الحقيقية بتنتهي
  /// بـ«رصيدك الحالي هو X»، ولو الكلمة دي خدت الرسالة كلها يبقى الخصم راح.
  /// كلمات كود التحقق والعملية المرفوضة مش كده: دول بيلغوا الرسالة مهما كان
  /// فيها.
  final bool onlyWithoutMovement;

  bool get routesToAccount => accountId != null;

  /// الكلمة إنجليزي ولا عربي؟
  ///
  /// الشاشة عربي، فأي كلمة لاتينية لازم تتعلّم إنها من نص الرسالة نفسه مش
  /// ترجمة. والكلمة اللي في اللغتين بتتكتب مرة واحدة لكل لغة، لأن اللي بيقرر
  /// هو نص الرسالة زي ما البنك كتبه.
  bool get isEnglish {
    final bool latin = RegExp(r'[A-Za-z]').hasMatch(word);
    final bool arabic = RegExp(r'[\u0600-\u06FF]').hasMatch(word);
    return latin && !arabic;
  }

  KeywordEntry copyWith({
    int? id,
    String? word,
    KeywordMeaning? meaning,
    int? accountId,
    String? accountLabel,
    bool? builtIn,
    bool? onlyWithoutMovement,
  }) =>
      KeywordEntry(
        id: id ?? this.id,
        word: word ?? this.word,
        meaning: meaning ?? this.meaning,
        accountId: accountId ?? this.accountId,
        accountLabel: accountLabel ?? this.accountLabel,
        builtIn: builtIn ?? this.builtIn,
        onlyWithoutMovement: onlyWithoutMovement ?? this.onlyWithoutMovement,
      );

  Map<String, Object?> toRow() => <String, Object?>{
        if (id != null) 'id': id,
        'word': word,
        'meaning': meaning.name,
        'account_id': accountId,
      };

  static KeywordEntry fromRow(Map<String, Object?> row,
          {String? accountLabel}) =>
      KeywordEntry(
        id: row['id'] as int?,
        word: (row['word'] ?? '').toString(),
        meaning: KeywordMeaning.values.firstWhere(
          (KeywordMeaning value) =>
              value.name == (row['meaning'] ?? '').toString(),
          orElse: () => KeywordMeaning.expense,
        ),
        accountId: row['account_id'] as int?,
        accountLabel: accountLabel,
        builtIn: false,
      );
}

/// كلمات الدخل الجاهزة — نفس اللي في `EgyptSmsParser._creditRe` بالحرف.
///
/// «Top-up» لوحدها مش منها (شحن الموبايل مصروف)، واللي بيزيد فلوس هو شحن
/// البطاقة: «Top-up Alert» و«has been added».
const List<String> kSeedIncomeWords = <String>[
  'رد مبلغ',
  'لقد تم رد',
  'تم رد',
  'استرداد',
  'إلغاء تفويض',
  'كاش باك',
  'إضافة',
  'قيد مبلغ',
  'إيداع',
  'استلام مبلغ',
  'تم استلام',
  'تحويل وارد',
  'تحصيل شيك',
  'تم استلام دفعة سداد',
  'إلى حسابك',
  'إلى حسابكم',
  'استقبلت',
  'عكس عملية',
  'تم عكس',
  'عكس مبلغ',
  'Refund',
  'Reversal',
  'Cashback',
  'credited',
  'received',
  'Top-up Alert',
  'has been added',
  'Deposit',
  'Clearance',
];

/// كلمات المصروف الجاهزة — نفس اللي في `EgyptSmsParser._debitRe` بالحرف.
///
/// «إيداع» مش هنا: هي في الدخل برضه، والدخل بيفوز، فكتابتها في المكانين
/// هتخلّي القايمة تقول حاجة والكود يعمل حاجة تانية.
const List<String> kSeedExpenseWords = <String>[
  'خصم',
  'سحب',
  'شراء',
  'دفع',
  'رسوم',
  'سداد',
  'تحويل',
  'استلام',
  'شحن',
  'عكس',
  'استخدام',
  'استخدمت',
  'استعملت',
  'Debited',
  'Debit Alert',
  'Charged',
  'Purchase',
  'Payment',
  'Withdrawal',
  'Transfer',
  'Fee',
  'used',
  // «spent» من رسالة إنجليزي حقيقية في الـ٥٠٠: «EGP 240.00 spent at CARREFOUR».
  // من غيرها الرسالة دي كانت بتترمي لأن مفيش كلمة حركة إنجليزي فيها.
  'spent',
];

/// كلمات بتقول إن الرسالة مش رسالة فلوس خالص (كود تحقق، كشف حساب).
const List<String> kSeedNotMoneyWords = <String>[
  'رمز التحقق',
  'كود التفعيل',
  'الرقم السري المتغير',
  'لا تشارك',
  'OTP',
  'verification code',
  'statement is generated',
  'تم إصدار كشف حساب',
  // «Never share this code with anyone» — نظير «لا تشارك» في رسالة OTP إنجليزي.
  'never share',
];

/// كلمات بتقول إن العملية ما تمتش، فمفيش فلوس اتحركت.
const List<String> kSeedDeclinedWords = <String>[
  'تم رفض',
  'مرفوضة',
  'فشل',
  'Declined',
  'Rejected',
  'Failed',
];

/// كلمات إشعار الرصيد: رسالة بتقول الرصيد وبس، مفيش فلوس اتحركت فيها.
///
/// **غير مُثبت بالـ٥٠٠ رسالة:** «account balance» و«your balance is» مش في
/// الرسايل اللي اتجربت — الرسايل اللي فيها إشعار رصيد في المجموعة كلها عربي
/// («رصيد حسابك … هو X»). اتضافوا لأن نفس البنوك بتبعت نفس الإشعار بالإنجليزي،
/// ولو طلع إنهم مش مستخدمين بيتشالوا من غير أثر: «available balance» و«avl
/// bal» هما اللي المحلّل بيحرس بيهم النهاردة.
///
/// دي أخطر واحدة في القايمة. رسالة «رصيد حسابك المنتهي بـ 6602 هو
/// 54,304.87 جم» كانت بتتسجّل مصروف ٥٤ ألف وتنزّل الرصيد بيهم. المحلّل كان
/// عنده حارس لـ«رصيدك الحالي» و«الرصيد المتاح» بس، والصيغة دي كانت بتعدّي.
///
/// وشرطها إن الرسالة كلها إشعار: رسالة خصم حقيقية بتنتهي بـ«رصيدك الحالي هو
/// X»، ولو الكلمة دي خدت الرسالة كلها الخصم بيروح — فبتتشال لو فيها حركة.
const List<String> kSeedBalanceWords = <String>[
  'رصيد حسابك',
  'رصيدك في',
  'الرصيد الحالي في',
  'رصيدك الحالي',
  'الرصيد المتاح',
  'account balance',
  'your balance is',
  'available balance',
  'avl bal',
  // «Your current balance is EGP …» في رسالة المحفظة الإنجليزي.
  'current balance',
];

/// كلمات العروض والحدود: عرض بطاقة أو حد ائتماني، مش حركة.
///
/// «عزيزنا العميل، يمكنك الآن الحصول على بطاقة ائتمانية جديدة بحد يصل إلى
/// 100,000 جم» كانت بتتسجّل مصروف ١٠٠ ألف. المبلغ في العرض هو الحد، مش فلوس
/// خرجت. وشرطها زي إشعار الرصيد: بتتشال لو الرسالة فيها حركة حقيقية.
const List<String> kSeedOfferWords = <String>[
  'حد يصل إلى',
  'بطاقة ائتمانية جديدة',
  'يمكنك الآن الحصول على',
  'للاستفسار اتصل',
  // من الرسايل الإنجليزي: عرض بطاقة «pre-approved» وحد «credit limit».
  'pre-approved',
  'credit limit',
];

/// القايمة الجاهزة كلها، بالترتيب اللي الشاشة بتعرضه.
List<KeywordEntry> seedKeywordEntries() => <KeywordEntry>[
      for (final String word in kSeedIncomeWords)
        KeywordEntry(word: word, meaning: KeywordMeaning.income, builtIn: true),
      for (final String word in kSeedExpenseWords)
        KeywordEntry(word: word, meaning: KeywordMeaning.expense, builtIn: true),
      for (final String word in kSeedNotMoneyWords)
        KeywordEntry(
            word: word, meaning: KeywordMeaning.notMoney, builtIn: true),
      for (final String word in kSeedDeclinedWords)
        KeywordEntry(
            word: word, meaning: KeywordMeaning.declined, builtIn: true),
      for (final String word in kSeedBalanceWords)
        KeywordEntry(
            word: word,
            meaning: KeywordMeaning.notMoney,
            builtIn: true,
            onlyWithoutMovement: true),
      for (final String word in kSeedOfferWords)
        KeywordEntry(
            word: word,
            meaning: KeywordMeaning.notMoney,
            builtIn: true,
            onlyWithoutMovement: true),
    ];

/// تنضيف الكلمة والرسالة قبل المقارنة.
///
/// «إضافة» و«اضافه» كلمة واحدة، و«أهلي» و«اهلي» كلمة واحدة: التشكيل
/// والتطويل بيتشالوا، والألف والياء والتاء المربوطة بيتوحّدوا، والحروف
/// الإنجليزية بتبقى صغيرة.
String foldKeyword(String input) {
  String out = input.toLowerCase();
  out = out.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
  const Map<String, String> letters = <String, String>{
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ى': 'ي',
    'ة': 'ه',
    'ؤ': 'و',
    'ئ': 'ي',
  };
  letters.forEach((String from, String to) {
    out = out.replaceAll(from, to);
  });
  return out;
}

/// اللي الكلمة قررته عن رسالة.
class KeywordVerdict {
  const KeywordVerdict({
    required this.isMovement,
    this.meaning,
    this.entry,
    required this.reasonAr,
  });

  /// الرسالة دي حركة مالية ولا لأ.
  final bool isMovement;

  /// لو حركة: مصروف ولا دخل.
  final KeywordMeaning? meaning;

  /// الكلمة اللي قررت، عشان تتكتب في سبب القبول أو الرفض.
  final KeywordEntry? entry;

  /// السبب بنص يفهمه المستخدم، وبيتعرض في شاشة الرسايل اللي اتشالت.
  final String reasonAr;

  bool get routesToAccount => entry?.accountId != null;
}

/// ترتيب المعاني لما أكتر من كلمة تطابق: «مش فلوس» و«ما تمتش» الأول، وبعدهم
/// «دخل»، وأخيراً «مصروف» — نفس ترتيب المحلّل القديم بالظبط.
int _meaningRank(KeywordMeaning meaning) => switch (meaning) {
      KeywordMeaning.notMoney => 0,
      KeywordMeaning.declined => 1,
      KeywordMeaning.income => 2,
      KeywordMeaning.expense => 3,
    };

/// كل الكلمات اللي بتطابق [text]، الأقوى الأول.
///
/// الأقوى: كلمة المستخدم قبل الجاهزة، وبعدها الأطول قبل الأقصر، وبعدها ترتيب
/// المعاني. الترتيب هنا هو اللي بيتحكم في النتيجة، فبيتختبر لوحده.
List<KeywordEntry> matchingKeywords(
  String text,
  List<KeywordEntry> entries,
) {
  final String haystack = foldKeyword(text);
  final List<KeywordEntry> hits = <KeywordEntry>[];
  for (final KeywordEntry entry in entries) {
    final String needle = foldKeyword(entry.word).trim();
    if (needle.isEmpty) continue;
    if (haystack.contains(needle)) hits.add(entry);
  }
  hits.sort((KeywordEntry a, KeywordEntry b) {
    if (a.builtIn != b.builtIn) return a.builtIn ? 1 : -1;
    final int byLength =
        foldKeyword(b.word).length.compareTo(foldKeyword(a.word).length);
    if (byLength != 0) return byLength;
    return _meaningRank(a.meaning).compareTo(_meaningRank(b.meaning));
  });
  return hits;
}

/// قرار القايمة على رسالة واحدة. [entries] هي القايمة كاملة (الجاهزة +
/// كلمات المستخدم)، و[hasAmount] بيقول إن الرسالة فيها مبلغ.
///
/// الترتيب اللي بيحكم لما أكتر من كلمة تطابق:
/// 1. كلمة «مش فلوس» اللي مش شرطية (كود تحقق، كشف حساب، عملية مرفوضة) —
///    دي بتلغي الرسالة مهما كان فيها.
/// 2. أي كلمة حركة (دخل أو مصروف) — لأن الرسالة الحقيقية ساعات بتنتهي
///    بإشعار رصيد، والإشعار ما يلغيش الحركة.
/// 3. كلمة «مش فلوس» الشرطية (إشعار رصيد، عرض أو حد) — بتلغي الرسالة لما
///    مفيش حركة فيها.
/// وجوّه كل درجة، كلمة المستخدم بتغلب الكلمة الجاهزة، والأطول بتغلب الأقصر.
///
/// لما مفيش كلمة تطابق: الرسالة بتفضل حركة لو فيها مبلغ — نفس سلوك التطبيق
/// الناهردة، اللي بيسجّل أي رسالة فيها مبلغ. القايمة بتضيف قرارات، مش بتشيل
/// رسايل كانت بتتسجّل.
KeywordVerdict decideByKeywords(
  String text,
  List<KeywordEntry> entries, {
  required bool hasAmount,
}) {
  final List<KeywordEntry> hits = matchingKeywords(text, entries);

  KeywordEntry? firstWhere(bool Function(KeywordEntry) test) {
    for (final KeywordEntry entry in hits) {
      if (test(entry)) return entry;
    }
    return null;
  }

  bool isNotMoney(KeywordEntry e) =>
      e.meaning == KeywordMeaning.notMoney ||
      e.meaning == KeywordMeaning.declined;
  bool isMovement(KeywordEntry e) =>
      e.meaning == KeywordMeaning.income ||
      e.meaning == KeywordMeaning.expense;

  final KeywordEntry? hard = firstWhere(
      (KeywordEntry e) => isNotMoney(e) && !e.onlyWithoutMovement);
  if (hard != null) {
    return _refusal(hard, text);
  }

  final KeywordEntry? movement = firstWhere(isMovement);
  if (movement != null) {
    final String owner = movement.builtIn ? 'الكلمة الجاهزة' : 'كلمتك';
    final String where =
        movement.accountLabel == null ? '' : ' على ${movement.accountLabel}';
    return KeywordVerdict(
      isMovement: true,
      meaning: movement.meaning,
      entry: movement,
      reasonAr:
          '$owner «${movement.word}»: ${movement.meaning.labelAr}$where',
    );
  }

  final KeywordEntry? soft = firstWhere((KeywordEntry e) => e.onlyWithoutMovement);
  if (soft != null) {
    return _refusal(soft, text);
  }

  return KeywordVerdict(
    isMovement: hasAmount,
    meaning: hasAmount ? KeywordMeaning.expense : null,
    reasonAr: hasAmount
        ? 'مفيش كلمة من القايمة، وفيها مبلغ — اتسجّلت مصروف زي الأول'
        : 'مفيش كلمة من القايمة، ومفيش مبلغ',
  );
}

/// سبب الرفض، بنص المستخدم. [entry] هي الكلمة اللي قررت.
KeywordVerdict _refusal(KeywordEntry entry, String text) {
  final String owner = entry.builtIn ? 'الكلمة الجاهزة' : 'كلمتك';
  final String reason = switch (entry.meaning) {
    KeywordMeaning.declined =>
      '$owner «${entry.word}»: العملية ما تمتش، مفيش فلوس اتحركت',
    KeywordMeaning.notMoney => entry.onlyWithoutMovement
        ? '$owner «${entry.word}»: الرسالة إشعار أو عرض، مفيش حركة فيها'
        : '$owner «${entry.word}»: الرسالة دي مش رسالة فلوس',
    _ => '$owner «${entry.word}»: الرسالة اتلغت',
  };
  return KeywordVerdict(
    isMovement: false,
    meaning: entry.meaning,
    entry: entry,
    reasonAr: reason,
  );
}
