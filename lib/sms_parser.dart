// تحليل رسائل البنوك والمحافظ: نتيجة التحليل، وتخطيط إعادة القراءة، والتصنيف.
//
// الملف ده اتقسم من `main.dart` (بند ٥٦ في قائمة المتابعة) من غير أي تغيير في
// السلوك: نفس الكود ونفس الأسماء، و`main.dart` بيعمل `export` للملف عشان كل
// الاستيرادات القديمة تفضل شغالة زي ما هي.
import 'account_cash.dart';
import 'digits.dart';
import 'last4.dart';
import 'operation_label.dart';
import 'piastres.dart';
import 'transfer_rules.dart';

/// Cash-like funds shown in the home total. Available credit is a borrowing
/// limit, not money held in a bank account or wallet, so it is excluded.
/// القاعدة نفسها بقت في `account_cash.dart` (`cashInAccounts`) لأن «تقدر تصرف
/// النهاردة» بيبدأ من نفس الرقم. الدالة دي بتفضل هنا لأن كل الاختبارات
/// والنداءات القديمة بتستعملها بالاسم ده.
double calculateCashBalance(Iterable<Map<String, dynamic>> accounts) =>
    cashInAccounts(accounts);

/// المبلغ اللي المستخدم كتبه في خانة رصيد أو حد ائتماني.
///
/// الأرقام العربية والفواصل بتتحوّل زي أي مكان تاني في التطبيق، والنص اللي
/// مش رقم بيرجع `null` بدل ما يتكتب صفر من غير ما حد يعرف. الخانة اللي بتتقرا
/// بـ`?? 0.0` كانت بتكتب صفر على أي مدخل مش مفهوم، والمستخدم يشوف الرصيد
/// زي ما هو ويفتكر إن الحفظ مش شغال.
double? parseMoneyInput(String text) {
  final String normalized = EgyptSmsParser.normalizeTo123(text)
      .replaceAll(RegExp(r'[,،\s]'), '')
      .trim();
  if (normalized.isEmpty) return null;
  try {
    return poundsFromPiastres(parsePoundPiastres(normalized));
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
}

class ParsedSmsResult {
  final String bankCode;
  final String type;
  final double amount;

  /// آخر أربع خانات زي ما الرسالة كتبتها. أول خانة ممكن تكون مقنّعة فتبقى
  /// «X675» مش «675»: المقنّع معلومة، ورميه بيخلّي الرقم يبان كامل وهو مش كامل.
  final String? last4Digits;

  /// الأرقام الظاهرة بس من [last4Digits] — اللي بتتطابق معها الحسابات.
  String? get tailDigits {
    final String? tail = last4Digits;
    if (tail == null) return null;
    return RegExp(r'\d+').firstMatch(tail)?.group(0);
  }

  /// صح لما في الذيل خانة مقنّعة، والمطابقة ساعتها بالأرقام الظاهرة.
  bool get tailIsMasked {
    final String? tail = last4Digits;
    return tail != null && !RegExp(r'^\d+$').hasMatch(tail);
  }

  /// وقت العملية كما كتبته الرسالة، لو كتبته. مش بديل عن وقت وصول الرسالة:
  /// الاستيراد بيستخدمه بس لما الصندوق ما يدّيش وقت.
  final DateTime? eventAt;

  /// رقم مرجع العملية زي ما الرسالة كتبته (مثال: c2f8ce1b).
  final String? reference;
  final double? newBalance;
  final double? newAvailableCredit;

  /// رقم الطرف التاني في تحويل محفظة (فودافون كاش وأخواتها). الرقم ده مش رقم
  /// حسابه، فمابيتطابقش بيه حساب ومابيتحسبش عليه رصيد: بيتعرض بس.
  final String? counterparty;

  /// عنوان الصف: اسم تاجر سمّته الرسالة، أو نوع العملية لما الرسالة ما تسمّي حد.
  final String merchant;
  final String category;

  /// نوع العملية اللي العنوان طالع منه، عشان الصف يعرف يخفي التصنيف في السطر
  /// التاني لما يكون العنوان هو التصنيف نفسه.
  final OperationKind operation;

  final String normalizedRawSms;

  /// فلوس بتتنقل بين حساباته هو (تحويل لبطاقته، سداد بطاقة، تحويل لحساب تاني
  /// من حساباته). مش مصروف ومش دخل. الحقل بيتملى، والكتابة في القاعدة لسه مش
  /// بتقراه — ده شغل منفصل على مسار الحفظ.
  final bool isInternal;

  ParsedSmsResult({
    required this.bankCode,
    required this.type,
    required this.amount,
    this.last4Digits,
    this.eventAt,
    this.reference,
    this.newBalance,
    this.newAvailableCredit,
    this.counterparty,
    required this.merchant,
    required this.category,
    this.operation = OperationKind.merchant,
    required this.normalizedRawSms,
    this.isInternal = false,
  });
}

/// آخر أربع أرقام من رقم الطرف التاني في تحويل محفظة. الرقم ده مش رقم حسابه،
/// فبيتعرض كذيل الطرف التاني بدل ما الصف يقول «مش مقروء» والرسالة فيها رقم.
String? walletTailFromRow(Map<String, dynamic> row) {
  final String digits =
      RegExp(r'\d{7,}').firstMatch('${row['counterparty'] ?? ''}')?.group(0) ??
      '';
  return digits.length >= 4 ? digits.substring(digits.length - 4) : null;
}

/// تغيير واحد في صف بعد إعادة قراءة رسالته.
class ReparseChange {
  const ReparseChange({required this.id, required this.fields});

  final int id;
  final Map<String, Object?> fields;
}

/// وصف إعادة القراءة قبل تنفيذها: كل الرسايل المحفوظة، واللي هيتغيّر منها.
class ReparsePlan {
  const ReparsePlan({required this.total, required this.changes});

  final int total;
  final List<ReparseChange> changes;

  int get changed => changes.length;
}

class EgyptSmsParser {
  /// التحويل نفسه في `digits.dart` عشان قايمة المراجعة تستخدمه من غير ما
  /// تستورد التطبيق كله. الدالة دي بتفضل زي ما هي لكل النداءات القديمة.
  static String normalizeTo123(String input) => normalizeDigits(input);

  /// كلمات الدخل. «Top-up» لوحدها مش منها: شحن الموبايل مصروف، واللي بيزيد
  /// فلوس هو شحن البطاقة («Top-up Alert»، «has been added»).
  /// و«عكس عملية» العربي كان ناقص خالص، فالعكس كان بيتسجّل مصروف.
  static final RegExp _creditRe = RegExp(
    r'(رد مبلغ|لقد تم رد|تم رد|استرداد|إلغاء تفويض|كاش باك|إضافة|قيد مبلغ|إيداع|استلام مبلغ|تم استلام|تحويل وارد|تحصيل شيك|تم استلام دفعة سداد|إلى حسابك|إلى حسابكم|استقبلت|عكس عملية|تم عكس|عكس مبلغ|Refund|Reversal|Cashback|credited|received|Top-up Alert|has been added|Deposit|Clearance|payment.*received)',
    caseSensitive: false,
  );

  /// كلمات المصروف. «استخدام/استخدمت/used» كانت ناقصة، ورسالة استخدام البطاقة
  /// اللي فيها رصيد متاح كانت بتترمي بالكامل بسبب الحارس اللي تحت.
  static final RegExp _debitRe = RegExp(
    r'(خصم|سحب|شراء|دفع|رسوم|سداد|تحويل|استلام|شحن|إيداع|عكس|استخدام|استخدمت|استعملت|Debited|Debit Alert|Charged|Purchase|Payment|Withdrawal|Transfer|Fee|used)',
    caseSensitive: false,
  );

  static final RegExp _balanceRe = RegExp(
    r'(الرصيد المتاح|رصيدك المتاح|رصيدك الحالي|رصيدك الفعلي|الرصيد المتبقي|Available balance|Avl Bal|Current balance|Remaining balance|Account available balance)',
    caseSensitive: false,
  );

  /// فلوس على بطاقته هو، أو بتتنقل بين حساباته.
  static final RegExp _cardInRe = RegExp(
    r'(towards your credit card|credit card payment|has been added to your card|added to your card ending|في بطاقتك المنتهية|لبطاقتك الائتمانية)',
    caseSensitive: false,
  );

  static final RegExp _internalRe = RegExp(
    r'(بين حساباتك|تحويل داخلي|internal transfer|إلى حسابك|الى حسابك|إلى بطاقتك|الى بطاقتك|to your account|to your card)',
    caseSensitive: false,
  );

  static ParsedSmsResult? parse(String sender, String rawSms) {
    final sms = normalizeTo123(rawSms)
        .replaceAll(RegExp(r'[\u200e\u200f\u061c\u202a-\u202e]'), '')
        .trim();
    if (sms.isEmpty) return null;

    if (RegExp(
      r'(رمز التحقق|كود التفعيل|الرقم السري المتغير|لا تشارك|OTP|verification code|statement is generated|تم إصدار كشف حساب)',
      caseSensitive: false,
    ).hasMatch(sms)) {
      return null;
    }
    if (RegExp(
      r'(تم رفض|مرفوضة|فشل|Declined|Rejected|Failed)',
      caseSensitive: false,
    ).hasMatch(sms)) {
      return null;
    }

    // A move between his own accounts names one of his accounts on both ends.
    // The money leaves the account printed first, so it is a debit, and it is
    // never income: the same money must not show up as earnings.
    final ownAccountTransfer = isOwnAccountTransferText(sms);

    String type = 'debit';
    if (ownAccountTransfer) {
      final toIndex = sms.indexOf(
        RegExp(r'إلى حساب|الى حساب|إلي حساب|to your'),
      );
      final tailIndex =
          RegExp(r'\*{2,}\s*(\d{4})|(\d{4})').firstMatch(sms)?.start ?? -1;
      // The tail after "إلى حسابك" is the destination, so that one is money in.
      type = (toIndex >= 0 && tailIndex > toIndex) ? 'credit' : 'debit';
    } else if (_creditRe.hasMatch(sms)) {
      type = 'credit';
    }

    final amountMatch = RegExp(
      r'(?:بمبلغ|مبلغ|قيد مبلغ|إضافة|خصم|سحب|شراء|دفع|رد|استقبلت|استلام مبلغ|تحويل مبلغ|تحويل|استلام|شحن رصيد|رسوم|بقيمة|قدره|for|of|Purchase of|Debit Alert:|Credit Alert:|Top-up Alert:|Refund Alert:|Fee Alert:|Bill Payment:|Recurring Payment:|Intl Purchase:)\s*(?:(EGP|USD|EUR|SAR)\s*)?([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ).firstMatch(sms);

    // currency-first and currency-last layouts ("EGP450.00", "250.00 جم")
    final amountText =
        amountMatch?.group(2) ??
        RegExp(
          r'(?:EGP|USD|EUR|SAR)\s*([\d,]+(?:\.\d{1,2})?)',
          caseSensitive: false,
        ).firstMatch(sms)?.group(1) ??
        RegExp(
          r'([\d,]+(?:\.\d{1,2})?)\s*(?:جم|ج\.م|EGP)',
          caseSensitive: false,
        ).firstMatch(sms)?.group(1);

    if (amountText == null) return null;
    final double? amount = parseMoneyInput(amountText);
    if (amount == null || amount <= 0) return null;

    // رسالة بتقول الرصيد وبس مش حركة: من غير الحارس ده «رصيدك الحالي 125.50»
    // بتتسجّل عملية بـ125.50.
    if (_balanceRe.hasMatch(sms) &&
        !_creditRe.hasMatch(sms) &&
        !_debitRe.hasMatch(sms)) {
      return null;
    }

    // The trailing (?!\d) matters: without it the first four digits of a phone
    // number (01098765432) were read as a card suffix, which then blocked the
    // wallet match and left the transaction attached to no account.
    //
    // A message that masks the account is decided by the mask alone: the digits
    // after the LAST mask run, and only when there are exactly four of them.
    // The prefixes below are loose on purpose (they read «من» and «على» plus up
    // to twelve non-digits), so on «من حسابك 1234XXXXXXX3091» they returned the
    // leading 1234 while the account's real tail is 3091 — the transaction then
    // landed on the wrong account and moved its balance.
    // تحويل محفظة: الرسالة بتقول «لرقم 01xxxxxxxxx» والفلوس بتخرج من محفظته.
    // الرقم ده المستلم مش حسابه، فبيتخزن كطرف تاني وذيله بيتعرض، ومابيتستخدمش
    // في مطابقة الحساب.
    // المحفظة بتتعرف من نص الرسالة ومن المرسل: رسالة فودافون كاش ممكن تكون
    // كتبت «لرقم» بس من غير كلمة محفظة.
    final bool walletMessage =
        RegExp(
          r'(محفظة|فودافون كاش|اتصالات كاش|اورنج كاش|we\s*pay|فوري|vodafone\s*cash|etisalat\s*cash|orange\s*cash)',
          caseSensitive: false,
        ).hasMatch(sms) ||
        RegExp(
          r'(vodafone|vf-?cash|etisalat|orange\s*cash|we\s*pay|فودافون|اتصالات|اورنج)',
          caseSensitive: false,
        ).hasMatch(sender);
    final RegExpMatch? walletNumberMatch = walletMessage
        ? (RegExp(
                r'(?:لرقم|إلى|الى|من|to|from)\s*(?:ال)?رقم\s*:?\s*(01[0125]\d{8})',
                caseSensitive: false,
              ).firstMatch(sms) ??
              RegExp(r'(01[0125]\d{8})').firstMatch(sms))
        : null;
    final String? walletNumber = walletNumberMatch == null
        ? null
        : (walletNumberMatch.groupCount >= 1
              ? (walletNumberMatch.group(1) ?? walletNumberMatch.group(0))
              : walletNumberMatch.group(0));

    final bool masked = hasMaskedTail(sms);
    final RegExpMatch? cardMatch = masked
        ? null
        : RegExp(
                r'(?:\*{2,}|بـ\s*#?\s*|ending\s*(?:with\s*)?|المنتهي(?:ة|ه)?\s*|ينتهي\s*|A/C\s*\*{2,4}|رقم\s*|card\s*(?:X{2,}[- ]?)?|account\s*|01[0125]\*{4})(?:\*+)?(\d{4})(?!\d)',
                caseSensitive: false,
              ).firstMatch(sms) ??
              RegExp(
                r'(?:المنتهي|المنتهية|المنتهى|ينتهي|تنتهي|ending|على|من|إلى|لحسابكم|لحسابك)[^\d]{0,12}(\d{4})(?!\d)',
                caseSensitive: false,
              ).firstMatch(sms);
    final String? last4 = masked ? maskedTailLast4(sms) : cardMatch?.group(1);

    final cashBalanceMatch = RegExp(
      r'(?:الرصيد المتاح|رصيدك المتاح|رصيدك الحالي|رصيدك الفعلي|الرصيد المتبقي|Available balance|Avl Bal|Current balance|Remaining balance|Account available balance)[^\d]*([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ).firstMatch(sms);
    final creditLimitMatch = RegExp(
      r'(?:الحد الائتماني المتاح|المتاح|Available credit limit|Available Limit|Avl limit|Your available limit is now)[^\d]*([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ).firstMatch(sms);
    final newBalance = cashBalanceMatch == null
        ? null
        : parseMoneyInput(cashBalanceMatch.group(1)!);
    final newAvailableCredit = creditLimitMatch == null
        ? null
        : parseMoneyInput(creditLimitMatch.group(1)!);

    // الاسم اللي الرسالة نفسها سمّته. المرسل مش مرشح هنا خالص: اسم البنك بيقول
    // البنك، ومش اسم تاجر. ده اللي كان بيخلي الصف يكتب «NBE» مكان اسم المحل.
    String? namedParty;
    final ipaMatch = RegExp(r'([a-zA-Z0-9._-]+@[a-zA-Z0-9]+)').firstMatch(sms);
    final merchantMatch = RegExp(
      r'(?:لدى|عند|للشراء من|سداد فاتورة|إلى المستفيد|من التاجر|محفظة|من|إلى|على|at|from|to|by|\bin|with|merchant\s*:|التاجر\s*:|من متجر|في)\s+(?!حسابك|حسابكم|بطاقتك|بطاقتكم|بطاقة|شبكة|رقم|your account|account\b|ref\b|your\b|the\b)(?=[^\s]*[A-Za-z\u0600-\u06FF])([A-Za-z0-9\u0600-\u06FF\s._-]+?)(?=\s+بتاريخ|\s+عبر|\s+بمبلغ|\s+باستخدام|\s+برقم|\s+رقم|\s+في\s|\s+يوم|\s+الساعة|\s+on|\s+via|\s+for|\s+to\s|\s+was\s|\s+has\s|\s+is\s|\s+with\s|\.\s|\s*\(|$)',
      caseSensitive: false,
    ).firstMatch(sms);

    // اسم لاتيني بين قوسين هو الخدمة اللي الخصم عليها: «اشتراك شهري (NETFLIX)».
    // الحروف والمسافات بس: لو سمحنا بالأرقام «(total EGP 505.00)» بقت اسم تاجر.
    final RegExpMatch? parenMatch = RegExp(r'\(([A-Za-z][A-Za-z ]{1,30})\)')
        .firstMatch(sms);
    // «debited EGP 199.00 for your NETFLIX subscription» بتسمّي الخدمة صريح.
    final RegExpMatch? subMatch = RegExp(
      r'for your ([A-Za-z][A-Za-z0-9 .&-]{1,30}?) subscription',
      caseSensitive: false,
    ).firstMatch(sms);

    if (subMatch != null) {
      namedParty = subMatch.group(1)!.trim();
    } else if (ipaMatch != null) {
      namedParty = ipaMatch.group(1)!;
    } else if (merchantMatch != null &&
        merchantMatch.group(1)!.trim().length > 1) {
      namedParty = merchantMatch
          .group(1)!
          .trim()
          .replaceAll(RegExp(r'[.,،؛]+$'), '');
    } else if (parenMatch != null) {
      namedParty = parenMatch.group(1)!.trim();
    }
    // A balance clause after the merchant name is not part of the name.
    namedParty = namedParty
        ?.replaceAll(
          RegExp(
            r'\s*(?:رصيدك|رصيد|الرصيد|المتاح|Available|Avl|Balance|Limit).*$',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'[.,،؛:\s]+$'), '')
        .trim();
    if (namedParty != null && namedParty.isEmpty) namedParty = null;

    // العنوان من نص الرسالة بس: اسم تاجر لو الرسالة سمّته، وإلا نوع العملية
    // («سحب ATM»، «مرتب»، «إيداع من 01098765432»، «خصم من الحساب»).
    final OperationLabel label = operationLabelFor(
      body: sms,
      type: type,
      namedParty: namedParty,
      ownAccountTransfer: ownAccountTransfer,
      walletNumber: walletNumber,
    );
    final String merchant = label.title;

    final String category = categoryForLabel(
      label,
      merchant,
      sms,
      type,
      ownAccountTransfer,
    );

    // وقت العملية من نص الرسالة: «18-1-2026 10:48» (من غير صفر بادي)،
    // «18/01/2026»، و«2026-01-18». الوقت اللي بعد التاريخ بيتقرا لوحده.
    DateTime? eventAt;
    final RegExpMatch? dateMatch = RegExp(
      r'(?:(\d{1,2})[-/.](\d{1,2})[-/.](\d{4}))|(?:(\d{4})-(\d{2})-(\d{2}))',
    ).firstMatch(sms);
    if (dateMatch != null) {
      final int? year = int.tryParse(
        dateMatch.group(3) ?? dateMatch.group(4) ?? '',
      );
      final int? month = int.tryParse(
        dateMatch.group(2) ?? dateMatch.group(5) ?? '',
      );
      final int? day = int.tryParse(
        dateMatch.group(1) ?? dateMatch.group(6) ?? '',
      );
      if (year != null &&
          month != null &&
          day != null &&
          year >= 2000 &&
          year <= 2100 &&
          month >= 1 &&
          month <= 12 &&
          day >= 1 &&
          day <= 31) {
        final DateTime dayOnly = DateTime(year, month, day);
        if (dayOnly.day == day && dayOnly.month == month) {
          final RegExpMatch? timeMatch = RegExp(
            r'\b(\d{1,2}):(\d{2})(?::\d{2})?\b',
          ).firstMatch(sms.substring(dateMatch.end));
          final int hour = int.tryParse(timeMatch?.group(1) ?? '') ?? 0;
          final int minute = int.tryParse(timeMatch?.group(2) ?? '') ?? 0;
          eventAt = DateTime(
            year,
            month,
            day,
            hour >= 0 && hour <= 23 ? hour : 0,
            minute >= 0 && minute <= 59 ? minute : 0,
          );
        }
      }
    }

    // رقم المرجع: «Ref. c2f8ce1b»، «برقم مرجعي FT26005ABCD3»، «رقم المعاملة 998877».
    final String? reference = RegExp(
      r'(?:Ref\.?|Reference|رقم مرجعي|برقم مرجعي|رقم المعاملة|المرجع)\s*[:#]?\s*([A-Za-z0-9]{6,})',
      caseSensitive: false,
    ).firstMatch(sms)?.group(1);

    return ParsedSmsResult(
      bankCode: sender.trim().isEmpty ? 'BANK' : sender.toUpperCase(),
      type: type,
      amount: amount,
      last4Digits: last4,
      eventAt: eventAt,
      reference: reference,
      newBalance: newBalance,
      newAvailableCredit: newAvailableCredit,
      counterparty: walletNumber,
      merchant: merchant,
      category: category,
      operation: label.kind,
      normalizedRawSms: sms,
      isInternal:
          _cardInRe.hasMatch(sms) ||
          (type != 'credit' && _internalRe.hasMatch(sms)),
    );
  }

  /// تصنيف العنوان: السحب بيروح على تصنيفه في السجل («سحب ATM») بدل «مصاريف
  /// عامة»، والراتب على تصنيف الراتب، والباقي بالقواعد القديمة. نفس الدالة
  /// بتستخدمها الاستيراد وترحيل العناوين القديمة، فالاتنين ما يقدروش يتفرّقوا.
  static String categoryForLabel(
    OperationLabel label,
    String merchant,
    String sms,
    String type,
    bool ownAccountTransfer,
  ) {
    if (ownAccountTransfer) return 'تحويلات';
    if (label.kind == OperationKind.atmWithdrawal)
      return kAtmWithdrawalCategory;
    if (label.kind == OperationKind.salary) return kSalaryCategory;
    return _classifyCategory(merchant, sms, type);
  }

  static String _classifyCategory(String merchant, String sms, String type) {
    final text = '${merchant.toLowerCase()} ${sms.toLowerCase()}';
    // Salary/payroll credits may contain the word "transfer"; classify them
    // as income before applying the broader transfer rule.
    if (type == 'credit' &&
        RegExp(r'(راتب|مرتب|salary|payroll|bonus|مكافأة)').hasMatch(text)) {
      return 'دخل واسترداد';
    }
    // رسوم بنكية: رسالة عن الرسم نفسه (رسوم، عمولة، مصاريف الخدمة). القاعدة
    // بتشتغل قبل قاعدة التحويل، لأن «رسوم تحويل» فيها كلمة تحويل وهي مش تحويل.
    // لكن رسالة تحويل حقيقية بتحكي مصاريفها في الآخر («تم تحويل مبلغ 500 جنيه
    // لرقم 01012345678، مصاريف الخدمة 1 جنيه») هي تحويل، فبنستثنيها بوجود
    // رقم الطرف التاني في النص.
    // رسالة تحويل بتحكي رسومها («Transfer Fee: EGP 5.00. Total Debited:
    // EGP 2,505.00») تحويل مش رسوم: الإجمالي اللي اتخصم أكبر من المبلغ، وده
    // اللي بيفرّقها عن رسالة الرسوم لوحدها.
    final bool transfersToRecipient =
        RegExp(r'(لرقم|إلى رقم|الى رقم|to number|to\s+01[0125]\d{8})')
            .hasMatch(text) ||
        (RegExp(r'(transfer|تحويل)').hasMatch(text) &&
            RegExp(r'total (amount )?debited|total deducted|إجمالي الخصم')
                .hasMatch(text));
    // شحن رصيد موبايل: الرسالة بتحكي «Service Fee» بتاعها، ودي مش رسالة رسوم.
    if (RegExp(r'mobile recharge|recharge of|شحن رصيد|شحن موبايل|شحن كارت')
        .hasMatch(text)) {
      return 'فواتير واتصالات';
    }
    if (!transfersToRecipient &&
        RegExp(
          r'(رسوم|عمولة|مصاريف الخدمة|مصاريف إدارية|service fee|bank fee|transfer fee|\bfees?\b)',
        ).hasMatch(text)) {
      return 'رسوم بنكية';
    }
    if (RegExp(r'(instapay|إنستاباي|تحويل|ipn|01[0125]\d{8}|@instapay)')
        .hasMatch(text)) {
      return 'تحويلات';
    }
    if (type == 'credit') return 'دخل واسترداد';
    if (RegExp(
      r'(talabat|elmenus|breadfast|carrefour|spinneys|bim|kazyon|seoufi|مطعم|سوبر ماركت)',
    ).hasMatch(text)) {
      return 'طعام وبقالة';
    }
    if (RegExp(
      r'(vodafone|orange|etisalat|we|fawry|electricity|كهرباء|مياه|غاز|فاتورة|شحن)',
    ).hasMatch(text)) {
      return 'فواتير واتصالات';
    }
    if (RegExp(r'(uber|careem|indrive|total|mobil|chillout|بنزين)')
        .hasMatch(text)) {
      return 'مواصلات ووقود';
    }
    if (RegExp(r'(amazon|noon|jumia|zara|b\.tech|ikea|netflix|spotify)')
        .hasMatch(text)) {
      return 'تسوق واشتراكات';
    }
    return 'مصاريف عامة';
  }
}
