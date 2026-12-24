import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:workmanager/workmanager.dart';

import 'account_cash.dart';
import 'account_types.dart';
import 'account_variants.dart';
import 'account_sync.dart';
import 'account_sync_dialog.dart';
import 'account_delete_dialog.dart';
import 'analytics_breakdown.dart';
import 'analytics_tools.dart';
import 'app_colors.dart';
import 'app_icons.dart';
import 'app_lock.dart';
import 'auto_backup.dart';
import 'auto_backup_scheduler.dart';
import 'auto_backup_worker.dart';
import 'backup_storage.dart';
import 'full_wallet_backup.dart';
import 'tracks/obligations/store.dart' show SqliteObligationsRepository;
import 'app_info.dart';
import 'bank_directory.dart';
import 'bank_logo.dart';
import 'bank_picker.dart';
import 'build_flags.dart';
import 'card_chip.dart';
import 'categories.dart';
import 'arabic_plural.dart';
import 'design_tokens.dart';
import 'digits.dart';
import 'contact_screen.dart';
import 'crash_log_screen.dart';
import 'crash_log.dart';
import 'inbox_backlog.dart';
import 'message_text.dart';
import 'notification_sources.dart';
import 'inbox_poll.dart';
import 'last4.dart';
import 'legacy_title.dart';
import 'balance_path_page.dart';
import 'bank_card_theme.dart';
import 'manual_tests_screen.dart';
import 'merchant_rules.dart';
import 'merchant_rules_page.dart';
import 'money_format.dart';
import 'money_storage.dart';
import 'piastres.dart';
import 'text_direction.dart';
import 'money_truth.dart';
import 'payday_dialog.dart';
import 'spend_today_card.dart';
import 'statement_page.dart';
import 'monthly_report_page.dart';
import 'operation_label.dart';
import 'tracks/surface/surface_sync.dart';
import 'tracks/budgets/budget_home_page.dart';
import 'tracks/budgets/budget_rules.dart' as budget_rules;
import 'raw_messages_export.dart';
import 'income_reminders.dart';
import 'instalments.dart';
import 'instalments_page.dart';
import 'transaction_card.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'analytics_range.dart';
import 'app_theme.dart';
import 'month_compare.dart';
import 'period_selector.dart';
import 'spending.dart';
import 'subscription_link.dart';
import 'subscriptions.dart';
import 'subscriptions_page.dart';
import 'renewal_notifications.dart';
import 'renewal_reminders.dart';
import 'keywords.dart';
import 'keywords_page.dart';
import 'keywords_store.dart';
import 'review_queue.dart';
import 'review_queue_page.dart';
import 'settings_page.dart';
import 'card_account_page.dart';
import 'sms_benchmark_fixtures.dart';
import 'sms_permission.dart';
import 'simulated_transactions_page.dart';
import 'simulator_cleanup.dart';
import 'promo_text.dart';
import 'sms_inbox.dart';
import 'transactions_page.dart';
import 'transfer_rules.dart';
import 'wallet_topup.dart';
import 'unlinked_transactions.dart';
import 'unlinked_transactions_page.dart';
import 'user_name.dart';
import 'whats_new.dart';
import 'app_name.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // سجل الأعطال: كل خطأ غير متوقع بيتكتب محلياً (من غير أي بيانات شخصية)
  // عشان يبقى مع المستخدم حاجة يبعتها لو حصلت مشكلة.
  CrashLogger.instance.install();
  // النسخة اللي الشاشة بتعرضها بتتقرا من الحزمة قبل أول رسم، عشان الرقم
  // اللي المستخدم بيشوفه هو نفسه اللي في المانيفست.
  await loadAppVersion();
  // سجل التغييرات بيتقرا من CHANGELOG.md قبل أول رسم، عشان شاشة «الجديد»
  // وسجل التغييرات يبقوا نفس النص بالظبط.
  await loadAppChangelog();
  // مجدول النسخة التلقائية: لازم يتهيّأ قبل أي تسجيل، والفشل هنا مايوقفش
  // التطبيق — النسخة اليدوية شغالة في كل الأحوال.
  // workmanager 0.10 بقى فيه تنفيذ لينكس بيشغّل عمليات حقيقية؛ التطبيق
  // أندرويد بس، فبنهيّئ المجدول على الموبايل بس.
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      await Workmanager().initialize(autoBackupCallbackDispatcher);
    } catch (error) {
      debugPrint('AUTO_BACKUP_SCHEDULER_INIT_FAILED >>> $error');
    }
  }
  runApp(const SmartBankTrackerApp());
}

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
      final toIndex = sms.indexOf(RegExp(r'إلى حساب|الى حساب|إلي حساب|to your'));
      final tailIndex = RegExp(r'\*{2,}\s*(\d{4})|(\d{4})').firstMatch(sms)?.start ?? -1;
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
    final amountText = amountMatch?.group(2) ??
        RegExp(r'(?:EGP|USD|EUR|SAR)\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false).firstMatch(sms)?.group(1) ??
        RegExp(r'([\d,]+(?:\.\d{1,2})?)\s*(?:جم|ج\.م|EGP)', caseSensitive: false).firstMatch(sms)?.group(1);

    if (amountText == null) return null;
    final double? amount = parseMoneyInput(amountText);
    if (amount == null || amount <= 0) return null;

    // رسالة بتقول الرصيد وبس مش حركة: من غير الحارس ده «رصيدك الحالي 125.50»
    // بتتسجّل عملية بـ125.50.
    if (_balanceRe.hasMatch(sms) && !_creditRe.hasMatch(sms) && !_debitRe.hasMatch(sms)) {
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
    final bool walletMessage = RegExp(
      r'(محفظة|فودافون كاش|اتصالات كاش|اورنج كاش|we\s*pay|فوري|vodafone\s*cash|etisalat\s*cash|orange\s*cash)',
      caseSensitive: false,
    ).hasMatch(sms) ||
        RegExp(r'(vodafone|vf-?cash|etisalat|orange\s*cash|we\s*pay|فودافون|اتصالات|اورنج)',
                caseSensitive: false)
            .hasMatch(sender);
    final RegExpMatch? walletNumberMatch = walletMessage
        ? (RegExp(r'(?:لرقم|إلى|الى|من|to|from)\s*(?:ال)?رقم\s*:?\s*(01[0125]\d{8})',
                caseSensitive: false).firstMatch(sms) ??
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
    final RegExpMatch? parenMatch =
        RegExp(r'\(([A-Za-z][A-Za-z ]{1,30})\)').firstMatch(sms);
    // «debited EGP 199.00 for your NETFLIX subscription» بتسمّي الخدمة صريح.
    final RegExpMatch? subMatch =
        RegExp(r'for your ([A-Za-z][A-Za-z0-9 .&-]{1,30}?) subscription',
                caseSensitive: false)
            .firstMatch(sms);

    if (subMatch != null) {
      namedParty = subMatch.group(1)!.trim();
    } else if (ipaMatch != null) {
      namedParty = ipaMatch.group(1)!;
    } else if (merchantMatch != null && merchantMatch.group(1)!.trim().length > 1) {
      namedParty = merchantMatch.group(1)!.trim().replaceAll(RegExp(r'[.,،؛]+$'), '');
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

    final String category =
        categoryForLabel(label, merchant, sms, type, ownAccountTransfer);

    // وقت العملية من نص الرسالة: «18-1-2026 10:48» (من غير صفر بادي)،
    // «18/01/2026»، و«2026-01-18». الوقت اللي بعد التاريخ بيتقرا لوحده.
    DateTime? eventAt;
    final RegExpMatch? dateMatch = RegExp(
      r'(?:(\d{1,2})[-/.](\d{1,2})[-/.](\d{4}))|(?:(\d{4})-(\d{2})-(\d{2}))',
    ).firstMatch(sms);
    if (dateMatch != null) {
      final int? year = int.tryParse(dateMatch.group(3) ?? dateMatch.group(4) ?? '');
      final int? month = int.tryParse(dateMatch.group(2) ?? dateMatch.group(5) ?? '');
      final int? day = int.tryParse(dateMatch.group(1) ?? dateMatch.group(6) ?? '');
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
          final RegExpMatch? timeMatch = RegExp(r'\b(\d{1,2}):(\d{2})(?::\d{2})?\b')
              .firstMatch(sms.substring(dateMatch.end));
          final int hour = int.tryParse(timeMatch?.group(1) ?? '') ?? 0;
          final int minute = int.tryParse(timeMatch?.group(2) ?? '') ?? 0;
          eventAt = DateTime(year, month, day,
              hour >= 0 && hour <= 23 ? hour : 0,
              minute >= 0 && minute <= 59 ? minute : 0);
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
      isInternal: _cardInRe.hasMatch(sms) ||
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
    if (label.kind == OperationKind.atmWithdrawal) return kAtmWithdrawalCategory;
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
        RegExp(r'(رسوم|عمولة|مصاريف الخدمة|مصاريف إدارية|service fee|bank fee|transfer fee|\bfees?\b)')
            .hasMatch(text)) {
      return 'رسوم بنكية';
    }
    if (RegExp(r'(instapay|إنستاباي|تحويل|ipn|01[0125]\d{8}|@instapay)').hasMatch(text)) {
      return 'تحويلات';
    }
    if (type == 'credit') return 'دخل واسترداد';
    if (RegExp(r'(talabat|elmenus|breadfast|carrefour|spinneys|bim|kazyon|seoufi|مطعم|سوبر ماركت)').hasMatch(text)) {
      return 'طعام وبقالة';
    }
    if (RegExp(r'(vodafone|orange|etisalat|we|fawry|electricity|كهرباء|مياه|غاز|فاتورة|شحن)').hasMatch(text)) {
      return 'فواتير واتصالات';
    }
    if (RegExp(r'(uber|careem|indrive|total|mobil|chillout|بنزين)').hasMatch(text)) {
      return 'مواصلات ووقود';
    }
    if (RegExp(r'(amazon|noon|jumia|zara|b\.tech|ikea|netflix|spotify)').hasMatch(text)) {
      return 'تسوق واشتراكات';
    }
    return 'مصاريف عامة';
  }
}

class DatabaseService
    implements InboxImportStore, LockKeyValueStore, BackupMetaStore {
  static final DatabaseService instance = DatabaseService._init();
  // Per-instance handle so a test can open an isolated database without
  // touching the singleton the running app uses.
  Database? _database;
  DatabaseService._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    final dbPath = await getDatabasesPath();
    _database = await _openAt(p.join(dbPath, 'smart_wallet_egypt_approved.db'));
    return _database!;
  }

  /// طابور الكتابة: كل كتابة في القاعدة بتعدّي من هنا واحد ورا التاني،
  /// ولو القاعدة كانت مشغولة (كاتب تاني، أو نسخة احتياطية) بتعيد المحاولة
  /// بفاصل قصير بدل ما ترمي «database is locked» في وش المستخدم.
  ///
  /// ده مش بديل عن WAL: WAL بيمنع تعارض القارئ مع الكاتب، والطابور بيمنع
  /// تعارض كاتبين جوه نفس العملية.
  static Future<void> _writeTail = Future<void>.value();

  static const List<int> _writeRetryDelaysMs = <int>[40, 120, 300, 700, 1500];

  Future<T> serializedWrite<T>(Future<T> Function() action) {
    final Completer<T> done = Completer<T>();
    _writeTail = _writeTail.then((_) async {
      Object? lastError;
      for (int attempt = 0; attempt <= _writeRetryDelaysMs.length; attempt++) {
        try {
          done.complete(await action());
          return;
        } catch (error) {
          lastError = error;
          final String text = '$error'.toLowerCase();
          final bool busy = text.contains('locked') || text.contains('busy');
          if (!busy || attempt == _writeRetryDelaysMs.length) break;
          await Future<void>.delayed(
              Duration(milliseconds: _writeRetryDelaysMs[attempt]));
        }
      }
      done.completeError(lastError!);
    });
    // الخطأ بيتسلّم للمستدعي، والطابور بيكمّل للكتابة اللي بعده.
    _writeTail = _writeTail.catchError((Object _) {});
    return done.future;
  }

  static Future<Database> _openAt(String path, {bool singleInstance = true}) => openDatabase(
      path,
      version: 20,
      // Tests open the same in-memory path more than once and must get a
      // separate database each time; the app keeps one cached handle.
      singleInstance: singleInstance,
      // Two test files can reach the same database file at once, and the app
      // itself can import SMS while a backup is running. Without a busy
      // timeout SQLite fails the second writer immediately with "database is
      // locked" instead of waiting for the first one to finish.
      onConfigure: (db) async {
        // PRAGMA لازم rawQuery: على Android، execute بيرمي
        // «Queries can be performed using SQLiteDatabase query or rawQuery
        // methods only» وده بيمنع فتح قاعدة البيانات على الجهاز خالص.
        //
        // WAL: القارئ مايتقفلش وقت الكتابة، والكتابة بتبقى أسرع لأن الـfsync
        // بيتعمل مرة على الـ-wal مش على القاعدة كلها. القرار ده من صاحب المشروع
        // (2026-12-19) بعد ما قياس الضغط طلّع إن الكاتب التاني بياخد
        // «database is locked» فوراً في وضع journal.
        // قاعدة in-memory (وبعض اختبارات الفتح المتكرر) مابتدعمش WAL؛
        // الفشل هنا مش فشل فتح، فبنكمّل بالوضع الافتراضي.
        try {
          await db.rawQuery('PRAGMA journal_mode = WAL');
        } catch (error) {
          debugPrint('WAL unavailable, keeping the default journal: $error');
        }
        await db.rawQuery('PRAGMA busy_timeout = 5000');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            bank_name TEXT NOT NULL,
            account_type TEXT NOT NULL,
            last4 TEXT NOT NULL,
            balance REAL NOT NULL,
            closed_at TEXT,
            wallet_number TEXT,
            credit_limit REAL,
            statement_day INTEGER,
            due_day INTEGER,
            legacy_available INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await createAccountTails(db);

        await _createCustomCategories(db);

        // مفتاح/قيمة لبيانات التطبيق اللي مش حساب ولا معاملة: دلوقتي علامة
        // آخر استيراد من صندوق الرسائل.
        await createAppMeta(db);

        // رسايل المحلّل رفضها: جدول إضافة بس، فمفيش صف قديم بيتلمس.
        await createReviewQueue(db);

        // قواعد التصنيف اللي التطبيق بيتعلمها من تعديلات المستخدم.
        await createMerchantRules(db);

        // كلمات المستخدم: الكلمة اللي بتقرر الرسالة دي حركة مالية ولا لأ،
        // ومصروف ولا دخل، وتروح على أي حساب.
        await createKeywordsTable(db);

        // ميزانيات التصنيفات والاشتراكات المثبتة.
        await createBudgetsAndSubscriptions(db);
        await createInstalmentTables(db);
        await createSubscriptionCharges(db);
        await addSubscriptionReminderColumns(db);

        await db.execute('''
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            account_id INTEGER,
            title TEXT NOT NULL,
            type TEXT NOT NULL,
            amount REAL NOT NULL,
            category TEXT NOT NULL,
            raw_sms TEXT NOT NULL,
            source_sender TEXT,
            received_at TEXT,
            dedupe_key TEXT UNIQUE,
            created_at TEXT NOT NULL,
            manual_account_choice INTEGER NOT NULL DEFAULT 0,
            sync_balance_excluded INTEGER NOT NULL DEFAULT 0,
            category_rule TEXT,
            account_tail TEXT,
            counterparty TEXT,
            reference TEXT,
            keyword_word TEXT
          )
        ''');
        await _createSimulationProvenance(db);
        await migrateLedgerToPiastres(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await migrateV1ToV2(db);
        }
        if (oldVersion < 3) {
          // الحساب المقفول بيفضل موجود بمعاملاته، وclosed_at هي اللي بتعلّمه.
          await db.execute('ALTER TABLE accounts ADD COLUMN closed_at TEXT');
        }
        if (oldVersion < 4) {
          // تصنيفات المستخدم في جدول لوحدها. إضافة بس: مفيش عمود بيتغيّر
          // ومفيش صف بيتلمس، فأي حساب قديم بيفتح زي ما هو.
          await _createCustomCategories(db);
        }
        if (oldVersion < 5) {
          // إضافة جدول بس: مفيش صف قديم بيتلمس. علامة آخر استيراد بتتولد
          // عند أول فتح بعد الترقية، فالصندوق القديم بيفضل أرشيف.
          await createAppMeta(db);
        }
        if (oldVersion < 6) {
          // ترحيل عناوين الصفوف القديمة على القاعدة الجديدة. بيشتغل مرة واحدة
          // هنا، فمستحيل يتكرر مع كل فتحة.
          await backfillOperationLabels(db);
        }
        if (oldVersion < 7) {
          await db.execute('ALTER TABLE transactions ADD COLUMN '
              'manual_account_choice INTEGER NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE transactions ADD COLUMN '
              'sync_balance_excluded INTEGER NOT NULL DEFAULT 0');
        }
        if (oldVersion < 8) {
          // جدول جديد بس. الرسايل اللي اتقريت قبل الترقية مش موجودة فيه،
          // فالقايمة بتبدأ من أول رسالة تترفض بعد التحديث.
          await createReviewQueue(db);
        }
        if (oldVersion < 9) await _createSimulationProvenance(db);
        if (oldVersion < 10) {
          // جدول القواعد + عمود على المعاملات بيقول الصف ده اتسجل بقاعدة
          // أنهي متجر. الاتنين إضافة: مفيش صف قديم بيتغيّر، وكل الصفوف
          // القديمة category_rule فيها NULL (يعني تصنيف تلقائي).
          await createMerchantRules(db);
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN category_rule TEXT');
        }
        if (oldVersion < 11) {
          // آخر أربع خانات زي ما الرسالة كتبتهم، وفيهم المقنّع (X675).
          // إضافة: الصفوف القديمة NULL وبتكمل بعرض رقم الحساب المرتبط.
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN account_tail TEXT');
        }
        if (oldVersion < 13) {
          // جداول جديدة بس: مفيش عمود بيتغيّر ومفيش صف قديم بيتلمس.
          await createBudgetsAndSubscriptions(db);
        }
        if (oldVersion < 14) {
          // جداول الأقساط، وأربع أعمدة على الاشتراكات المثبتة. كله إضافة:
          // مفيش صف قديم بيتغيّر، والاشتراكات الموجودة بتكمل شغالة بمفتاح
          // المتجر بتاعها. بيتنفّذ بعد بلوك ١٣ عشان جدول الاشتراكات يكون
          // موجود قبل الأعمدة الجديدة عليه.
          await createInstalmentTables(db);
        }
        if (oldVersion < 12) {
          // رقم الطرف التاني في تحويل المحفظة، ورقم محفظته هو على الحساب.
          // الاتنين إضافة: الصفوف والحسابات القديمة NULL وبتكمل زي ما هي.
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN counterparty TEXT');
          await db.execute(
              'ALTER TABLE accounts ADD COLUMN wallet_number TEXT');
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN reference TEXT');
        }
        if (oldVersion < 16) {
          // كتابات الحساب في جدول لوحده. إضافة بس: مفيش عمود بيتغيّر،
          // و`accounts.last4` بيفضل الكتابة الأولى، والتعبئة بتعمل صف واحد
          // لكل حساب موجود من نفس العمود.
          await createAccountTails(db);
          await backfillAccountTails(db);
        }
        if (oldVersion < 17) {
          // إصلاح الذيل اللي اتخزن من قدام الرقم. بيشتغل مرة واحدة هنا،
          // وبيصلّح بس اللي الدليل عليه موجود في القاعدة نفسها.
          await repairWalletTailPrefixes(db);
        }
        if (oldVersion < 15) {
          // إضافة بس: تلات أعمدة على الحسابات (حد الكارت، ويوم الكشف، ويوم
          // السداد) واتنين على الخطط (المبلغ الممول والنسبة). كلها NULL في
          // الصفوف القديمة، وNULL معناها «لسه مش متسجل» مش صفر.
          await addCardAndRateColumns(db);
        }
        if (oldVersion < 16) {
          // إضافة بس: جدول خصومات الاشتراكات، وعمودين للتذكير على
          // الاشتراكات. الاشتراكات القديمة بتفتح بتذكير مقفول، فمحدش بيفاجأ
          // بتنبهات هو ماطلبهاش.
          await createSubscriptionCharges(db);
          await addSubscriptionReminderColumns(db);
        }
        if (oldVersion < 18) {
          // رصيد الكارت كان «الحد المتاح» قبل 1.8.0 وبقى «اللي عليه». الرقم
          // نفسه بمعنى مقلوب، فبيتحوّل مرة واحدة هنا (شوف
          // convertCardBalancesToDebt). بيشتغل بعد بلوك ١٥ عشان عمود الحد
          // يكون موجود قبل ما نقراه.
          await addLegacyAvailableColumn(db);
          await convertCardBalancesToDebt(db);
        }
        if (oldVersion < 19) {
          // إضافة بس: جدول كلمات المستخدم، وعمود على المعاملات بيقول الكلمة
          // اللي قررت الصف. الصفوف القديمة `keyword_word` فيها NULL، وده
          // معناه «اتقرر من غير كلمة» — مفيش صف بيتغيّر ومفيش رصيد بيتحرك.
          await createKeywordsTable(db);
          await addKeywordWordColumn(db);
        }
        if (oldVersion < 20) await migrateLedgerToPiastres(db);
      },
  );

  /// أعمدة الكارت (الحد، يوم الكشف، يوم السداد) وأعمدة طريقة الفايدة على
  /// الخطط (المبلغ الممول، النسبة). كلها nullable وبتتضاف بس لو الجدول موجود
  /// والعمود ناقص — نفس حراسة الاشتراكات، عشان قاعدة قديمة ماتفشلش في الفتح.
  /// إصلاح الذيل اللي اتخزن من قدام الرقم.
  ///
  /// قبل الإصلاح كانت خانة الرقم بتقص أول أربع خانات، فحساب اتكتب برقم تليفون
  /// كامل اتحفظ بذيل زي «0101» ومستحيل يطابق أي رسالة. الإصلاح بيمشي على
  /// الحسابات اللي عندها رقم محفظة متسجل، وبيصلّح الذيل بس لما الذيل المخزَّن
  /// يبقى بادئة للرقم ده — يعني الدليل موجود في القاعدة نفسها. أي حساب مالوش
  /// رقم، أو ذيله مش بادئة لأي رقم، بيتساب زي ما هو ويتصلح من شاشة التعديل.
  /// ترحيل بيخمّن أسوأ من حساب بيتصلح مرة بإيد صاحبه.
  @visibleForTesting
  static Future<void> repairWalletTailPrefixes(DatabaseExecutor db) async {
    final List<Map<String, Object?>> rows = await db.query('accounts',
        columns: <String>['id', 'last4', 'wallet_number']);
    for (final Map<String, Object?> row in rows) {
      final String number = digitsOnly('${row['wallet_number'] ?? ''}');
      if (number.length < 5) continue;
      final String stored = normalizeLast4('${row['last4'] ?? ''}');
      final String tail = number.substring(number.length - 4);
      if (stored.isEmpty || stored == tail) continue;
      if (!number.startsWith(stored)) continue;
      await db.update('accounts', <String, Object?>{'last4': tail},
          where: 'id = ?', whereArgs: <Object?>[row['id']]);
    }
  }

  /// عمود علامة «الرصيد لسه حد متاح»: القيمة 1 معناها إن `accounts.balance`
  /// للكارت ده لسه رقم «الحد الائتماني المتاح» اللي 1.7.1 كتبه، مش المديونية.
  ///
  /// إضافة عمود بس، زي إصلاح الذيل: مفيش صف قديم بيتغيّر هنا، والصفوف
  /// الجديدة بتاخده صفر من نفسه.
  @visibleForTesting
  static Future<void> addLegacyAvailableColumn(DatabaseExecutor db) async {
    final List<Map<String, Object?>> info =
        await db.rawQuery('PRAGMA table_info(accounts)');
    final Set<String> present = <String>{
      for (final Map<String, Object?> row in info) '${row['name']}',
    };
    if (present.contains('legacy_available')) return;
    await db.execute('ALTER TABLE accounts ADD COLUMN '
        'legacy_available INTEGER NOT NULL DEFAULT 0');
  }

  /// من 1.8.0 رصيد الكارت بقى اللي عليه (مديونية)، وقبل كده كان «الحد
  /// الائتماني المتاح» اللي الرسالة بتقوله (1.7.1: `updated =
  /// parsed.newAvailableCredit`). نفس الرقم بمعنى مقلوب، والقاعدة مش بتعرف
  /// تفرّق، فالتحويل بيحصل مرة واحدة هنا.
  ///
  /// الحد معروف: المديونية = الحد − المتاح، وده حساب من رقمين الاتنين
  /// موجودين في القاعدة نفسها.
  ///
  /// الحد مجهول: مفيش تحويل ممكن، فمفيش رقم بيتألف. الرصيد بيتساب زي ما هو
  /// والكارت بياخد علامة `legacy_available`، و`needsCreditLimit` بيطلبه الحد
  /// زي أي كارت جديد من غير حد. والشاشة بتسمّي الرقم باسمه القديم لحد ما
  /// الحد يتسجل، وأول ما يتسجل بيتحوّل بنفس الحساب اللي فوق
  /// (شوف [saveAccountCreditLimit]).
  ///
  /// الكاش والحسابات المقفولة مابتتلمسش: المقفول رصيده جزء من سجله القديم
  /// ومش داخل في أي إجمالي.
  @visibleForTesting
  static Future<void> convertCardBalancesToDebt(DatabaseExecutor db) async {
    // القاعدة دي بتشتغل على الجنيه: بتحسب «الحد − الرصيد» وتكتب الناتج.
    // على قاعدة schema 20 العمودين قرش، والطرح نفسه هيطلع صح بالقرش بس
    // المعنى مقلوب — والمكتوب double في عمود integer. عشان كده بترفض تشتغل
    // أصلاً على قاعدة اتصلحت، بدل ما تعتمد على ترتيب onUpgrade (بلوك ١٨
    // قبل بلوك ٢٠) للأبد: لو حد ناداها بعد الترقية أو غيّر الترتيب، الوقفة
    // دي بتمنع تلف الأرصدة بدل ما تسيبه يحصل بالصمت.
    await _refuseOnPiastreLedger(db, 'accounts', 'balance');
    final List<Map<String, Object?>> cards = await db.query(
      'accounts',
      columns: <String>['id', 'balance', 'credit_limit'],
      where: "account_type = 'credit_card' AND closed_at IS NULL",
    );
    for (final Map<String, Object?> card in cards) {
      final double? limit = (card['credit_limit'] as num?)?.toDouble();
      final double stored = (card['balance'] as num?)?.toDouble() ?? 0;
      if (limit != null && limit > 0) {
        await db.update(
          'accounts',
          <String, Object?>{'balance': limit - stored, 'legacy_available': 0},
          where: 'id = ?',
          whereArgs: <Object?>[card['id']],
        );
      } else {
        await db.update(
          'accounts',
          <String, Object?>{'legacy_available': 1},
          where: 'id = ?',
          whereArgs: <Object?>[card['id']],
        );
      }
    }
  }

  /// بترمي لو الجدول اللي هيتم تحويله بقى بالقرش (schema 20). بتقرا نوع
  /// العمود من `PRAGMA table_info` — نفس الطريقة اللي `migrateLedgerToPiastres`
  /// بتعرف بيها إنها اشتغلت قبل كده.
  static Future<void> _refuseOnPiastreLedger(
      DatabaseExecutor db, String table, String column) async {
    final List<Map<String, Object?>> info =
        await db.rawQuery('PRAGMA table_info("$table")');
    for (final Map<String, Object?> field in info) {
      if (field['name'] != column) continue;
      if ('${field['type']}'.toUpperCase() == 'INTEGER') {
        throw StateError(
            'Refusing to convert $table.$column: the ledger is already stored '
            'in piastres');
      }
      return;
    }
  }

  static Future<void> addCardAndRateColumns(DatabaseExecutor db) async {
    Future<void> add(String table, List<String> columns) async {
      final List<Map<String, Object?>> found = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
          <Object?>[table]);
      if (found.isEmpty) return;
      final List<Map<String, Object?>> info =
          await db.rawQuery('PRAGMA table_info($table)');
      final Set<String> present = <String>{
        for (final Map<String, Object?> row in info) '${row['name']}',
      };
      for (final String column in columns) {
        final String name = column.split(' ').first;
        if (present.contains(name)) continue;
        await db.execute('ALTER TABLE $table ADD COLUMN $column');
      }
    }

    await add('accounts', <String>[
      'credit_limit REAL',
      'statement_day INTEGER',
      'due_day INTEGER',
    ]);
    await add('instalment_plans', <String>[
      'financed_amount REAL',
      'rate_percent REAL',
    ]);
  }

  /// خصومات الاشتراكات: صف لكل خصم اتطابق مع اشتراك مثبّت.
  ///
  /// `transaction_id` فريد، وده اللي بيمنع الخصم الواحد يتحسب مرتين: الرسالة
  /// لو وصلت تاني بتترفض «مكررة» قبل ما توصل هنا، ولو وصلت لأي سبب تاني
  /// القيد الفريد بيرفض الصف التاني. والربط بيتم جوّا نفس المعاملة اللي
  /// بتسجل الخصم، فمستحيل يبقى فيه خصم من غير معاملة أو العكس.
  static Future<void> createSubscriptionCharges(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subscription_charges (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subscription_id INTEGER NOT NULL,
        transaction_id INTEGER NOT NULL UNIQUE,
        amount REAL NOT NULL,
        expected_amount REAL NOT NULL,
        status TEXT NOT NULL,
        charged_at TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS subscription_charges_sub
      ON subscription_charges(subscription_id, charged_at)
    ''');
  }

  /// عمودين التذكير على الاشتراكات، بحراسة نفس جدول الاشتراكات (قاعدة قديمة
  /// جداً مش فيها الجدول ده أصلاً، والـALTER عليها كان بيفشل الفتح كله).
  static Future<void> addSubscriptionReminderColumns(DatabaseExecutor db) async {
    final List<Map<String, Object?>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'subscriptions'");
    if (tables.isEmpty) return;
    final List<Map<String, Object?>> columns =
        await db.rawQuery('PRAGMA table_info(subscriptions)');
    final Set<String> present = <String>{
      for (final Map<String, Object?> row in columns) '${row['name']}',
    };
    for (final String column in <String>[
      'reminder_enabled INTEGER NOT NULL DEFAULT 0',
      'reminder_days_before INTEGER NOT NULL DEFAULT 2',
    ]) {
      final String name = column.split(' ').first;
      if (present.contains(name)) continue;
      await db.execute('ALTER TABLE subscriptions ADD COLUMN $column');
    }
  }

  /// ميزانية شهرية لكل تصنيف، والاشتراكات اللي المستخدم ثبّتها أو رفضها.
  /// إضافة بس: تلات جداول جديدة، ومفيش حاجة قديمة بتتغيّر.
  static Future<void> createBudgetsAndSubscriptions(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS category_budgets (
        category_id TEXT PRIMARY KEY,
        monthly_limit REAL NOT NULL,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subscriptions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        merchant_key TEXT NOT NULL UNIQUE,
        label TEXT NOT NULL,
        amount REAL NOT NULL,
        cadence_days INTEGER NOT NULL,
        next_due_at TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subscription_dismissals (
        merchant_key TEXT PRIMARY KEY,
        dismissed_at TEXT
      )
    ''');
  }

  /// جداول الأقساط، والأعمدة اللي الاشتراك محتاجها عشان يبقى ليه اسم وعلامة
  /// ويوم خصم وتشغيل/إيقاف.
  ///
  /// إضافة بس: جدولين جديدين، وأربع أعمدة على `subscriptions` اللي اتولدت في
  /// ١٣. الصفوف القديمة بتاخد الافتراضيات (مفعّل، لون ٠، مفيش يوم خصم)، وده
  /// مش تخمين بيغيّر رقم فلوس.
  static Future<void> createInstalmentTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS instalment_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        provider_name TEXT NOT NULL,
        provider_mark TEXT NOT NULL,
        monthly_amount REAL NOT NULL,
        instalment_count INTEGER NOT NULL,
        paid_count INTEGER NOT NULL DEFAULT 0,
        start_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'active',
        purchase_price REAL,
        down_payment REAL,
        financed_amount REAL,
        rate_percent REAL,
        category_id TEXT,
        reminder_enabled INTEGER NOT NULL DEFAULT 1,
        reminder_days_before INTEGER NOT NULL DEFAULT 2,
        color_index INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS instalment_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER NOT NULL,
        instalment_index INTEGER NOT NULL,
        paid_at TEXT NOT NULL,
        amount REAL NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS instalment_payments_plan
      ON instalment_payments(plan_id, instalment_index)
    ''');
    // الأعمدة دي بتتضاف بس لو الجدول موجود والعمود ناقص. قاعدة قديمة (قبل
    // ١٣) مابيكونش فيها جدول `subscriptions` أصلاً، والـALTER عليها كان
    // بيفشل الفتح كله: «no such table: subscriptions».
    final List<Map<String, Object?>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'subscriptions'");
    if (tables.isEmpty) return;
    final List<Map<String, Object?>> columns =
        await db.rawQuery('PRAGMA table_info(subscriptions)');
    final Set<String> present = <String>{
      for (final Map<String, Object?> row in columns) '${row['name']}',
    };
    for (final String column in <String>[
      'mark TEXT',
      'billing_day INTEGER',
      'enabled INTEGER NOT NULL DEFAULT 1',
      'color_index INTEGER NOT NULL DEFAULT 0',
    ]) {
      final String name = column.split(' ').first;
      if (present.contains(name)) continue;
      await db.execute('ALTER TABLE subscriptions ADD COLUMN $column');
    }
  }

  static Future<void> _createSimulationProvenance(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS simulator_transactions (
        transaction_id INTEGER PRIMARY KEY,
        ever_linked INTEGER NOT NULL CHECK (ever_linked IN (0, 1))
      )
    ''');
    // Cover manual assignment, automatic sync and future SQLite link paths.
    // Never re-enable cleanup after any link, even if later undone.
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS simulator_transaction_linked
      AFTER UPDATE OF account_id ON transactions WHEN NEW.account_id IS NOT NULL
      BEGIN
        UPDATE simulator_transactions SET ever_linked = 1 WHERE transaction_id = NEW.id;
      END
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS simulator_transaction_deleted
      AFTER DELETE ON transactions
      BEGIN
        DELETE FROM simulator_transactions WHERE transaction_id = OLD.id;
      END
    ''');
  }

  /// مفتاح علامة ترحيل العناوين القديمة في جدول app_meta. قيمته بتحمل عدّاد
  /// الترحيل نفسه، فالسطر في السجل بيبقى رقم على ورق مش كلام في شات.
  static const String labelsBackfillKey = 'labels_backfill_1_3_0';

  /// ترحيل عنوان كل صف قديم على القاعدة الجديدة، بشرط واحد:
  /// العنوان المحفوظ لازم يكون بالظبط اللي القاعدة القديمة كانت هتكتبه لنفس نص
  /// الرسالة. لو مختلف، يبقى واحد كتبه بإيده، ويفضل زي ما هو.
  ///
  /// بيشتغل من `onUpgrade` لما قاعدة البيانات تبقى 6، وعلامة `app_meta` بتقفل
  /// الباب على أي تشغيل تاني. الصفوف اللي مالهاش مرسل محفوظ (اتكتبت قبل الإصدار
  /// التاني من القاعدة) بتتعدّ وتتساب زي ما هي: القاعدة القديمة كانت بتستخدم
  /// المرسل كاسم افتراضي، فمن غيره مفيش دليل.
  ///
  /// التكلفة: قراءة الصفوف مرة، وحساب بسيط لكل صف، وكتابة للصفوف اللي اتغيّرت
  /// بس — جوّه نفس الترحيل. ألف صف بتاخد أجزاء من الثانية.
  @visibleForTesting
  static Future<Map<String, int>> backfillOperationLabels(DatabaseExecutor db) async {
    final List<Map<String, Object?>> marker = await db.query(
      'app_meta',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[labelsBackfillKey],
      limit: 1,
    );
    if (marker.isNotEmpty) {
      return const <String, int>{'changed': 0, 'kept': 0, 'no_sender': 0};
    }

    final List<Map<String, Object?>> rows = await db.query(
      'transactions',
      columns: <String>['id', 'title', 'raw_sms', 'source_sender', 'type'],
    );
    int changed = 0;
    int kept = 0;
    int noSender = 0;
    for (final Map<String, Object?> row in rows) {
      final String title = (row['title'] ?? '').toString().trim();
      final String body = (row['raw_sms'] ?? '').toString();
      final String type = (row['type'] ?? 'debit').toString();
      final LegacyTitle? legacy =
          legacyTitleFor(body, row['source_sender']?.toString());
      if (legacy == null) {
        noSender++;
        continue;
      }
      // المقارنة من غير حالة الحروف: المرسل بيتخزن بحروف صغيرة، والقاعدة
      // القديمة كانت بتكتبه زي ما وصل.
      if (legacy.title.toLowerCase() != title.toLowerCase()) {
        kept++;
        continue;
      }
      final bool own = isOwnAccountTransferText(body);
      final OperationLabel label = operationLabelFor(
        body: body,
        type: type,
        namedParty: legacy.namedParty,
        ownAccountTransfer: own,
      );
      if (label.title == title) {
        kept++;
        continue;
      }
      await db.update(
        'transactions',
        <String, Object?>{
          'title': label.title,
          'category': EgyptSmsParser.categoryForLabel(label, label.title, body, type, own),
        },
        where: 'id = ?',
        whereArgs: <Object?>[row['id']],
      );
      changed++;
    }
    await db.insert(
      'app_meta',
      <String, Object?>{
        'key': labelsBackfillKey,
        'value': 'changed=$changed; kept=$kept; no_sender=$noSender; '
            'at=${DateTime.now().toIso8601String()}',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return <String, int>{'changed': changed, 'kept': kept, 'no_sender': noSender};
  }

  /// جدول مفتاح/قيمة لبيانات التطبيق الصغيرة اللي مالهاش مكان في جدول
  /// الحسابات أو المعاملات. عامة عشان اختبار الترقية يشغّل نفس الخطوة على
  /// قاعدة v4 زي ما التطبيق بيعمل بالظبط.
  @visibleForTesting
  /// كتابات الحساب: كل حساب بيوصل في رسائل البنك بأكتر من شكل («6520»،
  /// «x6520»، «x520»)، وكل شكل صف. الإضافة بس: مفيش عمود بيتغيّر،
  /// و`accounts.last4` بيفضل الكتابة الأولى اللي الشاشة بتعرضها.
  static Future<void> createAccountTails(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS account_tails (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL,
        tail TEXT NOT NULL,
        created_at TEXT NOT NULL,
        UNIQUE(account_id, tail)
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS account_tails_account '
        'ON account_tails(account_id)');
  }

  /// تعبئة الكتابات من العمود القديم: صف واحد لكل حساب موجود، مرة واحدة في
  /// الترقية. الحسابات المقفولة كمان، عشان تاريخها يفضل مقروء.
  static Future<void> backfillAccountTails(DatabaseExecutor db) async {
    await db.execute('''
      INSERT OR IGNORE INTO account_tails (account_id, tail, created_at)
      SELECT id, last4, strftime('%Y-%m-%dT%H:%M:%fZ', 'now') FROM accounts
    ''');
  }

  static Future<void> createAppMeta(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  /// مفتاح علامة آخر استيراد من صندوق الرسائل في جدول app_meta.
  static const String lastInboxImportKey = 'last_inbox_import_at';

  @override
  Future<DateTime?> lastInboxImportAt() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'app_meta',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[lastInboxImportKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DateTime.tryParse((rows.first['value'] ?? '').toString());
  }

  @override
  Future<void> setLastInboxImportAt(DateTime value) async {
    final db = await database;
    await db.insert(
      'app_meta',
      <String, Object?>{
        'key': lastInboxImportKey,
        'value': value.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------
  // قواعد التصنيف اللي التطبيق بيتعلمها من تعديلات المستخدم.

  /// جدول القواعد: مفتاح متجر واحد لكل صف، والتصنيف اللي المستخدم اختاره.
  static Future<void> createMerchantRules(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS merchant_rules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        merchant_key TEXT NOT NULL UNIQUE,
        category TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  /// كل القواعد، آخر واحدة اتعدّلت الأول.
  Future<List<MerchantRule>> merchantRules() async {
    final db = await database;
    final List<Map<String, Object?>> rows =
        await db.query('merchant_rules', orderBy: 'updated_at DESC, id DESC');
    return <MerchantRule>[
      for (final Map<String, Object?> row in rows) MerchantRule.fromRow(row)
    ];
  }

  /// عدد القواعد — اللي بيظهر على صفها في الإعدادات.
  Future<int> merchantRuleCount() async {
    final db = await database;
    final List<Map<String, Object?>> rows =
        await db.rawQuery('SELECT COUNT(*) AS c FROM merchant_rules');
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<MerchantRule?> merchantRuleFor(String key) async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'merchant_rules',
      where: 'merchant_key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return MerchantRule.fromRow(rows.first);
  }

  /// بيتعلم قاعدة من تعديل المستخدم، وبيرجّع التصنيف اللي كان محفوظ قبلها
  /// (null يعني مفيش قاعدة كانت موجودة) عشان «تراجع» يقدر يرجّعها زي ما كانت.
  ///
  /// الاسم اللي مش صالح (فاضي) بيرجع null من غير ما يكتب حاجة: قاعدة على
  /// مفتاح فاضي كانت هتمسك كل رسالة من غير اسم.
  Future<String?> learnMerchantRule({
    required String merchant,
    required String category,
  }) async {
    final String? key = ruleKeyFor(merchant);
    if (key == null || category.trim().isEmpty) return null;
    final db = await database;
    return db.transaction<String?>((Transaction txn) async {
      final List<Map<String, Object?>> existing = await txn.query(
        'merchant_rules',
        columns: <String>['category'],
        where: 'merchant_key = ?',
        whereArgs: <Object?>[key],
        limit: 1,
      );
      final String now = DateTime.now().toIso8601String();
      if (existing.isEmpty) {
        await txn.insert('merchant_rules', <String, Object?>{
          'merchant_key': key,
          'category': category.trim(),
          'created_at': now,
          'updated_at': now,
        });
        return null;
      }
      final String previous = (existing.first['category'] ?? '').toString();
      await txn.update(
        'merchant_rules',
        <String, Object?>{'category': category.trim(), 'updated_at': now},
        where: 'merchant_key = ?',
        whereArgs: <Object?>[key],
      );
      return previous;
    });
  }

  /// بيرجّع القاعدة لحالتها قبل التعلّم: تصنيف قديم، أو مفيش قاعدة خالص.
  Future<void> restoreMerchantRule(String key, String? previousCategory) async {
    final db = await database;
    if (previousCategory == null) {
      await db.delete('merchant_rules',
          where: 'merchant_key = ?', whereArgs: <Object?>[key]);
      return;
    }
    await db.update(
      'merchant_rules',
      <String, Object?>{
        'category': previousCategory,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'merchant_key = ?',
      whereArgs: <Object?>[key],
    );
  }

  /// مسح قاعدة. الرسايل الجديدة بترجع للتصنيف التلقائي، والصفوف القديمة
  /// بتفضل بتصنيفها زي ما هي.
  Future<void> deleteMerchantRule(String key) async {
    final db = await database;
    await db.delete('merchant_rules',
        where: 'merchant_key = ?', whereArgs: <Object?>[key]);
  }

  // ---------------------------------------------------------------------
  // قايمة المراجعة: الرسايل اللي المحلّل رفضها.

  /// جدول الرسايل اللي المحلّل ما قدرش يحوّلها لمعاملة.
  ///
  /// `message_key` هو معرّف صندوق الرسائل، والـUNIQUE هو اللي بيمنع نفس
  /// الرسالة تدخل مرتين: الرسالة المرفوضة بتفضل في الصندوق (التطبيق ما
  /// بيشيلهاش)، فكل فتحة بتشوفها تاني — والصف بيتكتب مرة واحدة.
  ///
  /// `body` هو نص الرسالة زي ما وصل، ومفيش أي عملية بتعدّله: المعاملة اللي
  /// بتتعمل منه بتاخده هو نفسه في raw_sms.
  static Future<void> createReviewQueue(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sms_review_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        message_key TEXT NOT NULL UNIQUE,
        sender TEXT NOT NULL,
        body TEXT NOT NULL,
        received_at TEXT,
        created_at TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        dismiss_reason TEXT,
        resolved_at TEXT
      )
    ''');
  }


  /// بتحفظ الرسايل اللي المحلّل رفضها، وبترجّع عدد الرسايل اللي بقى ليها صف
  /// في القاعدة (اللي اتكتب دلوقتي + اللي كان ليها صف من فتحة سابقة).
  ///
  /// الفرق عن المسار القديم اللي كان بيسيب رسايل الكلمات مقصود:
  /// - الرسالة اللي قايمة الكلمات شايفاها «مش فلوس» بتتسجل هنا كمان، بحالة
  ///   `ignored`: مابنعرضهاش في قايمة المراجعة (مش معقولة يشيل ٤٦ كود تحقق
  ///   بإيده)، بس نسخة منها بتفضل موجودة. الرسالة اللي مش مقروءة ولسه ممكن
  ///   تكون فلوس بتتسجل `pending` زي الأول.
  /// - العدّاد هنا معناه «النسخة موجودة»، مش «اتضاف صف جديد». ده اللي بيخلي
  ///   إعادة المحاولة بعد فشل التأكيد تنفع: الصفوف موجودة، فالعدّاد بيساوي
  ///   العدد اللي اتبعت، والدفعة تتفك.
  ///
  /// الطابور بيعتمد على الرقم ده: ما بيفكش الدفعة غير لما كل رسالة فيها تبقى
  /// ليها نسخة، لأن ملف الانتظار هو النسخة الوحيدة.
  Future<int> quarantineRejectedMessages(List<InboxSms> messages) async {
    if (messages.isEmpty) return 0;
    final db = await database;
    return db.transaction<int>((Transaction txn) async {
      final List<KeywordEntry> keywords = await KeywordsStore(txn).entries();
      var stored = 0;
      for (final InboxSms message in messages) {
        final List<Map<String, Object?>> existing = await txn.query(
          'sms_review_queue',
          columns: <String>['id'],
          where: 'message_key = ?',
          whereArgs: <Object?>[message.id],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          // ليها صف بالفعل (حتى لو المستخدم شاله): النسخة موجودة.
          stored++;
          continue;
        }
        final KeywordVerdict verdict =
            decideByKeywords(message.body, keywords, hasAmount: true);
        // الإعلان بيتحفظ «ignored» زي الكلمة المانعة: نسخة موجودة، ومابتزحمش
        // قايمة المراجعة اللي بيشتغل عليها.
        final bool ignored = (verdict.entry != null && !verdict.isMovement) ||
            classifyPromotional(message.body) == PromoVerdict.promotional;
        await txn.insert('sms_review_queue', <String, Object?>{
          'message_key': message.id,
          'sender': message.sender,
          'body': message.body,
          'received_at': message.receivedAt,
          'created_at': DateTime.now().toIso8601String(),
          'status': ignored ? 'ignored' : 'pending',
        });
        stored++;
      }
      return stored;
    });
  }

  /// الرسايل اللي لسه محتاجة مراجعة، الأحدث الأول.
  Future<List<ReviewMessage>> pendingReviewMessages() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'sms_review_queue',
      where: "status = 'pending'",
      orderBy: "COALESCE(received_at, created_at) DESC, id DESC",
    );
    return <ReviewMessage>[for (final Map<String, Object?> row in rows) ReviewMessage.fromRow(row)];
  }

  /// عدد كلمات المستخدم في القايمة (الجاهزة مش محسوبة).
  Future<int> keywordCount() async {
    final db = await database;
    final List<Map<String, Object?>> rows =
        await db.rawQuery('SELECT COUNT(*) AS c FROM keywords');
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  /// كلمات المستخدم: القراءة والإضافة والشيل وعدد الرسايل اللي الكلمة
  /// قبلتها. القاعدة بتحمل كلماته هو بس، والجاهزة بتيجي من `keywords.dart`.
  Future<KeywordsStore> keywordsStore() async => KeywordsStore(await database);

  /// بيسجّل رسالة شبه مكررة في قايمة المراجعة، من غير أي أثر مالي.
  ///
  /// المفتاح بيبدأ بـ`possible_duplicate|` عشان مايتصادمش مع صف رسالة
  /// حقيقية، والقيد UNIQUE بيمنع صف تاني لنفس الرسالة لو اتقرت كذا مرة.
  static Future<void> _queuePossibleDuplicate(
    DatabaseExecutor txn, {
    required String senderKey,
    required String rawSms,
    required DateTime eventTime,
    required String dedupeKey,
  }) async {
    await txn.insert(
      'sms_review_queue',
      <String, Object?>{
        'message_key': 'possible_duplicate|$dedupeKey',
        'sender': senderKey,
        'body': rawSms,
        'received_at': eventTime.toIso8601String(),
        'created_at': DateTime.now().toIso8601String(),
        'status': 'possible_duplicate',
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// الرسايل اللي شبه مكررة ومستنية قراره، الأحدث الأول.
  Future<List<ReviewMessage>> possibleDuplicateReviewMessages() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'sms_review_queue',
      where: "status = 'possible_duplicate'",
      orderBy: "COALESCE(received_at, created_at) DESC, id DESC",
    );
    return <ReviewMessage>[
      for (final Map<String, Object?> row in rows) ReviewMessage.fromRow(row)
    ];
  }

  /// وصف المعاملة اللي كل رسالة شبه مكررة شبه ليها: المتجر والمبلغ.
  ///
  /// بيتحسب عند الفتح من الصفوف نفسها، مش بيتخزن: الرسالة اللي جاية بعد
  /// إصلاح أو مسح للمعاملة الأصلية مالهاش وصف، وساعتها السطر مايظهرش.
  Future<Map<int, String>> possibleDuplicateLabels() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'sms_review_queue',
      where: "status = 'possible_duplicate'",
    );
    final Map<int, String> out = <int, String>{};
    for (final Map<String, Object?> row in rows) {
      final DateTime? at =
          DateTime.tryParse((row['received_at'] ?? '').toString());
      // القاعدة بتحمل المبلغ بالقرش، واللي بيتعرض هنا جنيه — فالقراءة
      // بتعدّي على حدود الجنيه زي باقي الشاشات (`queryPounds`). قراءة خام
      // هنا كانت هتطبع المبلغ ١٠٠ ضعف في «ممكن تكون مكررة».
      final List<Map<String, Object?>> match = await db.queryPounds(
        'transactions',
        columns: <String>['title', 'amount', 'received_at'],
        where: at == null
            ? 'source_sender = ? AND raw_sms = ?'
            : 'source_sender = ? AND raw_sms = ? AND received_at BETWEEN ? AND ?',
        whereArgs: <Object?>[
          (row['sender'] ?? '').toString(),
          (row['body'] ?? '').toString(),
          if (at != null)
            at.subtract(const Duration(seconds: 90)).toIso8601String(),
          if (at != null) at.add(const Duration(seconds: 90)).toIso8601String(),
        ],
        orderBy: 'id DESC',
        limit: 1,
      );
      if (match.isEmpty) continue;
      final Map<String, Object?> tx = match.first;
      final String title = (tx['title'] ?? '').toString();
      final double amount = ((tx['amount'] as num?) ?? 0).toDouble();
      final DateTime? when =
          DateTime.tryParse((tx['received_at'] ?? '').toString());
      out[row['id'] as int] = '$title · ${formatMoney(amount)}'
          '${when == null ? '' : ' · ${when.day}/${when.month}'}';
    }
    return out;
  }

  /// الرسايل اللي اتحفظت كنسخة ومش محتاجة شغل (حالة `ignored`)، الأحدث الأول.
  ///
  /// مش في قايمة المراجعة عن قصد: دي رسالة كلمة من كلمات «مش فلوس» بتمنعها،
  /// ووجودها هنا معناه إن ليها نسخة تفضل في التطبيق حتى بعد ما الملف المنتظر
  /// بيتفك. بتتعرض مطوية في شاشة المراجعة عشان تبقى موجودة ومش مزحومة.
  Future<List<ReviewMessage>> ignoredReviewMessages() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'sms_review_queue',
      where: "status = 'ignored'",
      orderBy: "COALESCE(received_at, created_at) DESC, id DESC",
    );
    return <ReviewMessage>[
      for (final Map<String, Object?> row in rows) ReviewMessage.fromRow(row)
    ];
  }

  /// عدد الرسايل اللي محتاجة مراجعة — اللي بيظهر على صف الإعدادات.
  /// عدد اللي مستني قراره: الرسايل اللي المحلّل ما قدرش يقراها **وشبه
  /// المكررة**.
  ///
  /// شبه المكررة داخلة في العدد عن قصد: الصف اللي لازم المستخدم يدوّر عليه
  /// هو صف مش هيلاقيه، وقراره (١٧ ديسمبر) كان إن الرسالة التانية ما تختفيش.
  /// البادچ هو الباب، والشاشة هي اللي بتفرّق بين القسمين.
  Future<int> pendingReviewCount() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
        "SELECT COUNT(*) AS c FROM sms_review_queue "
        "WHERE status IN ('pending', 'possible_duplicate')");
    return (rows.first['c'] as int?) ?? 0;
  }

  /// بيشيل رسالة من القايمة بسبب مكتوب. الصف بيفضل موجود بحالته الجديدة،
  /// فلو نفس الرسالة اتقرت تاني من الصندوق ما بترجعش.
  Future<void> dismissReviewMessage(int id, String reason) async {
    final db = await database;
    await db.update(
      'sms_review_queue',
      <String, Object?>{
        'status': 'dismissed',
        'dismiss_reason': reason.trim().isEmpty ? 'بدون سبب' : reason.trim(),
        'resolved_at': DateTime.now().toIso8601String(),
      },
      where: "id = ? AND status IN ('pending', 'possible_duplicate')",
      whereArgs: <Object?>[id],
    );
  }

  /// بيسجّل معاملة من رسالة في القايمة، وبيعلّم الرسالة إنها اتسجلت في نفس
  /// الترانزاكشن: يا الاتنين يحصلوا يا ولا حاجة.
  ///
  /// نص الرسالة بيتكتب في `raw_sms` زي ما هو، والمعاملة بتاخد مفتاح تكرار
  /// من معرّف الرسالة نفسها، فمستحيل تتسجل مرتين لو المستخدم داس مرتين.
  Future<int> createTransactionFromReviewMessage({
    required int reviewId,
    required String title,
    required String type,
    required double amount,
    required String category,
    required DateTime date,
    int? accountId,
  }) async {
    final db = await database;
    return db.transaction<int>((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'sms_review_queue',
        where: 'id = ?',
        whereArgs: <Object?>[reviewId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw StateError('الرسالة مش موجودة');
      }
      final Map<String, Object?> row = rows.first;
      // شبه المكررة بتتسجل من نفس المسار: القرار واحد، والقيد على الحالة
      // بيمنع التسجيل مرتين.
      final String status = (row['status'] ?? '').toString();
      if (status != 'pending' && status != 'possible_duplicate') {
        throw StateError('الرسالة اتعالجت بالفعل');
      }
      final String messageKey = (row['message_key'] ?? '').toString();
      final String dedupeKey = 'review|$messageKey';
      final List<Map<String, Object?>> duplicate = await txn.queryPounds(
        'transactions',
        columns: <String>['id'],
        where: 'dedupe_key = ?',
        whereArgs: <Object?>[dedupeKey],
        limit: 1,
      );
      if (duplicate.isNotEmpty) {
        throw StateError('الرسالة اتسجلت بالفعل');
      }

      // وقت العملية: تاريخ المستخدم + وقت وصول الرسالة لو معروف، وإلا
      // الظهر. تاريخ لوحده كان بيخلي الصف الساعة 00:00 لكل رسالة.
      final DateTime? received =
          DateTime.tryParse((row['received_at'] ?? '').toString());
      final DateTime eventTime = DateTime(date.year, date.month, date.day,
          received?.hour ?? 12, received?.minute ?? 0);

      final int txId = await txn.insertPounds('transactions', <String, Object?>{
        'account_id': accountId,
        'title': title.trim(),
        'type': type,
        'amount': amount,
        'category': category,
        'raw_sms': (row['body'] ?? '').toString(),
        'source_sender': (row['sender'] ?? '').toString().trim().toLowerCase(),
        'received_at': eventTime.toIso8601String(),
        'dedupe_key': dedupeKey,
        'created_at': DateTime.now().toIso8601String(),
        'manual_account_choice': accountId == null ? 0 : 1,
      }, conflictAlgorithm: ConflictAlgorithm.abort);
      if (accountId != null) {
        await _shiftBalance(txn, accountId, balanceEffectOf(type, amount));
      }
      await txn.update(
        'sms_review_queue',
        <String, Object?>{
          'status': 'created',
          'resolved_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[reviewId],
      );
      return txId;
    });
  }

  /// بيسجّل الرسالة على أكتر من حساب: صف معاملة لكل حساب اختاره المستخدم،
  /// وكل حساب رصيده بيتحرك زي ما هو مكتوب في الصف.
  ///
  /// ده قرار المستخدم وقت المراجعة، مش استنتاج التطبيق: الرسالة اللي بتطابق
  /// حسابين بيختار هو واحد أو الاتنين، والمبلغ بيتطبّق على كل حساب اختاره.
  /// مفتاح التكرار فيه معرّف الحساب، فصفين لنفس الرسالة مش تكرار.
  Future<List<int>> createTransactionFromReviewMessageOnAccounts({
    required int reviewId,
    required List<int> accountIds,
    required String title,
    required String type,
    required double amount,
    required String category,
    required DateTime date,
  }) async {
    final db = await database;
    return db.transaction<List<int>>((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'sms_review_queue',
        where: 'id = ?',
        whereArgs: <Object?>[reviewId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('الرسالة مش موجودة');
      final Map<String, Object?> row = rows.first;
      // شبه المكررة بتتسجل من نفس المسار: القرار واحد، والقيد على الحالة
      // بيمنع التسجيل مرتين.
      final String status = (row['status'] ?? '').toString();
      if (status != 'pending' && status != 'possible_duplicate') {
        throw StateError('الرسالة اتعالجت بالفعل');
      }
      final String messageKey = (row['message_key'] ?? '').toString();
      final DateTime? received =
          DateTime.tryParse((row['received_at'] ?? '').toString());
      final DateTime eventTime = DateTime(date.year, date.month, date.day,
          received?.hour ?? 12, received?.minute ?? 0);
      final List<int> created = <int>[];
      for (final int accountId in accountIds) {
        final String dedupeKey = 'review|$messageKey|$accountId';
        final List<Map<String, Object?>> duplicate = await txn.queryPounds(
          'transactions',
          columns: <String>['id'],
          where: 'dedupe_key = ?',
          whereArgs: <Object?>[dedupeKey],
          limit: 1,
        );
        if (duplicate.isNotEmpty) continue;
        final int txId = await txn.insertPounds('transactions', <String, Object?>{
          'account_id': accountId,
          'title': title.trim(),
          'type': type,
          'amount': amount,
          'category': category,
          'raw_sms': (row['body'] ?? '').toString(),
          'source_sender':
              (row['sender'] ?? '').toString().trim().toLowerCase(),
          'received_at': eventTime.toIso8601String(),
          'dedupe_key': dedupeKey,
          'created_at': DateTime.now().toIso8601String(),
          'manual_account_choice': 1,
        }, conflictAlgorithm: ConflictAlgorithm.abort);
        await _shiftBalance(txn, accountId, balanceEffectOf(type, amount));
        created.add(txId);
      }
      if (created.isEmpty) throw StateError('الرسالة اتسجلت بالفعل');
      await txn.update(
        'sms_review_queue',
        <String, Object?>{
          'status': 'created',
          'resolved_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[reviewId],
      );
      return created;
    });
  }

  // ---------------------------------------------------------------------
  // مفتاح/قيمة للتطبيق نفسه (إعدادات القفل). نفس جدول app_meta.

  @override
  Future<String?> readMeta(String key) async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'app_meta',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value']?.toString();
  }

  @override
  Future<void> writeMeta(String key, String value) async {
    final db = await database;
    await db.insert(
      'app_meta',
      <String, Object?>{'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// هل التطبيق ده اشتغل قبل كده؟ (فيه حساب أو معاملة واحدة على الأقل)
  ///
  /// شاشة «الجديد» بتسأل السؤال ده في حالة واحدة بس: مستخدم عنده بيانات من
  /// نسخة قديمة، ومفيش عنده علامة «آخر نسخة اتشافت» لأن الخاصية نفسها لسه
  /// جديدة. من غير السؤال ده، أول إصدار فيه الشاشة كان هيعدّي عليه من غير ما
  /// يشوف حاجة، والخاصية تبان مش شغالة.
  Future<bool> hasExistingUserData() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT (SELECT COUNT(*) FROM accounts) + '
        '(SELECT COUNT(*) FROM transactions) AS n');
    if (rows.isEmpty) return false;
    final Object? value = rows.first['n'];
    final int count = value is int ? value : int.tryParse('$value') ?? 0;
    return count > 0;
  }

  /// جدول تصنيفات المستخدم. معرّف التصنيف المخصص بيبقى `custom_<id>` عشان
  /// مايتلخبطش مع أي معرّف من الافتراضيين.
  static Future<void> _createCustomCategories(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS custom_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        icon_code INTEGER,
        parent TEXT,
        created_at TEXT NOT NULL
      )
    ''');
  }

  /// كل التصنيفات اللي المستخدم ضافها، الأحدث الأول.
  Future<List<Map<String, dynamic>>> customCategories() async {
    final db = await database;
    return db.query('custom_categories', orderBy: 'id DESC');
  }

  /// بيضيف تصنيف باسم المستخدم. الاسم المتكرر بيرجع الصف الموجود بدل ما
  /// يرمي استثناء، فمستخدم بيضيف نفس الاسم مرتين مابيشوفش خطأ.
  Future<int> addCustomCategory(String name, {String? parent}) async {
    final db = await database;
    final String clean = name.trim();
    if (clean.isEmpty) {
      throw ArgumentError.value(name, 'name', 'اسم التصنيف ما ينفعش يبقى فاضي');
    }
    final List<Map<String, dynamic>> existing = await db.query(
      'custom_categories',
      columns: <String>['id'],
      where: 'name = ?',
      whereArgs: <Object?>[clean],
      limit: 1,
    );
    if (existing.isNotEmpty) return existing.first['id'] as int;
    return db.insert('custom_categories', <String, Object?>{
      'name': clean,
      'parent': parent,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// Opens a database that belongs to this instance alone. Tests use an
  /// in-memory database by default so they never read or write the user's
  /// real accounts.
  @visibleForTesting
  static Future<DatabaseService> openForTesting({String? path}) async {
    final service = DatabaseService._init();
    service._database =
        await _openAt(path ?? inMemoryDatabasePath, singleInstance: path != null);
    return service;
  }

  /// الاختبارات اللي بتشغّل الشاشة الحقيقية بتستخدم نفس الـinstance، والـffi
  /// بيحط ملف قاعدة البيانات في مسار واحد ثابت لكل الاختبارات. فلما سويتين
  /// يشتغلوا في نفس الوقت (flutter test -j N) كل واحد فيهم بيمسح صفوف التاني
  /// وهو شغال، واللقطة بتصوّر شاشة فاضية أو أرقام حد تاني. اللي بيشغّل
  /// الشاشة بينادي الدالة دي في الأول، فكل سويت بيقعد على قاعدة في الذاكرة
  /// لوحده ومفيش ملف مشترك خالص.
  @visibleForTesting
  static Future<void> useInMemoryDatabaseForTesting() async {
    instance._database =
        await _openAt(inMemoryDatabasePath, singleInstance: false);
    // قاعدة في الذاكرة بتبدأ نضيفة، يعني من غير علامة سؤال الاسم — والحوار
    // كان بيقعد فوق الشاشة في كل اختبار بيصوّر التطبيق. الاختبار اللي معناه
    // بالسؤال (user_name_test) بيمسح العلامة بنفسه.
    await markUserNameAsked(instance);
  }

  @visibleForTesting
  Future<void> createAccount({
    required String bankName,
    required String accountType,
    required String last4,
    required double initialBalance,
  }) =>
      addAccount(
        bankName: bankName,
        accountType: accountType,
        last4: last4,
        initialBalance: initialBalance,
      );

  @visibleForTesting
  Future<void> closeForTesting() async {
    await _database?.close();
    _database = null;
  }

  /// بتقفل اتصال السنجلتون وتسيبه يتفتح من جديد — بتستخدمها الاختبارات عشان
  /// تحاكي أول تشغيل على جهاز نضيف. الاتصال بقى per-instance عشان الاختبار
  /// يفتح قاعدة معزولة، فالثابت ده بيقفل النسخة اللي التطبيق شغال عليها.
  @visibleForTesting
  static Future<void> closeSingletonForTesting() async {
    await instance.closeForTesting();
  }

  @visibleForTesting
  static Future<void> migrateV1ToV2(DatabaseExecutor db) async {
    await db.execute('ALTER TABLE accounts RENAME TO accounts_v1');
    await db.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_name TEXT NOT NULL,
        account_type TEXT NOT NULL,
        last4 TEXT NOT NULL,
        balance REAL NOT NULL
      )
    ''');
    await db.execute('''
      INSERT INTO accounts (id, bank_name, account_type, last4, balance)
      SELECT id, bank_name, account_type, last4, balance FROM accounts_v1
    ''');
    await db.execute('DROP TABLE accounts_v1');

    // Rebuild transactions: raw message text alone is not a safe global key.
    await db.execute('ALTER TABLE transactions RENAME TO transactions_v1');
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER,
        title TEXT NOT NULL,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        raw_sms TEXT NOT NULL,
        source_sender TEXT,
        received_at TEXT,
        dedupe_key TEXT UNIQUE,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      INSERT INTO transactions
        (id, account_id, title, type, amount, category, raw_sms, received_at, created_at)
      SELECT id, account_id, title, type, amount, category, raw_sms, created_at, created_at
      FROM transactions_v1
    ''');
    await db.execute('DROP TABLE transactions_v1');
  }

  Future<void> addAccount({
    required String bankName,
    required String accountType,
    required String last4,
    required double initialBalance,
    String? walletNumber,
    double? creditLimit,
    List<String>? tails,
  }) async {
    final db = await database;
    final normalizedLast4 = trailingLast4(last4);
    // أول كتابة هي اللي بتتحفظ في العمود القديم، والباقي في جدول الكتابات.
    final List<String> writings = <String>[
      normalizedLast4,
      if (tails != null) ...tails,
    ];
    final existing = await db.queryPounds(
      'accounts',
      columns: ['id'],
      where: 'bank_name = ? AND account_type = ? AND last4 = ?',
      whereArgs: [bankName.trim(), accountType, normalizedLast4],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final int id = existing.first['id'] as int;
      await db.updatePounds(
          'accounts',
          <String, Object?>{
            'balance': initialBalance,
            // الحد الائتماني بيتكتب بس لما يتبعت: تعديل رصيد كارت من غير
            // حد ما بيمسحش الحد اللي اتسجل قبل كده.
            if (creditLimit != null) 'credit_limit': creditLimit,
          },
          where: 'id = ?',
          whereArgs: [id]);
      // الكتابات بتتضاف على اللي موجود، مش بتستبدله: الحساب اللي ليه كتابة
      // قديمة مابيخسرهاش لما يتكتب من الشاشة تاني.
      final List<Map<String, Object?>> current = await db.query('account_tails',
          columns: <String>['tail'],
          where: 'account_id = ?',
          whereArgs: <Object?>[id]);
      await saveAccountTails(db, id, <String>[
        for (final Map<String, Object?> row in current) '${row['tail']}',
        ...writings,
      ]);
    } else {
      final int id = await db.insertPounds('accounts', {
        'bank_name': bankName.trim(),
        'account_type': accountType,
        'last4': normalizedLast4,
        'balance': initialBalance,
        'wallet_number': walletNumber,
        'credit_limit': creditLimit,
      });
      await saveAccountTails(db, id, writings);
    }
  }

  /// كتابات الحساب المحفوظة، والأساسية (اللي في `accounts.last4`) أول واحدة.
  Future<List<String>> accountWritings(int accountId) async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query('account_tails',
        columns: <String>['tail'],
        where: 'account_id = ?',
        whereArgs: <Object?>[accountId],
        orderBy: 'id');
    final List<Map<String, Object?>> account = await db.queryPounds('accounts',
        columns: <String>['last4'],
        where: 'id = ?',
        whereArgs: <Object?>[accountId],
        limit: 1);
    final String primary =
        account.isEmpty ? '' : normalizeAccountTail('${account.first['last4']}');
    final List<String> out = <String>[
      if (primary.isNotEmpty) primary,
      for (final Map<String, Object?> row in rows)
        if (normalizeAccountTail('${row['tail']}') != primary)
          normalizeAccountTail('${row['tail']}'),
    ];
    return out;
  }

  /// عدد الرسايل المحفوظة اللي الكتابة دي كانت مطابقة ليها على الحساب.
  ///
  /// بيتقال للمستخدم قبل ما يشيل كتابة: الرسايل دي مابتتشالش، بس هو لازم
  /// يعرف إن الكتابة كانت شغّالة.
  Future<int> messagesMatchedByWriting(int accountId, String writing) async {
    final String value = normalizeAccountTail(writing);
    if (value.isEmpty) return 0;
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM transactions '
      'WHERE account_id = ? AND account_tail IS NOT NULL',
      <Object?>[accountId],
    );
    final int linked = (rows.first['n'] as num?)?.toInt() ?? 0;
    if (linked == 0) return 0;
    final List<Map<String, Object?>> matched = await db.rawQuery(
      'SELECT account_tail FROM transactions '
      'WHERE account_id = ? AND account_tail IS NOT NULL',
      <Object?>[accountId],
    );
    var count = 0;
    for (final Map<String, Object?> row in matched) {
      if (normalizeAccountTail('${row['account_tail']}') == value) count++;
    }
    return count;
  }

  /// بيحفظ كتابات الحساب من شاشة التعديل.
  ///
  /// أول كتابة بتفضل `accounts.last4` زي ما هي — الشاشات القديمة والمطابقة
  /// بتقرا منها. مفيش صف معاملة بيتغيّر: الكتابة اللي اتشالت بتسيب رسايلها
  /// مربوطة بالحساب زي ما هي.
  Future<void> saveAccountWritings(int accountId, List<String> writings) async {
    final db = await database;
    final List<Map<String, Object?>> account = await db.queryPounds('accounts',
        columns: <String>['last4'],
        where: 'id = ?',
        whereArgs: <Object?>[accountId],
        limit: 1);
    if (account.isEmpty) return;
    final String primary = normalizeAccountTail('${account.first['last4']}');
    final List<String> ordered = <String>[
      if (primary.isNotEmpty) primary,
      for (final String raw in writings)
        if (normalizeAccountTail(raw) != primary) raw,
    ];
    await saveAccountTails(db, accountId, ordered);
  }

  /// الحد الائتماني لكارت. null = مفيش حد مسجّل، وده اللي بيخلّي الصف يطلب
  /// من المستخدم يحدده.
  Future<void> saveAccountCreditLimit(int accountId, double? limit) async {
    final db = await database;
    // كارت جاي من 1.7.1 ورصيده لسه «حد متاح»: أول ما الحد يتسجل، المديونية =
    // الحد − المتاح، والعلامة بتتشال. من غير كده الرقم كان هيتقرا بالمعنى
    // الجديد وهو مكتوب بالقديم.
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'accounts',
      columns: <String>['balance', 'legacy_available'],
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
      limit: 1,
    );
    final Map<String, Object?>? row = rows.isEmpty ? null : rows.first;
    final bool legacy =
        ((row?['legacy_available'] as num?)?.toInt() ?? 0) == 1;
    final Map<String, Object?> values = <String, Object?>{'credit_limit': limit};
    if (limit != null && limit > 0 && legacy) {
      final double stored = (row?['balance'] as num?)?.toDouble() ?? 0;
      values['balance'] = poundsFromPiastres(piastresFromPounds(limit) - piastresFromPounds(stored));
      values['legacy_available'] = 0;
    }
    await db.updatePounds(
      'accounts',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
    );
  }

  /// تعديل رصيد/اسم حساب من غير ما نلمس أرقامه.
  /// رقم المحفظة الكامل. فاضي معناه «مفيش رقم» (NULL)، مش صفر ولا نص فاضي
  /// بيتخزن: المطابقة بتقرا العمود ده مباشرة.
  Future<void> saveAccountWalletNumber(int accountId, String? walletNumber) async {
    final db = await database;
    final String trimmed = (walletNumber ?? '').trim();
    await db.updatePounds(
      'accounts',
      <String, Object?>{'wallet_number': trimmed.isEmpty ? null : trimmed},
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
    );
  }

  Future<void> updateAccountDetails({
    required int accountId,
    required String bankName,
    required double balance,
  }) async {
    final db = await database;
    await db.updatePounds(
      'accounts',
      {'bank_name': bankName.trim(), 'balance': balance},
      where: 'id = ?',
      whereArgs: [accountId],
    );
  }

  /// تغيير أرقام تعريف الحساب: بيقفل القديم (بمعاملاته التاريخية زي ما هي) ويفتح
  /// حساب جديد بنفس الرصيد. بيرجّع id الحساب الجديد.
  Future<int> replaceAccountWithNewIdentity({
    required int accountId,
    required String bankName,
    required String accountType,
    required String last4,
    required double balance,
    double? creditLimit,
    String? walletNumber,
  }) async {
    final db = await database;
    return db.transaction<int>((txn) async {
      final String newTail = trailingLast4(last4);
      final List<Map<String, Object?>> previous = await txn.query(
          'account_tails',
          columns: <String>['tail'],
          where: 'account_id = ?',
          whereArgs: <Object?>[accountId]);
      final Map<String, Object?> oldRow = (await txn.queryPounds('accounts',
          columns: <String>['last4', 'legacy_available'],
          where: 'id = ?',
          whereArgs: <Object?>[accountId],
          limit: 1))
          .first;
      final String oldTail = normalizeLast4('${oldRow['last4']}');
      // كارت جاي من 1.7.1 لسه رصيده «حد متاح»: الهوية الجديدة بتاخد نفس
      // المعنى. لو الحد بقى معروف في نفس الشاشة، بيتحول لمديونية هنا زي
      // ما `saveAccountCreditLimit` بيعمل.
      final bool legacy =
          ((oldRow['legacy_available'] as num?)?.toInt() ?? 0) == 1;
      final bool converts = legacy && creditLimit != null && creditLimit > 0;
      final double newBalance = converts
          ? poundsFromPiastres(piastresFromPounds(creditLimit) - piastresFromPounds(balance))
          : balance;
      await txn.updatePounds(
        'accounts',
        {'closed_at': DateTime.now().toIso8601String()},
        where: 'id = ? AND closed_at IS NULL',
        whereArgs: [accountId],
      );
      final int newId = await txn.insertPounds('accounts', {
        'bank_name': bankName.trim(),
        'account_type': accountType,
        'last4': newTail,
        'balance': newBalance,
        // الحد الائتماني بيمشي مع الهوية الجديدة، وإلا كان ضاع مع تغيير رقم.
        'credit_limit': creditLimit,
        'legacy_available': (legacy && !converts) ? 1 : 0,
        // ورقم المحفظة كمان: هو هوية المطابقة بتاعتها.
        'wallet_number': walletNumber,
      });
      // الكتابات بتنتقل مع الحساب: القديمة اللي كانت عليه (ماعدا الرقم اللي
      // اتغيّر) + الرقم الجديد. غير كده شغله في الشاشة كان بيضيع في صمت.
      await saveAccountTails(txn, newId, <String>[
        newTail,
        for (final Map<String, Object?> row in previous)
          if (normalizeLast4('${row['tail']}') != oldTail) '${row['tail']}',
      ]);
      return newId;
    });
  }

  /// عدد المعاملات المرتبطة بحساب — بتتعرض في تأكيد الحذف قبل ما المستخدم
  /// يوافق، عشان يعرف حجم اللي بيروح.
  Future<int> countTransactionsForAccount(int accountId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM transactions WHERE account_id = ?',
      [accountId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// بتحذف الحساب **بس**. رسايله المحفوظة (معاملاته) مابتتمسحش: بتفصل عنه
  /// وبتبقى «من غير حساب»، وبتفضل داخلة في مجاميع الصرف والدخل زي ما هي.
  ///
  /// ده قرار المستخدم: الرسالة مش ملك الحساب، وضياعها مع الحساب كان بيخلي
  /// حساب جديد بنفس البنك والرقم مايلاقيش حاجة يزامنها. الرسايل بتفضل، وأي
  /// حساب جديد يطابقها بيلاقيها في أول مزامنة.
  ///
  /// العلامتين اللي بيمنعوا المزامنة من إنها تعرض الصف تاني بيتشالوا كمان:
  /// الصف مابقاش على حساب، والاختيار القديم كان لحساب مش موجود، وكان هيخلّي
  /// المزامنة تسيبه للأبد وتسكت.
  ///
  /// وبترجّع عدد المعاملات اللي اتفصلت عن الحساب.
  Future<int> deleteAccountCascade(int accountId) async {
    final db = await database;
    return db.transaction<int>((txn) async {
      final rows = await txn.rawQuery(
        'SELECT COUNT(*) AS c FROM transactions WHERE account_id = ?',
        [accountId],
      );
      final count = (rows.first['c'] as int?) ?? 0;
      await txn.updatePounds(
        'transactions',
        <String, Object?>{
          'account_id': null,
          'manual_account_choice': 0,
          'sync_balance_excluded': 0,
        },
        where: 'account_id = ?',
        whereArgs: <Object?>[accountId],
      );
      await txn.delete('accounts', where: 'id = ?', whereArgs: [accountId]);
      return count;
    });
  }

  /// Imports one SMS. True when it was stored as a new transaction.
  Future<bool> processIncomingSms(
    String sender,
    String rawSms, {
    DateTime? receivedAt,
    bool isHistoricalImport = false,
  }) async {
    final InboxImportOutcome outcome = await importSms(
      sender,
      rawSms,
      receivedAt: receivedAt,
      isHistoricalImport: isHistoricalImport,
    );
    return outcome == InboxImportOutcome.saved;
  }

  /// Conservative identity rules shared by import and account sync.
  /// الحساب اللي الرسالة بتروح له. لو أكتر من حساب طابق، بيرجع null:
  /// الرسالة الغامضة مابتتربطش لوحدها: الحركة بتتسجل من غير حساب
  /// (account_id فاضي) وبتظهر في «معاملات من غير حساب» لحد ما المستخدم يحدد
  /// الحساب. قايمة المراجعة مش مكانها — دي للرسايل اللي المحلّل رفضها بس
  /// (`quarantineRejectedMessages`).
  static Map<String, Object?>? _resolveSmsAccount(
    String sender,
    ParsedSmsResult parsed,
    Iterable<Map<String, Object?>> accounts,
  ) {
    final List<Map<String, Object?>> matches =
        _matchingAccounts(sender, parsed, accounts);
    return matches.length == 1 ? matches.single : null;
  }

  /// كل الحسابات اللي الرسالة دي بتطابقها. واحد معناها ربط، واتنين أو أكتر
  /// معناها غموض: الحركة بتتسجل من غير حساب وبتظهر في «معاملات من غير حساب»،
  /// مش في قايمة المراجعة.
  static List<Map<String, Object?>> _matchingAccounts(
    String sender,
    ParsedSmsResult parsed,
    Iterable<Map<String, Object?>> accounts,
  ) {
    final open = accounts.where((account) => account['closed_at'] == null);
    // الشبكات المعروفة مش بنوك: لو الرسالة طبعت ذيل، هو اللي بيحدد الحساب.
    // غير كده، مسار البنك/المحفظة يفضل بنفس الترتيب والقواعد.
    final String? printedTail = parsed.last4Digits;
    if (printedTail != null && isTailLinkingNetworkSender(sender)) {
      return _accountsMatchingTail(open, printedTail).toList();
    }
    // هوية المرسل من نفس السجل اللي البادچ بيتحسب منه. الجدول واحد، فمستحيل
    // الصف يعرض «NBE» والقاعدة ترفض الربط لأنه مش عارف إن المرسل هو نفسه.
    final BankEntry? senderBank = bankEntryFor(sender);
    bool sameBank(Map<String, Object?> account) {
      final BankEntry? accountBank =
          bankEntryFor('${account['bank_name'] ?? ''}');
      if (senderBank != null && accountBank != null) {
        return senderBank.number == accountBank.number;
      }
      // واحد من الاتنين مش على السجل: المقارنة الحرفية بس، مفيش تخمين.
      final String bank = (account['bank_name'] ?? '').toString().trim().toLowerCase();
      final String senderKey = sender.trim().toLowerCase();
      return bank.isNotEmpty && bank == senderKey;
    }

    // محفظة ليها رقم مسجّل: الرقم الكامل هو الهوية، ومابيتطابقش بآخر أربع.
    // آخر أربع أرقام مش هوية — محفظتين مختلفتين ممكن يتقفلوا على نفس الأربع.
    final Set<String> messageNumbers = walletNumberKeysIn(
            '${parsed.normalizedRawSms}')
        .where(isEgyptianMobileKey)
        .toSet();
    if (messageNumbers.isNotEmpty) {
      final List<Map<String, Object?>> byNumber = open.where((a) {
        if (a['account_type'] != 'wallet') return false;
        final String key = walletNumberKey('${a['wallet_number'] ?? ''}');
        return key.length >= 8 && messageNumbers.contains(key);
      }).where(sameBank).toList();
      // الرقم الكامل بيغلب أي ذيل، حتى لو حسابين بنفس آخر أربع.
      if (byNumber.isNotEmpty) return byNumber;
      // الرقم اللي في الرسالة مش بتاع أي حساب: مابنقفلش الرسالة عليه،
      // وبنكمّل بالذيل والبنك زي الأول. رسايل المحافظ بتحمل رقم الطرف التاني
      // (اللي حوّل أو اللي اتحوّل له) بشكل عادي، والرقم ده مش هوية حسابنا.
    }

    if (printedTail != null) {
      return _accountsMatchingTail(open, printedTail).where(sameBank).toList();
    }
    // محفظة: المرسل محفظة على السجل، والحساب اللي عليها محفظة من نفس المحفظة.
    if (senderBank != null && senderBank.number >= 101) {
      final wallets = open
          .where((a) {
            if (a['account_type'] != 'wallet') return false;
            final BankEntry? accountBank =
                bankEntryFor('${a['bank_name'] ?? ''}');
            return accountBank != null && accountBank.number == senderBank.number;
          })
          .toList();
      if (wallets.isEmpty) return const <Map<String, Object?>>[];
      // رقم المحفظة المسجل على الحساب هو رقمه هو. لو الرسالة ذكرته، دي أقوى
      // إشارة وبترجّح حساب واحد حتى لو فيه أكتر من محفظة لنفس المحفظة.
      // و`counterparty` في تحويل المحفظة هو رقم **الطرف التاني** مش رقمه،
      // فمقارنته برقم الحساب كانت هتخلّي التحويل الصحيح ما يتربطش. عشان كده
      // بنقارن الرقم بنص الرسالة كلها.
      final String digits = digitsOnly(
          '${parsed.counterparty ?? ''} ${parsed.normalizedRawSms}');
      final matches = wallets.where((a) {
        final String stored =
            normalizeWalletNumber('${a['wallet_number'] ?? ''}');
        return stored.length >= 9 && digits.contains(stored);
      }).toList();
      if (matches.length == 1) return matches;
      return wallets;
    }
    return const <Map<String, Object?>>[];
  }

  /// كل حساب بيتحسب مرة، حتى لو أكتر من كتابة من كتاباته طابقت.
  static Iterable<Map<String, Object?>> _accountsMatchingTail(
    Iterable<Map<String, Object?>> accounts,
    String printedTail,
  ) {
    final String tail = normalizeAccountTail(printedTail);
    return accounts.where((account) {
      final List<String> tails = account['tails'] is List
          ? (account['tails']! as List).map((Object? t) => '$t').toList()
          : <String>[normalizeLast4('${account['last4'] ?? ''}')];
      return tails.any((stored) => tailMatchesVariant(stored, tail));
    });
  }

  /// اسم البنك اللي بيتقال في شاشة المزامنة لمُرسل مش لاقي حساب.
  ///
  /// من سجل البنك المركزي نفسه اللي البادچ واللوجو بيقروا منه، فالمستخدم
  /// بيقرا نفس الاسم اللي شايفه في القايمة. المُرسل اللي مش على السجل بيتكتب
  /// زي ما هو بدل ما نخترعله اسم بنك.
  static String _syncBankLabel(String sender) {
    final BankEntry? entry = bankEntryFor(sender);
    if (entry == null) return sender.trim().toUpperCase();
    final String name = bankDisplayName(entry.nameAr);
    final String code = entry.codes.isEmpty ? '' : entry.codes.first;
    if (code.isEmpty || name.contains(code)) return name;
    return '$name ($code)';
  }

  /// كل الحسابات اللي الرسالة بتطابقها، للاختبارات ولقايمة المراجعة.
  @visibleForTesting
  static Future<List<Map<String, Object?>>> matchingAccountsForSms(
      String sender, String rawSms) async {
    final ParsedSmsResult? parsed = EgyptSmsParser.parse(sender, rawSms);
    if (parsed == null) return const <Map<String, Object?>>[];
    final DatabaseExecutor db = await instance.database;
    return _matchingAccounts(sender, parsed, await accountsWithTails(db));
  }

  /// المطابقة زي ما الاستيراد بيعملها بالظبط، من غير كتابة: للاختبارات.
  @visibleForTesting
  static Future<Map<String, Object?>?> matchAccountForSms(
      String sender, String rawSms) async {
    final ParsedSmsResult? parsed = EgyptSmsParser.parse(sender, rawSms);
    if (parsed == null) return null;
    final DatabaseExecutor db = await instance.database;
    return _resolveSmsAccount(sender, parsed, await accountsWithTails(db));
  }

  /// Imports one SMS and says what happened to it.
  ///
  /// The queue has to tell a duplicate from a record it could not read: a
  /// duplicate is safe to acknowledge, a rejected record is not.
  @override
  Future<InboxImportOutcome> importSms(
    String sender,
    String rawSms, {
    DateTime? receivedAt,
    bool? isHistoricalImport,
  }) {
    // كل رسالة بتتحفظ من خلال طابور الكتابة: استيرادان في نفس اللحظة
    // بيتنفذوا واحد ورا التاني بدل ما يتخانقوا على القاعدة.
    return serializedWrite(() => _storeSms(sender, rawSms,
        receivedAt: receivedAt, isHistoricalImport: isHistoricalImport));
  }

  Future<bool> _simulateSms(String sender, String body) async {
    if (!kShowTestMenu) throw StateError('SMS simulation is disabled');
    return await _storeSms(sender, body, simulator: true) == InboxImportOutcome.saved;
  }

  /// بيسجّل شحن المحفظة كحركة واحدة بين حسابين، أو بيرجّع null لو الحسابين
  /// مش موجودين (وساعتها الرسالة بتكمل على المسار العادي: مصروف على الكارت).
  ///
  /// الصفين نوعهم `transfer`: مش دخل ومش مصروف، والتحليلات بتستثنيهم.
  static Future<InboxImportOutcome?> _bookWalletTopUp(
    Transaction txn, {
    required String sender,
    required ParsedSmsResult parsed,
    required WalletTopUp topUp,
    required DateTime eventTime,
    required DateTime arrivalTime,
    required String senderKey,
    required String dedupeKey,
    required bool historical,
  }) async {
    final List<Map<String, Object?>> accounts = await accountsWithTails(txn);
    final List<Map<String, Object?>> open =
        accounts.where((Map<String, Object?> a) => a['closed_at'] == null).toList();

    // المحفظة: حساب محفظة من نفس المحفظة اللي بعتت الرسالة.
    final BankEntry? senderBank = bankEntryFor(sender);
    final List<Map<String, Object?>> wallets = open.where((Map<String, Object?> a) {
      if (a['account_type'] != 'wallet') return false;
      final BankEntry? accountBank = bankEntryFor('${a['bank_name'] ?? ''}');
      return senderBank != null &&
          accountBank != null &&
          accountBank.number == senderBank.number;
    }).toList();

    // المصدر: الحساب اللي آخر أرقامه زي ما الرسالة كتبت.
    final String tail = normalizeAccountTail(topUp.sourceTail);
    final List<Map<String, Object?>> sources = open.where((Map<String, Object?> a) {
      final List<String> tails = a['tails'] is List
          ? (a['tails']! as List).map((Object? t) => '$t').toList()
          : <String>[normalizeLast4('${a['last4'] ?? ''}')];
      for (final String stored in tails) {
        if (tailMatchesVariant(stored, tail)) return true;
      }
      return false;
    }).toList();

    if (wallets.length != 1 || sources.length != 1) return null;
    final Map<String, Object?> wallet = wallets.single;
    final Map<String, Object?> source = sources.single;
    if (wallet['id'] == source['id']) return null;

    final String now = arrivalTime.toIso8601String();
    final Map<String, Object?> row = <String, Object?>{
      'title': parsed.merchant,
      'type': 'transfer',
      'amount': parsed.amount,
      'category': 'تحويلات',
      'raw_sms': parsed.normalizedRawSms,
      'account_tail': parsed.last4Digits,
      'source_sender': senderKey,
      'received_at': eventTime.toIso8601String(),
      'created_at': now,
    };
    await txn.insertPounds('transactions', <String, Object?>{
      ...row,
      'account_id': source['id'],
      'dedupe_key': dedupeKey,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
    await txn.insertPounds('transactions', <String, Object?>{
      ...row,
      'account_id': wallet['id'],
      // المفتاح التاني بيقفل التكرار برضه: الرسالة الواحدة ما بتتسجلش مرتين.
      'dedupe_key': '$dedupeKey|wallet',
    }, conflictAlgorithm: ConflictAlgorithm.abort);

    if (!historical) {
      final int amount = piastresFromPounds(parsed.amount);
      await shiftBalancePiastres(txn, source['id'] as int, -amount);
      await shiftBalancePiastres(txn, wallet['id'] as int, amount);
    }
    return InboxImportOutcome.saved;
  }

  /// الحساب اللي كلمة المستخدم بتشاور عليه، بشرط إنه موجود ومفتوح.
  ///
  /// الكلمة ما بتنشئش حساب: الحساب اللي اتشال أو ما كانش موجود بيرجع null،
  /// والحركة بتفضل من غير حساب وبتظهر في «معاملات من غير حساب».
  static Future<Map<String, Object?>?> _openAccountById(
      DatabaseExecutor db, int id) async {
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'accounts',
      where: 'id = ? AND closed_at IS NULL',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<InboxImportOutcome> _storeSms(
    String sender,
    String rawSms, {
    DateTime? receivedAt,
    bool? isHistoricalImport,
    bool simulator = false,
  }) async {
    final bool historical = isHistoricalImport ?? false;
    final db = await database;
    return db.transaction((txn) async {
      // الإعلان بيتقفل قبل أي حاجة: النص اللي فيه نسبة أو «بحد أقصى» أو كلمة
      // عرض هو عرض، حتى لو فيه رقم جنبه عملة. «خصم» لوحدها مش علامة عرض.
      if (classifyPromotional(rawSms) == PromoVerdict.promotional) {
        return InboxImportOutcome.rejected;
      }
      // وبعد كده قايمة الكلمات بتحكم. الرسالة اللي فيها كلمة «مش فلوس» ما
      // بتوصلش للمحلّل أصلاً: مفيش معاملة، ومفيش صف في المراجعة، ومفيش رصيد
      // بيتحرك. ده اللي بيمنع إشعار رصيد إنه ينزل الرصيد بـ٥٤ ألف.
      final List<KeywordEntry> keywords = await KeywordsStore(txn).entries();
      final KeywordVerdict keyword =
          decideByKeywords(rawSms, keywords, hasAmount: true);
      if (keyword.entry != null && !keyword.isMovement) {
        return InboxImportOutcome.rejected;
      }

      final parsed = EgyptSmsParser.parse(sender, rawSms);
      if (parsed == null) return InboxImportOutcome.rejected;

      // كلمة المستخدم بتقرر المعنى (مصروف ولا دخل)، إلا لو الرسالة تحويل بين
      // حساباته: التحويل الداخلي أقوى من أي كلمة، لأنه مش مصروف ولا دخل.
      final KeywordEntry? deciding = keyword.entry;
      String type = parsed.type;
      if (deciding != null &&
          !deciding.builtIn &&
          (keyword.meaning == KeywordMeaning.income ||
              keyword.meaning == KeywordMeaning.expense) &&
          !isOwnAccountTransferText(parsed.normalizedRawSms)) {
        type = keyword.meaning == KeywordMeaning.income ? 'credit' : 'debit';
      }
      // قاعدة المتجر بتغلب تصنيف المحلّل. الصف بيحمل مفتاح القاعدة عشان
      // الورقة تقدر تقول التصنيف جه منين.
      final String? ruleKey = ruleKeyFor(parsed.merchant);
      String category = parsed.category;
      String? appliedRule;
      if (ruleKey != null) {
        final List<Map<String, Object?>> rule = await txn.query(
          'merchant_rules',
          columns: <String>['category'],
          where: 'merchant_key = ?',
          whereArgs: <Object?>[ruleKey],
          limit: 1,
        );
        final String ruleCategory =
            rule.isEmpty ? '' : (rule.first['category'] ?? '').toString();
        if (ruleCategory.isNotEmpty) {
          category = ruleCategory;
          appliedRule = ruleKey;
        }
      }
      // receivedAt is the SMS event timestamp supplied by Android/inbox.
      // created_at records when this app actually imported the message.
      final arrivalTime = DateTime.now();
      // وقت وصول الرسالة من النظام هو الأصل. لما الصندوق ما يدّيش وقت،
      // بنستخدم الوقت اللي الرسالة نفسها كتبته بدل «دلوقتي» اللي بيحط
      // الرسالة القديمة في أول القايمة.
      final eventTime = receivedAt ?? parsed.eventAt ?? arrivalTime;
      final senderKey = sender.trim().toLowerCase();
      final namespace = simulator ? 'simulator|' : '';
      final dedupeKey = '$namespace$senderKey|${parsed.normalizedRawSms}|'
          '${eventTime.millisecondsSinceEpoch ~/ 60000}';
      final windowStart = eventTime.subtract(const Duration(seconds: 90)).toIso8601String();
      final windowEnd = eventTime.add(const Duration(seconds: 90)).toIso8601String();
      final sourceFilter = simulator ? 'IN' : 'NOT IN';
      // نفس السجل بالظبط (نفس المفتاح): إعادة قراءة، مش حركة تانية. مفيش
      // صف مراجعة هنا، وإلا كل إعادة محاولة لدفعة كانت هتزوّد القايمة.
      final sameRecord = await txn.query(
        'transactions',
        columns: ['id'],
        where: 'dedupe_key = ?',
        whereArgs: [dedupeKey],
        limit: 1,
      );
      if (sameRecord.isNotEmpty) return InboxImportOutcome.duplicate;
      // شبه مكررة: نفس المرسل والنص جوّه ±٩٠ ثانية بس مش نفس الدقيقة.
      // دي الحالة اللي بيقررها المستخدم: ممكن تكون حركة تانية، وممكن تكون
      // إشعار مكرر.
      final existing = await txn.queryPounds(
        'transactions',
        columns: ['id'],
        where: '(source_sender = ? AND raw_sms = ? AND received_at BETWEEN ? AND ? '
            'AND id $sourceFilter (SELECT transaction_id FROM simulator_transactions))',
        whereArgs: [senderKey, parsed.normalizedRawSms, windowStart, windowEnd],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        // مكررة محتملة: بتتحفظ وتتعرض للمستخدم بدل ما تتشال في صمت. مش
        // معاملة، فمش داخلة في أي مجموع ولا رصيد لحد ما يقرر — قراره هو
        // (١٧ ديسمبر): اتنين قهوة بنفس السعر حركتين، والإشعار المتكرر واحد.
        if (!simulator) {
          await _queuePossibleDuplicate(
            txn,
            senderKey: senderKey,
            rawSms: parsed.normalizedRawSms,
            eventTime: eventTime,
            dedupeKey: dedupeKey,
          );
        }
        return InboxImportOutcome.duplicate;
      }
      if (!simulator) {
        // Legacy rows have no sender identity. Only suppress a matching body
        // when its preserved creation time is near this SMS.
        final legacy = await txn.queryPounds(
          'transactions',
          columns: ['id'],
          where: 'raw_sms = ? AND source_sender IS NULL AND created_at BETWEEN ? AND ?',
          whereArgs: [parsed.normalizedRawSms, windowStart, windowEnd],
          limit: 1,
        );
        if (legacy.isNotEmpty) {
          await _queuePossibleDuplicate(
            txn,
            senderKey: senderKey,
            rawSms: parsed.normalizedRawSms,
            eventTime: eventTime,
            dedupeKey: dedupeKey,
          );
          return InboxImportOutcome.duplicate;
        }
      }

      // شحن المحفظة: لو المحفظة والحساب اللي خرجت منه الفلوس الاتنين عند
      // المستخدم، دي حركة واحدة بين حسابين — ناقص من المصدر وزايد في المحفظة،
      // ومش مصروف. ولو المحفظة مش متسجلة، الرسالة بتكمل زي ما هي: مصروف على
      // الكارت، وده قراره هو (١٥ ديسمبر).
      final WalletTopUp? topUp = parseWalletTopUp(parsed.normalizedRawSms);
      if (topUp != null) {
        final InboxImportOutcome? booked = await _bookWalletTopUp(
          txn,
          sender: sender,
          parsed: parsed,
          topUp: topUp,
          eventTime: eventTime,
          arrivalTime: arrivalTime,
          senderKey: senderKey,
          dedupeKey: dedupeKey,
          historical: historical,
        );
        if (booked != null) return booked;
      }

      // المطابقة بالبنك وآخر الأرقام أقوى من الكلمة: لو الرسالة بتطابق حساب
      // واحد، الكلمة ما تغيّرش الحساب. الكلمة بتحكم بس لما المطابقة ما تلاقيش
      // حاجة، ووقتها بتشاور على حساب موجود ومفتوح — الكلمة ما بتنشئش حساب،
      // والحساب المش موجود بيخلي الحركة من غير حساب، فبتظهر في «معاملات من
      // غير حساب».
      Map<String, Object?>? matchedAccount =
          _resolveSmsAccount(sender, parsed, await accountsWithTails(txn));
      // ذيل مطبوع من شبكة معروفة: مفيش ربط بالكلمة لو الذيل ما طابقش
      // حساب واحد بس. الحركة تفضل من غير حساب لحد اختيار المستخدم.
      if (matchedAccount == null &&
          deciding?.accountId != null &&
          !(parsed.last4Digits != null && isTailLinkingNetworkSender(sender))) {
        matchedAccount = await _openAccountById(txn, deciding!.accountId!);
      }

      final txId = await txn.insertPounds('transactions', {
        'account_id': matchedAccount?['id'],
        'keyword_word': deciding != null && !deciding.builtIn ? deciding.word : null,
        'title': parsed.merchant,
        'type': type,
        'amount': parsed.amount,
        'category': category,
        'category_rule': appliedRule,
        'raw_sms': parsed.normalizedRawSms,
        'account_tail': parsed.last4Digits,
        'counterparty': parsed.counterparty,
        'reference': parsed.reference,
        'source_sender': senderKey,
        'received_at': eventTime.toIso8601String(),
        'dedupe_key': dedupeKey,
        'created_at': arrivalTime.toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.abort);

      if (simulator) {
        await txn.insert('simulator_transactions', {
          'transaction_id': txId,
          'ever_linked': matchedAccount == null ? 0 : 1,
        });
      }

      // خصم اشتراك مثبّت: بيتربط بالاشتراك جوّا نفس المعاملة اللي اتسجل فيها،
      // ومابيتمسحش ولا بيتمدّد تاريخه لو مفيش تطابق. الحاجة اللي بتتغيّر هي
      // تاريخ الخصم الجاي بس، وبيتقدّم للأمام.
      await _linkSubscriptionCharge(txn, txId, <String, dynamic>{
        'id': txId,
        'title': parsed.merchant,
        'type': type,
        'amount': parsed.amount,
        'received_at': eventTime.toIso8601String(),
        'raw_sms': parsed.normalizedRawSms,
      });

      // Only the explicit historical inbox-sync path skips balance mutation.
      // A delayed live SMS must still be applied; event age alone cannot tell
      // whether its effect is already reflected in the current balance.
      if (matchedAccount != null && !historical) {
        final accountId = matchedAccount['id'] as int;
        final int current = rowPoundsToPiastres(matchedAccount['balance']);
        final int amount = piastresFromPounds(parsed.amount);
        final int? smsBalance = nullablePiastresFromPounds(parsed.newBalance);
        final isCreditCard = matchedAccount['account_type'] == 'credit_card';
        int? updated = current + (type == 'credit' ? amount : -amount);
        if (isCreditCard) {
          // رصيد الكارت هو اللي عليه (مديونية)، مش المتاح. الرسالة اللي
          // بتقول «المتاح» مابقتش تتكتب في الرصيد زي ما هي.
          final int? available = nullablePiastresFromPounds(parsed.newAvailableCredit);
          final int? limit = nullablePiastresFromPounds(matchedAccount['credit_limit'] as num?);
          // كارت لسه بمعنى 1.7.1: رصيده «حد متاح» ومافيش حد مسجّل، فالرسالة
          // بنفس المعنى القديم — المتاح بيتكتب زي ما هو، والشراء بيقلله
          // والسداد بيزيده. أول ما الحد يتسجل بيتحول لمديونية.
          final bool legacy =
              ((matchedAccount['legacy_available'] as num?)?.toInt() ?? 0) == 1;
          if (legacy) {
            updated = available != null && available >= 0
                ? available
                : current +
                    (type == 'debit' ? -amount : amount);
          } else if (available != null && available >= 0 && limit != null && limit > 0) {
            // الحد والمتاح معلومين: المديونية = الحد − المتاح.
            updated = limit - available;
          } else if (available != null && available >= 0) {
            // المتاح معلوم والحد مش معلوم: مفيش رقم صح نكتبه، فمابنكتبش رقم
            // غلط. الرصيد بيفضل زي ما هو، والكارت بيتعلّم إنه محتاج حده
            // (credit_limit فاضل NULL) عشان يطلب الحد منه مرة واحدة.
            updated = null;
          } else {
            // من غير رقم متاح: الشراء بيزوّد المديونية، والسداد بيقلّلها.
            updated =
                current + (type == 'debit' ? amount : -amount);
          }
        } else if (matchedAccount['account_type'] == 'wallet' &&
            smsBalance != null && smsBalance >= 0) {
          // المحفظة بتقول رصيدها هي في نفس الرسالة («رصيدك الحالي في فودافون
          // كاش هو 1,499»)، وده مرجع مباشر مش استنتاج: بياخده زي ما هو، زي
          // لقطة رصيد البطاقة. شرط الاتفاق (±5) للبنوك بس، لأن رصيد البنك في
          // الرسالة ممكن يكون قديم لو الرسالة اتأخرت.
          updated = smsBalance;
        } else if (smsBalance != null && smsBalance >= 0) {
          // Accept the SMS balance only when it closely agrees with the
          // balance derived from this transaction. A broad amount-based
          // tolerance can silently import stale balances from old messages.
          final diff = (smsBalance - updated).abs();
          if (diff <= 500) updated = smsBalance;
        }
        if (updated != null) {
          await txn.update('accounts', {'balance': updated},
              where: 'id = ?', whereArgs: [accountId]);
        }
      }
      return txId > 0
          ? InboxImportOutcome.saved
          : InboxImportOutcome.rejected;
    });
  }

  Future<AccountSyncPreview> previewAccountSync() async {
    final db = await database;
    return db.transaction(_planAccountSync);
  }

  /// المزامنة بتبص على **كل** الرسايل المخزّنة كل مرة، مش على الجديدة بس.
  ///
  /// الصف اللي من غير حساب وماتعرضش له سبب بيتسجل في `skipped` عشان الشاشة
  /// تقول للمستخدم ليه، بدل ما تقول «مفيش معاملات جديدة» وهو شايف ٢٥ رسالة
  /// في «معاملات من غير حساب».
  Future<AccountSyncPreview> _planAccountSync(Transaction db) async {
    final accounts = await accountsWithTails(db, orderBy: 'id');
    final rows = await db.query('transactions',
        columns: [
          'id',
          'account_id',
          'source_sender',
          'raw_sms',
          'type',
          'amount',
          'manual_account_choice',
          'sync_balance_excluded'
        ],
        orderBy: 'id');
    final links = <int, int>{};
    final totals = <int, int>{};
    final deltas = <int, int>{};
    final counts = <int, int>{};
    final skipped = <AccountSyncSkip, int>{};
    // مفتاح المجموعة «البنك|آخر الأرقام» بعدد رسايلها، عشان الشاشة تقول
    // للمستخدم أي حساب ناقص مش بس كام رسالة اتخطت.
    final unmatchedByBank = <String, int>{};
    final unmatchedLabel = <String, List<String>>{};
    var linkedMessages = 0;
    for (final row in rows) {
      final effect = balanceEffectPiastres(row['type'] as String, row['amount'] as int);
      final existingId = row['account_id'] as int?;
      if (existingId != null) {
        linkedMessages++;
        totals.update(existingId, (value) => value + effect,
            ifAbsent: () => effect);
        continue;
      }
      if (row['manual_account_choice'] == 1 ||
          row['sync_balance_excluded'] == 1) {
        skipped.update(AccountSyncSkip.byHand, (value) => value + 1,
            ifAbsent: () => 1);
        continue;
      }
      final sender = (row['source_sender'] as String?)?.trim() ?? '';
      if (sender.isEmpty) {
        skipped.update(AccountSyncSkip.unreadable, (value) => value + 1,
            ifAbsent: () => 1);
        continue;
      }
      final parsed = EgyptSmsParser.parse(sender, row['raw_sms'] as String);
      if (parsed == null) {
        skipped.update(AccountSyncSkip.unreadable, (value) => value + 1,
            ifAbsent: () => 1);
        continue;
      }
      // قايمة المطابقات كلها، مش `_resolveSmsAccount`: الفرق بين «مفيش حساب»
      // و«أكتر من حساب» هو اللي بيتقال للمستخدم.
      final matches = _matchingAccounts(sender, parsed, accounts);
      if (matches.isEmpty) {
        skipped.update(AccountSyncSkip.noAccount, (value) => value + 1,
            ifAbsent: () => 1);
        final String bank = _syncBankLabel(sender);
        final String tail = parsed.last4Digits == null
            ? ''
            : normalizeAccountTail(parsed.last4Digits!);
        final String key = '$bank|$tail';
        unmatchedLabel[key] = <String>[bank, tail];
        unmatchedByBank.update(key, (value) => value + 1, ifAbsent: () => 1);
        continue;
      }
      if (matches.length > 1) {
        skipped.update(AccountSyncSkip.ambiguous, (value) => value + 1,
            ifAbsent: () => 1);
        continue;
      }
      final id = matches.single['id'] as int;
      links[row['id'] as int] = id;
      totals.update(id, (value) => value + effect, ifAbsent: () => effect);
      counts.update(id, (value) => value + 1, ifAbsent: () => 1);
      deltas.update(id, (value) => value + effect, ifAbsent: () => effect);
    }
    final unmatched = <AccountSyncUnmatched>[
      for (final entry in unmatchedByBank.entries)
        AccountSyncUnmatched(
          bank: unmatchedLabel[entry.key]!.first,
          tail: unmatchedLabel[entry.key]!.last,
          count: entry.value,
        ),
    ]..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : a.bank.compareTo(b.bank);
      });
    return AccountSyncPreview(
      links: links,
      storedMessages: rows.length,
      linkedMessages: linkedMessages,
      skipped: skipped,
      unmatched: unmatched,
      accounts: [
        for (final account in accounts)
          if (account['closed_at'] == null)
            AccountSyncAccount(
              id: account['id'] as int,
              name: account['bank_name'] as String,
              last4: account['last4'] as String,
              tails: account['tails'] is List
                  ? (account['tails']! as List)
                      .map((Object? t) => '$t')
                      .toList()
                  : <String>['${account['last4']}'],
              isCreditCard: account['account_type'] == 'credit_card',
              balance: (account['balance'] as num).toDouble(),
              delta: poundsFromPiastres(deltas[account['id']] ?? 0),
              transactionNet: poundsFromPiastres(totals[account['id']] ?? 0),
              links: counts[account['id']] ?? 0,
            ),
      ],
    );
  }

  /// Returns null if the confirmation is stale. Checking and writing use the
  /// same SQLite transaction so an import or a manual link can't race this.
  Future<AccountSyncReceipt?> applyAccountSync(
      AccountSyncPreview preview, AccountSyncMode mode) async {
    final db = await database;
    return db.transaction((txn) async {
      final current = await _planAccountSync(txn);
      if (current.links.isEmpty ||
          !mapEquals(preview.links, current.links) ||
          jsonEncode(preview.accounts.map((a) => a.snapshot).toList()) !=
              jsonEncode(current.accounts.map((a) => a.snapshot).toList())) {
        return null;
      }
      final oldBalances = <int, double>{};
      for (final link in current.links.entries) {
        await txn.updatePounds(
            'transactions',
            {
              'account_id': link.value,
              if (mode == AccountSyncMode.linkOnly) 'sync_balance_excluded': 1,
            },
            where: 'id = ? AND account_id IS NULL',
            whereArgs: [link.key]);
      }
      if (mode == AccountSyncMode.linkAndAdjust) {
        for (final a in current.accounts.where((a) => a.delta != 0)) {
          oldBalances[a.id] = a.balance;
          await _shiftBalance(txn, a.id, a.delta);
        }
      }
      return AccountSyncReceipt(
        preview: current,
        accountStateAfter:
            await _accountSyncState(txn, current.links.values.toSet()),
        oldBalances: oldBalances,
      );
    });
  }

  Future<String> _accountSyncState(Transaction db, Set<int> ids) async {
    // Filter in memory rather than hitting SQLite's parameter limit.
    final accounts = (await db.queryPounds('accounts', orderBy: 'id'))
        .where((a) => ids.contains(a['id']))
        .toList();
    final rows = (await db.queryPounds('transactions', orderBy: 'id'))
        .where((row) => ids.contains(row['account_id']))
        .toList();
    return jsonEncode([accounts, rows]);
  }

  Future<bool> undoAccountSync(AccountSyncReceipt receipt) async {
    final db = await database;
    return db.transaction((txn) async {
      if (receipt.preview.links.isEmpty ||
          receipt.accountStateAfter !=
              await _accountSyncState(
                  txn, receipt.preview.links.values.toSet())) {
        return false;
      }
      for (final id in receipt.preview.links.keys) {
        await txn.updatePounds(
            'transactions',
            {
              'account_id': null,
              'sync_balance_excluded': 0,
            },
            where: 'id = ?',
            whereArgs: [id]);
      }
      for (final balance in receipt.oldBalances.entries) {
        await txn.updatePounds('accounts', {'balance': balance.value},
            where: 'id = ?', whereArgs: [balance.key]);
      }
      return true;
    });
  }

  Future<UnlinkedSnapshot> loadUnlinkedTransactions() async {
    final db = await database;
    return db.transaction((txn) async => UnlinkedSnapshot(
        await txn.queryPounds('transactions',
            where: 'account_id IS NULL',
            orderBy: 'COALESCE(received_at, created_at) DESC, id DESC'),
        await txn.queryPounds('accounts',
            where: 'closed_at IS NULL', orderBy: 'id')));
  }

  Future<TransactionRow?> _manualAssignmentRow(
      Transaction txn, String table, int id) async {
    final rows = await txn.queryPounds(table, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : rows.single;
  }

  Future<String> _manualAssignmentState(
          Transaction txn, List<TransactionRow> rows, int? accountId) async =>
      jsonEncode([
        if (accountId != null) await _accountSyncState(txn, {accountId}),
        for (final row in rows)
          await _manualAssignmentRow(txn, 'transactions', row['id'] as int),
      ]);

  /// All selected rows must still be exactly as shown, or nothing changes.
  Future<ManualAccountReceipt?> assignUnlinkedTransactions(
      List<TransactionRow> selected, TransactionRow? account) async {
    final rows = selected
        .where((row) => account != null || row['manual_account_choice'] != 1)
        .toList();
    final ids = rows.map((row) => row['id'] as int).toSet();
    if (ids.isEmpty || ids.length != rows.length) return null;
    final accountId = account?['id'] as int?;
    final db = await database;
    return db.transaction((txn) async {
      if (accountId != null) {
        final target = await _manualAssignmentRow(txn, 'accounts', accountId);
        if (target == null ||
            target['closed_at'] != null ||
            !mapEquals(target, account)) {
          return null;
        }
      }
      for (final row in rows) {
        final current =
            await _manualAssignmentRow(txn, 'transactions', row['id'] as int);
        if (current == null ||
            current['account_id'] != null ||
            !mapEquals(current, row)) {
          return null;
        }
      }
      for (final row in rows) {
        await _writeTransactionFieldsIn(txn, row['id'] as int, {
          'account_id': accountId,
          'manual_account_choice': 1,
          // This confirmation explicitly includes the balance adjustment.
          if (accountId != null) 'sync_balance_excluded': 0,
        });
      }
      return ManualAccountReceipt(List.unmodifiable(rows), account,
          await _manualAssignmentState(txn, rows, accountId));
    });
  }

  Future<bool> undoManualAssignment(ManualAccountReceipt receipt) async {
    final accountId = receipt.accountBefore?['id'] as int?;
    final db = await database;
    return db.transaction((txn) async {
      if (receipt.stateAfter !=
          await _manualAssignmentState(txn, receipt.rowsBefore, accountId)) {
        return false;
      }
      for (final row in receipt.rowsBefore) {
        await txn.updatePounds(
            'transactions',
            {
              'account_id': null,
              'manual_account_choice': row['manual_account_choice'],
              'sync_balance_excluded': row['sync_balance_excluded'],
            },
            where: 'id = ?',
            whereArgs: [row['id']]);
      }
      if (accountId != null) {
        await txn.updatePounds(
            'accounts', {'balance': receipt.accountBefore!['balance']},
            where: 'id = ?', whereArgs: [accountId]);
      }
      return true;
    });
  }

  Future<List<Map<String, dynamic>>> getAccounts() async {
    final db = await database;
    return await db.queryPounds('accounts');
  }

  /// الحسابات ومعاها كتاباتها. المطابقة بتحتاج كل الكتابات، مش `last4` بس،
  /// والحساب اللي مالهوش صفوف في الجدول بيتعامل بكتابته الأولى.
  static Future<List<Map<String, Object?>>> accountsWithTails(
    DatabaseExecutor db, {
    String? orderBy,
  }) async {
    final List<Map<String, Object?>> accounts =
        await db.queryPounds('accounts', orderBy: orderBy);
    final List<Map<String, Object?>> tails = await db.query('account_tails');
    final Map<int, List<String>> byAccount = <int, List<String>>{};
    for (final Map<String, Object?> row in tails) {
      final Object? id = row['account_id'];
      if (id is! int) continue;
      byAccount.putIfAbsent(id, () => <String>[]).add('${row['tail']}');
    }
    return <Map<String, Object?>>[
      for (final Map<String, Object?> account in accounts)
        <String, Object?>{
          ...account,
          'tails': byAccount[account['id']] ??
              <String>[normalizeLast4('${account['last4'] ?? ''}')],
        },
    ];
  }

  /// كتابة الحساب كلها في مكانها: القايمة القديمة بتتمسح والجديدة بتتكتب في
  /// نفس المعاملة، فمستحيل يبقى للحساب كتابة قديمة وكتابة جديدة في نفس الوقت.
  static Future<void> saveAccountTails(
    DatabaseExecutor db,
    int accountId,
    List<String> tails,
  ) async {
    final List<String> normalized = <String>[];
    for (final String raw in tails) {
      final String value = normalizeAccountTail(raw);
      if (value.isEmpty || normalized.contains(value)) continue;
      normalized.add(value);
    }
    if (normalized.isEmpty) return;
    await db.delete('account_tails',
        where: 'account_id = ?', whereArgs: <Object?>[accountId]);
    final String now = DateTime.now().toIso8601String();
    for (final String tail in normalized) {
      await db.insert(
        'account_tails',
        <String, Object?>{
          'account_id': accountId,
          'tail': tail,
          'created_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  /// حركات آخر ٦٠ يوم بس. «تقدر تصرف النهاردة» بيقرا منها صرفك المعتاد،
  /// ومش محتاج الجدول كله: حساب عمره سنتين معندوش سبب يتحمّل مع أول رسم.
  ///
  /// المقارنة على اليوم نفسه مش على النص الكامل: `received_at` جاي من صيغ
  /// رسايل مختلفة، والتاريخ لوحده هو اللي بيتقارن.
  Future<List<Map<String, dynamic>>> transactionsSince(DateTime from) async {
    final db = await database;
    final String day = '${from.year.toString().padLeft(4, '0')}-'
        '${from.month.toString().padLeft(2, '0')}-'
        '${from.day.toString().padLeft(2, '0')}';
    return db.queryPounds(
      'transactions',
      where: "strftime('%Y-%m-%d', COALESCE(received_at, created_at)) >= ?",
      whereArgs: <Object?>[day],
      orderBy: 'COALESCE(received_at, created_at) DESC, id DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getTransactions() async {
    final db = await database;
    // Historical imports may arrive after newer messages; show event chronology,
    // not insertion order. Legacy rows fall back to their preserved created_at.
    return await db.queryPounds(
      'transactions',
      orderBy: "COALESCE(received_at, created_at) DESC, id DESC",
    );
  }

  /// شرط الـWHERE المشترك بين صفحة القايمة وعدّها، عشان الاتنين ما يفترقوش.
  static (String, List<Object?>) _txWhere({
    required String type,
    required DateTime? month,
    required int? accountId,
    required bool unlinkedOnly,
    DateTime? from,
    DateTime? to,
  }) {
    final List<String> clauses = <String>[];
    final List<Object?> args = <Object?>[];
    if (unlinkedOnly) {
      clauses.add('account_id IS NULL');
    } else if (accountId != null) {
      clauses.add('account_id = ?');
      args.add(accountId);
    }
    if (type != 'all') {
      clauses.add('type = ?');
      args.add(type);
    }
    if (from != null && to != null) {
      // فترة حرة (كشف الحساب لما البداية تكون يوم المرتب): من [from] لـ[to]
      // من غير ما تحتويه. باقي الشاشات بتفضل على الشهر الميلادي.
      clauses.add('COALESCE(received_at, created_at) >= ?');
      args.add(from.toIso8601String());
      clauses.add('COALESCE(received_at, created_at) < ?');
      args.add(to.toIso8601String());
    } else if (month != null) {
      clauses.add("strftime('%Y-%m', COALESCE(received_at, created_at)) = ?");
      args.add('${month.year}-${month.month.toString().padLeft(2, '0')}');
    }
    return (clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}', args);
  }

  static String _txOrder(String sort) => switch (sort) {
        'oldest' => 'COALESCE(received_at, created_at) ASC, id ASC',
        'amount' =>
          'amount DESC, COALESCE(received_at, created_at) DESC, id DESC',
        _ => 'COALESCE(received_at, created_at) DESC, id DESC',
      };

  /// صفحة واحدة من المعاملات: التصفية والترتيب والحد في القاعدة نفسها.
  ///
  /// القايمة ما بتحمّلش الجدول كله: الصفحة الأولى بس هي اللي بتيجي عند الفتح،
  /// والباقي لما المستخدم ينزل.
  Future<List<Map<String, dynamic>>> transactionsPage({
    String type = 'all',
    DateTime? month,
    int? accountId,
    bool unlinkedOnly = false,
    String sort = 'newest',
    DateTime? from,
    DateTime? to,
    required int limit,
    required int offset,
  }) async {
    final db = await database;
    final (String where, List<Object?> args) = _txWhere(
        type: type,
        month: month,
        accountId: accountId,
        unlinkedOnly: unlinkedOnly,
        from: from,
        to: to);
    return db.rawQueryPounds(
      'SELECT * FROM transactions $where ORDER BY ${_txOrder(sort)} '
      'LIMIT ? OFFSET ?',
      const {'amount'},
      <Object?>[...args, limit, offset],
    );
  }

  /// عدد الصفوف اللي بتطابق نفس التصفية — اللي بيقرر «فيه صفحات تانية ولا لأ».
  Future<int> transactionsCount({
    String type = 'all',
    DateTime? month,
    int? accountId,
    bool unlinkedOnly = false,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await database;
    final (String where, List<Object?> args) = _txWhere(
        type: type,
        month: month,
        accountId: accountId,
        unlinkedOnly: unlinkedOnly,
        from: from,
        to: to);
    final List<Map<String, Object?>> rows =
        await db.rawQuery('SELECT COUNT(*) AS c FROM transactions $where', args);
    return (rows.first['c'] as int?) ?? 0;
  }

  /// شروط البحث في شاشة «كل العمليات»: نص حر واحد بيدوّر في المتجر والفئة
  /// والمبلغ، وكمان النوع والشهر والفواتير والحساب.
  ///
  /// كله في القاعدة، مش فوق الصفحة المحمّلة: البحث والتصفية فوق الصفحة بيبقوا
  /// كذبة أول ما المستخدم ينزل صفحة تانية.
  static (String, List<Object?>) _txSearchWhere({
    String query = '',
    String type = 'all',
    DateTime? month,
    bool billsOnly = false,
    bool unlinkedOnly = false,
    int? accountId,
  }) {
    final List<String> clauses = <String>[];
    final List<Object?> args = <Object?>[];
    final String q = normalizeDigits(query).trim();
    if (q.isNotEmpty) {
      // المتجر: العنوان المحفوظ، والطرف التاني لما يكون اتقرا من الرسالة.
      final List<String> parts = <String>['title LIKE ?', 'counterparty LIKE ?'];
      args.add('%$q%');
      args.add('%$q%');
      // الفئة مخزّنة بمعرّفها الإنجليزي، والبحث بيبقى بالاسم العربي أو
      // الإنجليزي زي ما هو مكتوب في شاشة التصنيفات.
      final String needle = q.toLowerCase();
      final List<String> catIds = <String>[
        for (final AppCategory c in <AppCategory>[
          ...kCategories,
          ...kCustomCategories,
        ])
          if (c.nameAr.contains(q) || c.nameEn.toLowerCase().contains(needle))
            c.id,
      ];
      if (catIds.isNotEmpty) {
        parts.add(
            'category IN (${List<String>.filled(catIds.length, '?').join(', ')})');
        args.addAll(catIds);
      }
      // المبلغ: الرقم اللي المستخدم كتبه بيتقارن بالمبلغ منسّق بخانتين، فـ
      // «24667» و«24,667» و«24667.00» كلهم بيلاقوا نفس الصف.
      final String numeric = q.replaceAll(',', '').replaceAll(' ', '');
      if (RegExp(r'^\d+(\.\d+)?$').hasMatch(numeric)) {
        parts.add("printf('%.2f', amount / 100.0) LIKE ?");
        args.add('%$numeric%');
      }
      clauses.add('(${parts.join(' OR ')})');
    }
    if (type != 'all') {
      clauses.add('type = ?');
      args.add(type);
    }
    if (billsOnly) {
      // «فواتير» = الفواتير وملحقاتها زي ما هي في شاشة التصنيفات.
      clauses.add("category IN ('bills', 'utilities', 'rent', "
          "'internet_mobile', 'subscriptions')");
    }
    if (unlinkedOnly) {
      clauses.add('account_id IS NULL');
    } else if (accountId != null) {
      clauses.add('account_id = ?');
      args.add(accountId);
    }
    if (month != null) {
      clauses.add("strftime('%Y-%m', COALESCE(received_at, created_at)) = ?");
      args.add('${month.year}-${month.month.toString().padLeft(2, '0')}');
    }
    return (clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}', args);
  }

  /// صفحة من نتيجة البحث. الشاشة بتقرا ٥٠ صف في المرة.
  Future<List<Map<String, dynamic>>> transactionsSearch({
    String query = '',
    String type = 'all',
    DateTime? month,
    bool billsOnly = false,
    bool unlinkedOnly = false,
    int? accountId,
    String sort = 'newest',
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await database;
    final (String where, List<Object?> args) = _txSearchWhere(
      query: query,
      type: type,
      month: month,
      billsOnly: billsOnly,
      unlinkedOnly: unlinkedOnly,
      accountId: accountId,
    );
    return db.rawQueryPounds(
      'SELECT * FROM transactions $where ORDER BY ${_txOrder(sort)} '
      'LIMIT ? OFFSET ?',
      const {'amount'},
      <Object?>[...args, limit, offset],
    );
  }

  /// عدد اللي البحث بيطابقه — هو اللي بيقول «فيه صفحات تانية ولا لأ».
  Future<int> transactionsSearchCount({
    String query = '',
    String type = 'all',
    DateTime? month,
    bool billsOnly = false,
    bool unlinkedOnly = false,
    int? accountId,
  }) async {
    final db = await database;
    final (String where, List<Object?> args) = _txSearchWhere(
      query: query,
      type: type,
      month: month,
      billsOnly: billsOnly,
      unlinkedOnly: unlinkedOnly,
      accountId: accountId,
    );
    final List<Map<String, Object?>> rows =
        await db.rawQuery('SELECT COUNT(*) AS c FROM transactions $where', args);
    return (rows.first['c'] as int?) ?? 0;
  }

  /// إجماليات اللي البحث بيطابقه: بتتحسب في القاعدة على كل الصفوف المطابقة،
  /// مش على الصفحة المحمّلة — الرقم اللي فوق القايمة مايتغيّرش لما المستخدم
  /// ينزل صفحة تانية.
  Future<Map<String, double>> transactionsSearchTotals({
    String query = '',
    String type = 'all',
    DateTime? month,
    bool billsOnly = false,
    bool unlinkedOnly = false,
    int? accountId,
  }) async {
    final db = await database;
    final (String where, List<Object?> args) = _txSearchWhere(
      query: query,
      type: type,
      month: month,
      billsOnly: billsOnly,
      unlinkedOnly: unlinkedOnly,
      accountId: accountId,
    );
    final List<Map<String, Object?>> rows = await db.rawQueryPounds(
        "SELECT "
        "COALESCE(SUM(CASE WHEN type = 'debit' THEN amount ELSE 0 END), 0) AS debit, "
        "COALESCE(SUM(CASE WHEN type = 'credit' THEN amount ELSE 0 END), 0) AS credit, "
        "COALESCE(SUM(CASE WHEN type = 'transfer' THEN amount ELSE 0 END), 0) AS transfer "
        "FROM transactions $where",
        const {'debit', 'credit', 'transfer'},
        args);
    final Map<String, Object?> row = rows.first;
    return <String, double>{
      'debit': (row['debit'] as num?)?.toDouble() ?? 0,
      'credit': (row['credit'] as num?)?.toDouble() ?? 0,
      'transfer': (row['transfer'] as num?)?.toDouble() ?? 0,
    };
  }

  /// دخل ومصروف المعاملات المربوطة بحساب — أرقام شرائح الرئيسية.
  ///
  /// من القاعدة مش من الصفحة: الشرائح لازم تفضل صح مهما كانت الصفحة اللي
  /// المستخدم واقف عليها.
  Future<Map<String, double>> linkedTotals() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQueryPounds(
        "SELECT COALESCE(SUM(CASE WHEN type = 'credit' THEN amount ELSE 0 END), 0) AS income, "
        "COALESCE(SUM(CASE WHEN type = 'debit' THEN amount ELSE 0 END), 0) AS expense "
        "FROM transactions WHERE account_id IS NOT NULL",
        const {'income', 'expense'});
    final Map<String, Object?> row = rows.first;
    return <String, double>{
      'income': (row['income'] as num?)?.toDouble() ?? 0,
      'expense': (row['expense'] as num?)?.toDouble() ?? 0,
    };
  }

  /// الشهور اللي فيها معاملات، الأحدث الأول.
  Future<List<DateTime>> transactionMonths() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
        "SELECT DISTINCT strftime('%Y-%m', COALESCE(received_at, created_at)) AS m "
        "FROM transactions WHERE m IS NOT NULL AND m >= '2000-01' ORDER BY m DESC");
    final List<DateTime> out = <DateTime>[];
    for (final Map<String, Object?> row in rows) {
      final List<String> parts = (row['m'] ?? '').toString().split('-');
      if (parts.length != 2) continue;
      final int? year = int.tryParse(parts[0]);
      final int? month = int.tryParse(parts[1]);
      if (year == null || month == null) continue;
      out.add(DateTime(year, month));
    }
    return out;
  }

  /// عدد المعاملات اللي من غير حساب — صف الإعدادات.
  Future<int> unlinkedTransactionsCount() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM transactions WHERE account_id IS NULL');
    return (rows.first['c'] as int?) ?? 0;
  }

  /// صفوف كافية لقياس زمن أول شاشة (اختبار بس): صفوف حقيقية الشكل من غير
  /// تحليل رسايل، عشان القياس يقيس الشاشة مش المحلّل.
  @visibleForTesting
  Future<void> seedTransactionsForMeasurement(int count) async {
    final db = await database;
    final DateTime base = DateTime(2026, 12, 12, 20, 0);
    await db.transaction((Transaction txn) async {
      for (var i = 0; i < count; i++) {
        final DateTime at = base.subtract(Duration(minutes: i * 7));
        await txn.insertPounds('transactions', <String, Object?>{
          'account_id': null,
          'title': 'متجر ${i % 40}',
          'type': i % 5 == 0 ? 'credit' : 'debit',
          'amount': 50.0 + (i % 900),
          'category': i % 3 == 0 ? 'food' : 'other',
          'raw_sms': 'رسالة تجريبية رقم $i',
          'source_sender': 'cib',
          'received_at': at.toIso8601String(),
          'dedupe_key': 'measure-$i',
          'created_at': at.toIso8601String(),
        });
      }
    });
  }

  /// إعادة قراءة الرسايل المحفوظة بالبارسر الحالي.
  ///
  /// الرسالة الخام محفوظة مع كل صف، فإعادة القراءة مش محتاجة الصندوق ولا
  /// الإنترنت. اللي بيتغيّر هو اللي البارسر بقى يقراه أحسن: النوع، التصنيف،
  /// آخر الأرقام، الطرف التاني، المرجع، والعنوان لما يكون عنوان عملية (مش اسم
  /// تاجر كتبته الرسالة). المبلغ مابيتغيّرش عن قصد: تغييره من غير تحريك رصيد
  /// بيسيب الحساب غلط.
  ///
  /// مفيش صف بيتزاد ومفيش صف بيتمسح، والرصيد مابيتحركش. الشغل بيوصف نفسه قبل
  /// ما يتنفّذ، فالمستخدم بيشوف العدد الأول، والتشغيل التاني بيلاقي صفر تغيير.
  Future<ReparsePlan> planReparseAll() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.queryPounds('transactions',
        orderBy: 'id');
    final Map<String, String> rules = <String, String>{};
    for (final Map<String, Object?> rule in await db.query('merchant_rules',
        columns: <String>['merchant_key', 'category'])) {
      rules['${rule['merchant_key']}'] = '${rule['category']}';
    }
    final List<ReparseChange> changes = <ReparseChange>[];
    for (final Map<String, Object?> row in rows) {
      final Map<String, Object?>? fields = _reparseFields(row, rules);
      if (fields != null && fields.isNotEmpty) {
        changes.add(ReparseChange(id: row['id'] as int, fields: fields));
      }
    }
    return ReparsePlan(total: rows.length, changes: changes);
  }

  /// الحقول اللي إعادة القراءة هتغيّرها في الصف، أو null لو مفيش تغيير.
  static Map<String, Object?>? _reparseFields(
    Map<String, Object?> row,
    Map<String, String> rules,
  ) {
    final ParsedSmsResult? parsed = EgyptSmsParser.parse(
      '${row['source_sender'] ?? ''}',
      '${row['raw_sms'] ?? ''}',
    );
    if (parsed == null) return null;
    final Map<String, Object?> out = <String, Object?>{};
    void put(String column, Object? current, Object? next) {
      final String now = current == null ? '' : '$current';
      final String then = next == null ? '' : '$next';
      if (now != then) out[column] = next;
    }

    put('type', row['type'], parsed.type);
    // القاعدة اللي المستخدم علّمها بتغلب تصنيف البارسر، زي الاستيراد بالظبط.
    final String? ruleCategory =
        rules[ruleKeyFor(parsed.merchant) ?? ''] ?? rules['${row['category_rule']}'];
    put('category', row['category'],
        ruleCategory != null && ruleCategory.isNotEmpty ? ruleCategory : parsed.category);
    // العنوان بيتغيّر بس لما يكون عنوان عملية ولّدناه إحنا. اسم تاجر كتبته
    // الرسالة بيفضل زي ما هو.
    if (isOperationTitle('${row['title'] ?? ''}')) {
      put('title', row['title'], parsed.merchant);
    }
    put('account_tail', row['account_tail'], parsed.last4Digits);
    put('counterparty', row['counterparty'], parsed.counterparty);
    put('reference', row['reference'], parsed.reference);
    return out;
  }

  /// بتنفّذ اللي [planReparseAll] وصفه. بترجّع عدد الصفوف اللي اتغيّرت.
  Future<int> reparseAllMessages() async {
    final ReparsePlan plan = await planReparseAll();
    if (plan.changes.isEmpty) return 0;
    final db = await database;
    await db.transaction((Transaction txn) async {
      for (final ReparseChange change in plan.changes) {
        await txn.updatePounds('transactions', change.fields,
            where: 'id = ?', whereArgs: <Object?>[change.id]);
      }
    });
    return plan.changes.length;
  }

  /// كل رسالة محفوظة، جاهزة للتصدير: النص زي ما وصل، والمرسل، والوقت،
  /// والنتيجة اللي المحلّل بيطلعها دلوقتي، وعلامة إن الصف ده من المحاكاة.
  ///
  /// الرسايل اللي المحلّل رفضها ولسه في قايمة المراجعة بتخرج كمان: دي غالباً
  /// أهم اللي في الملف، لأنها اللي بتقول إيه اللي التطبيق مش فاهمه.
  Future<List<RawMessage>> rawMessagesForExport() async {
    final db = await database;
    final List<Map<String, Object?>> txRows = await db.rawQueryPounds(
      'SELECT t.id, t.source_sender, t.raw_sms, t.received_at, t.created_at, '
      't.title, t.type, t.amount, t.category, t.account_tail, t.counterparty, '
      't.reference, t.category_rule, '
      'CASE WHEN s.transaction_id IS NULL THEN 0 ELSE 1 END AS simulated '
      'FROM transactions t '
      'LEFT JOIN simulator_transactions s ON s.transaction_id = t.id '
      'ORDER BY t.id',
      const {'amount'},
    );
    final List<Map<String, Object?>> reviewRows =
        await db.query('sms_review_queue', orderBy: 'id');
    final List<RawMessage> out = <RawMessage>[];
    for (final Map<String, Object?> row in txRows) {
      out.add(RawMessage(
        kind: 'transaction',
        id: row['id'] as int,
        simulated: (row['simulated'] as int? ?? 0) == 1,
        sender: (row['source_sender'] ?? '').toString(),
        receivedAt: row['received_at']?.toString(),
        recordedAt: row['created_at']?.toString(),
        raw: (row['raw_sms'] ?? '').toString(),
        parsed: <String, Object?>{
          'title': row['title'],
          'type': row['type'],
          'amount': row['amount'],
          'category': row['category'],
          'account_last4': row['account_tail'],
          'counterparty': row['counterparty'],
          'reference': row['reference'],
          'category_rule': row['category_rule'],
        },
      ));
    }
    for (final Map<String, Object?> row in reviewRows) {
      out.add(RawMessage(
        kind: 'review_queue',
        id: row['id'] as int,
        simulated: false,
        sender: (row['sender'] ?? '').toString(),
        receivedAt: row['received_at']?.toString(),
        raw: (row['body'] ?? '').toString(),
        status: (row['status'] ?? 'pending').toString(),
      ));
    }
    return out;
  }

  /// ميزانيات الشهر المحفوظة.
  Future<List<budget_rules.BudgetLimit>> getCategoryBudgets() async {
    final db = await database;
    final List<Map<String, Object?>> rows =
        await db.queryPounds('category_budgets', orderBy: 'category_id');
    return <budget_rules.BudgetLimit>[
      for (final Map<String, Object?> row in rows)
        budget_rules.BudgetLimit(
          categoryId: '${row['category_id']}',
          monthlyLimit: (row['monthly_limit'] as num?)?.toDouble() ?? 0,
        ),
    ];
  }

  /// بيحفظ ميزانية تصنيف. حد صفر أو أقل معناه «شيل الميزانية».
  Future<void> setCategoryBudget(String categoryId, double monthlyLimit) async {
    final db = await database;
    if (monthlyLimit <= 0) {
      await db.delete('category_budgets',
          where: 'category_id = ?', whereArgs: <Object?>[categoryId]);
      return;
    }
    await db.insertPounds(
      'category_budgets',
      <String, Object?>{
        'category_id': categoryId,
        'monthly_limit': monthlyLimit,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// كل خطط الأقساط، النشطة والخلّصان. الشاشة اللي بتعرض النشطة بس هي اللي
  /// بتفلتر، عشان اللي بيحصل للخلّصان لسه مفتوح في المواصفة (٨.٣).
  /// حد البطاقة ويوم الكشف ويوم السداد زي ما المستخدم كتبهم بنفسه.
  /// null معناها «لسه مش متسجل»، مش صفر.
  Future<({double? creditLimit, int? statementDay, int? dueDay})> cardSettings(
      int accountId) async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'accounts',
      columns: <String>['credit_limit', 'statement_day', 'due_day'],
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return (creditLimit: null, statementDay: null, dueDay: null);
    }
    final Map<String, Object?> row = rows.first;
    return (
      creditLimit: (row['credit_limit'] as num?)?.toDouble(),
      statementDay: (row['statement_day'] as num?)?.toInt(),
      dueDay: (row['due_day'] as num?)?.toInt(),
    );
  }

  /// بيكتب التلاتة. اللي بيوصل null بيتكتب null — يعني «امسحها»، مش صفر.
  Future<void> saveCardSettings(
    int accountId, {
    double? creditLimit,
    int? statementDay,
    int? dueDay,
  }) async {
    final db = await database;
    await db.update(
      'accounts',
      <String, Object?>{
        'credit_limit': creditLimit,
        'statement_day': statementDay,
        'due_day': dueDay,
      },
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
    );
  }

  Future<List<InstalmentPlan>> getInstalmentPlans() async {
    final db = await database;
    final List<Map<String, Object?>> rows =
        await db.queryPounds('instalment_plans', orderBy: 'id');
    return <InstalmentPlan>[
      for (final Map<String, Object?> row in rows)
        InstalmentPlan(
          id: row['id'] as int,
          providerName: '${row['provider_name']}',
          providerMark: '${row['provider_mark']}',
          monthlyAmount: (row['monthly_amount'] as num?)?.toDouble() ?? 0,
          instalmentCount: (row['instalment_count'] as num?)?.toInt() ?? 0,
          paidCount: (row['paid_count'] as num?)?.toInt() ?? 0,
          startDate: DateTime.tryParse('${row['start_date']}') ??
              DateTime.now(),
          status: '${row['status']}' == 'finished'
              ? PlanStatus.finished
              : PlanStatus.active,
          purchasePrice: (row['purchase_price'] as num?)?.toDouble(),
          downPayment: (row['down_payment'] as num?)?.toDouble(),
          financedAmount: (row['financed_amount'] as num?)?.toDouble(),
          ratePercent: (row['rate_percent'] as num?)?.toDouble(),
          categoryId: row['category_id']?.toString(),
          reminderEnabled: (row['reminder_enabled'] as num?)?.toInt() != 0,
          reminderDaysBefore:
              (row['reminder_days_before'] as num?)?.toInt() ?? 2,
          colorIndex: (row['color_index'] as num?)?.toInt() ?? 0,
        ),
    ];
  }

  /// بتضيف خطة. مفيش أي معاملة بتتكتب هنا: الخطة التزام، مش مصروف — والمصروف
  /// بيتسجل لما الدفعة تتسجل.
  Future<int> addInstalmentPlan({
    required String providerName,
    required String providerMark,
    required double monthlyAmount,
    required int instalmentCount,
    required DateTime startDate,
    double? purchasePrice,
    double? downPayment,
    String? categoryId,
    double? financedAmount,
    double? ratePercent,
    int colorIndex = 0,
  }) async {
    final db = await database;
    return db.insertPounds('instalment_plans', <String, Object?>{
      'provider_name': providerName,
      'provider_mark': providerMark,
      'monthly_amount': monthlyAmount,
      'instalment_count': instalmentCount,
      'paid_count': 0,
      'start_date': startDate.toIso8601String(),
      'status': 'active',
      'purchase_price': purchasePrice,
      'down_payment': downPayment,
      'financed_amount': financedAmount,
      'rate_percent': ratePercent,
      'category_id': categoryId,
      'reminder_enabled': 1,
      'reminder_days_before': 2,
      'color_index': colorIndex,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// دفعات خطة واحدة، الأحدث الأول.
  Future<List<Map<String, Object?>>> instalmentPayments(int planId) async {
    final db = await database;
    return db.queryPounds('instalment_payments',
        where: 'plan_id = ?',
        whereArgs: <Object?>[planId],
        orderBy: 'instalment_index DESC');
  }

  /// بتسجل الدفعة الجاية للخطة: صف في سجل الدفعات وزيادة العدّاد، في نفس
  /// المعاملة. مفيش تعديل على أي معاملة في السجل، ومفيش رصيد بيتحرك من هنا.
  ///
  /// آخر قسط بيسيب الخطة زي ما هي: اللي بيحصل بعد آخر قسط مفتوح في المواصفة
  /// (٨.٣)، فالكود مش بيغيّر الحالة من نفسه.
  Future<bool> recordInstalmentPayment(int planId,
      {DateTime? paidAt, double? amount}) async {
    final db = await database;
    bool recorded = false;
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.queryPounds('instalment_plans',
          where: 'id = ?', whereArgs: <Object?>[planId], limit: 1);
      if (rows.isEmpty) return;
      final Map<String, Object?> row = rows.first;
      final int count = (row['instalment_count'] as num?)?.toInt() ?? 0;
      final int paid = (row['paid_count'] as num?)?.toInt() ?? 0;
      if (count <= 0 || paid >= count) return;
      final double monthly =
          (row['monthly_amount'] as num?)?.toDouble() ?? 0;
      await txn.insertPounds('instalment_payments', <String, Object?>{
        'plan_id': planId,
        'instalment_index': paid + 1,
        'paid_at': (paidAt ?? DateTime.now()).toIso8601String(),
        'amount': amount ?? monthly,
      });
      await txn.updatePounds('instalment_plans', <String, Object?>{'paid_count': paid + 1},
          where: 'id = ?', whereArgs: <Object?>[planId]);
      recorded = true;
    });
    return recorded;
  }

  /// تذكير الخطة: تشغيل/إيقاف. الوقت نفسه لسه مفتوح (٨.١٣)، فبيتخزن الطلب بس.
  Future<void> setPlanReminder(int planId, bool enabled) async {
    final db = await database;
    await db.updatePounds('instalment_plans', <String, Object?>{'reminder_enabled': enabled ? 1 : 0},
        where: 'id = ?', whereArgs: <Object?>[planId]);
  }

  /// تشغيل/إيقاف اشتراك مثبت. الاشتراك الموقوف بيفضل في القايمة ومابيتحسبش
  /// في الإجمالي، زي ما الشاشة ٢ بتعرض.
  Future<void> setSubscriptionEnabled(int id, bool enabled) async {
    final db = await database;
    await db.updatePounds('subscriptions', <String, Object?>{'enabled': enabled ? 1 : 0},
        where: 'id = ?', whereArgs: <Object?>[id]);
  }

  /// مفاتيح المتاجر اللي المستخدم قال عليها «مش اشتراك».
  Future<Set<String>> dismissedSubscriptions() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db
        .query('subscription_dismissals', columns: <String>['merchant_key']);
    return <String>{for (final Map<String, Object?> row in rows) '${row['merchant_key']}'};
  }

  /// الاشتراكات اللي المستخدم ثبّتها.
  Future<List<Map<String, dynamic>>> savedSubscriptions() async {
    final db = await database;
    return db.queryPounds('subscriptions', orderBy: 'next_due_at');
  }

  /// تثبيت اقتراح: بيكتب الاشتراك، وبيضيف عليه الخصومات اللي في السجل اللي
  /// بتخصه، ومابيلمسش أي معاملة.
  ///
  /// التحديث على الصف الموجود مش `REPLACE`: الـREPLACE بيمسح الصف ويعيد
  /// كتابته برقم جديد، وده كان هيقطع ربط الخصومات اللي اتسجلت قبل كده.
  Future<void> saveSubscription(SubscriptionSuggestion suggestion) async {
    final db = await database;
    final int subscriptionId = await db.transaction<int>((txn) async {
      final List<Map<String, Object?>> existing = await txn.queryPounds('subscriptions',
          columns: <String>['id', 'next_due_at'],
          where: 'merchant_key = ?',
          whereArgs: <Object?>[suggestion.merchantKey],
          limit: 1);
      final Map<String, Object?> values = <String, Object?>{
        'label': suggestion.label,
        'amount': suggestion.amount,
        'cadence_days':
            suggestion.nextExpectedAt.difference(suggestion.lastChargedAt).inDays,
      };
      // التاريخ بيتقدّم للأمام بس: إعادة تثبيت اشتراك قد اقتراحه ما بترجّعش
      // تاريخه لورا.
      final DateTime? stored = existing.isEmpty
          ? null
          : DateTime.tryParse('${existing.first['next_due_at'] ?? ''}');
      if (stored == null || suggestion.nextExpectedAt.isAfter(stored)) {
        values['next_due_at'] = suggestion.nextExpectedAt.toIso8601String();
      }
      if (existing.isNotEmpty) {
        final int id = (existing.first['id'] as num).toInt();
        await txn.updatePounds('subscriptions', values,
            where: 'id = ?', whereArgs: <Object?>[id]);
        return id;
      }
      return txn.insertPounds('subscriptions', <String, Object?>{
        ...values,
        'merchant_key': suggestion.merchantKey,
        'created_at': DateTime.now().toIso8601String(),
      });
    });
    await _linkExistingCharges(subscriptionId);
  }

  /// بيربط خصم واحد باشتراك، وبيرجّع رقم صف الخصم.
  ///
  /// `null` معناها مفيش تطابق، أو الخصم مربوط قبل كده (القيد الفريد رفض الصف).
  Future<int?> _linkSubscriptionCharge(
    Transaction txn,
    int transactionId,
    Map<String, dynamic> transaction,
  ) async {
    final List<Map<String, Object?>> rows = await txn.queryPounds('subscriptions');
    final SubscriptionChargeMatch? match = matchChargeToSubscription(
      transaction,
      <Map<String, dynamic>>[
        for (final Map<String, Object?> row in rows) Map<String, dynamic>.from(row),
      ],
    );
    if (match == null) return null;
    return _recordSubscriptionCharge(txn, transactionId, transaction, match);
  }

  /// بيكتب صف الخصم ويمدّ «الجاي» للأمام، وكل ده جوّا معاملة القاعدة اللي
  /// المستدعي فاتحها.
  Future<int?> _recordSubscriptionCharge(
    Transaction txn,
    int transactionId,
    Map<String, dynamic> transaction,
    SubscriptionChargeMatch match,
  ) async {
    final DateTime? chargedAt =
        DateTime.tryParse('${transaction['received_at'] ?? ''}');
    if (chargedAt == null) return null;
    final int id = await txn.insertPounds(
      'subscription_charges',
      <String, Object?>{
        'subscription_id': match.subscriptionId,
        'transaction_id': transactionId,
        'amount': match.actualAmount,
        'expected_amount': match.expectedAmount,
        'status': match.amountChanged ? 'amount_changed' : 'matched',
        'charged_at': chargedAt.toIso8601String(),
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    if (id == 0) return null;
    final DateTime? advanced = advancedNextDue(
      current: match.currentNextDue,
      chargedAt: chargedAt,
      cadenceDays: match.cadenceDays,
    );
    if (advanced != null) {
      await txn.updatePounds('subscriptions', <String, Object?>{'next_due_at': advanced.toIso8601String()},
          where: 'id = ?', whereArgs: <Object?>[match.subscriptionId]);
    }
    return id;
  }

  /// الخصومات اللي في السجل قبل ما المستخدم يثبّت الاشتراك.
  ///
  /// من غيرها الشاشة بتقول «مفيش خصم متطابق» لاشتراك عنده سنة خصومات، لأن
  /// الربط بيحصل وقت وصول الرسالة.
  Future<int> _linkExistingCharges(int subscriptionId) async {
    final db = await database;
    return db.transaction<int>((txn) async {
      final List<Map<String, Object?>> rows = await txn.queryPounds('subscriptions',
          where: 'id = ?', whereArgs: <Object?>[subscriptionId], limit: 1);
      if (rows.isEmpty) return 0;
      final Map<String, dynamic> current = Map<String, dynamic>.from(rows.first);
      final List<Map<String, Object?>> charges = await txn.queryPounds('transactions',
          columns: <String>['id', 'title', 'type', 'amount', 'received_at', 'raw_sms'],
          where: 'type = ?',
          whereArgs: <Object?>['debit'],
          orderBy: 'COALESCE(received_at, created_at) ASC, id ASC');
      var linked = 0;
      for (final Map<String, Object?> row in charges) {
        final Map<String, dynamic> transaction = Map<String, dynamic>.from(row);
        final SubscriptionChargeMatch? match =
            matchChargeToSubscription(transaction, <Map<String, dynamic>>[current]);
        if (match == null) continue;
        final int? id = await _recordSubscriptionCharge(
            txn, (row['id'] as num).toInt(), transaction, match);
        if (id == null) continue;
        linked++;
        final DateTime? chargedAt =
            DateTime.tryParse('${transaction['received_at'] ?? ''}');
        if (chargedAt == null) continue;
        final DateTime? advanced = advancedNextDue(
          current: match.currentNextDue,
          chargedAt: chargedAt,
          cadenceDays: match.cadenceDays,
        );
        if (advanced != null) {
          current['next_due_at'] = advanced.toIso8601String();
        }
      }
      return linked;
    });
  }

  /// آخر خصم متطابق لكل اشتراك، مع عنوان المعاملة اللي جابه.
  ///
  /// الـJOIN مقصود: صف خصم معاملته اتحذفت مش بيتعرض ولا بيتحسب.
  Future<Map<int, Map<String, dynamic>>> lastSubscriptionCharges() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQueryPounds('''
      SELECT c.id, c.subscription_id, c.transaction_id, c.amount,
             c.expected_amount, c.status, c.charged_at, t.title AS title
      FROM subscription_charges c
      JOIN transactions t ON t.id = c.transaction_id
      ORDER BY c.charged_at DESC, c.id DESC
    ''', const {'amount', 'expected_amount'});
    final Map<int, Map<String, dynamic>> out = <int, Map<String, dynamic>>{};
    for (final Map<String, Object?> row in rows) {
      final int id = (row['subscription_id'] as num).toInt();
      out.putIfAbsent(id, () => Map<String, dynamic>.from(row));
    }
    return out;
  }

  /// «مش خصم الاشتراك»: بيمسح الربط، وبيعيد حساب تاريخ الخصم الجاي من
  /// الخصومات الباقية — «الجاي» اللي كان اتحسب من الخصم ده مايفضلش واقف عليه.
  Future<void> unlinkSubscriptionCharge(int chargeId) async {
    final db = await database;
    await db.transaction((txn) async {
      final List<Map<String, Object?>> rows = await txn.queryPounds('subscription_charges',
          where: 'id = ?', whereArgs: <Object?>[chargeId], limit: 1);
      if (rows.isEmpty) return;
      final int subscriptionId = (rows.first['subscription_id'] as num).toInt();
      await txn.delete('subscription_charges',
          where: 'id = ?', whereArgs: <Object?>[chargeId]);
      final List<Map<String, Object?>> rest = await txn.queryPounds('subscription_charges',
          columns: <String>['charged_at'],
          where: 'subscription_id = ?',
          whereArgs: <Object?>[subscriptionId],
          orderBy: 'charged_at DESC',
          limit: 1);
      if (rest.isEmpty) return;
      final DateTime? last = DateTime.tryParse('${rest.first['charged_at'] ?? ''}');
      if (last == null) return;
      final List<Map<String, Object?>> subs = await txn.queryPounds('subscriptions',
          columns: <String>['cadence_days'],
          where: 'id = ?',
          whereArgs: <Object?>[subscriptionId],
          limit: 1);
      final int cadence = subs.isEmpty
          ? 30
          : (subs.first['cadence_days'] as num?)?.toInt() ?? 30;
      await txn.updatePounds(
          'subscriptions',
          <String, Object?>{
            'next_due_at': last.add(Duration(days: cadence > 0 ? cadence : 30)).toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: <Object?>[subscriptionId]);
    });
  }

  /// تشغيل/إيقاف تذكير التجديد، وتغيير عدد الأيام اللي قبله.
  Future<void> setSubscriptionReminder(int id, {bool? enabled, int? daysBefore}) async {
    final db = await database;
    final Map<String, Object?> values = <String, Object?>{
      if (enabled != null) 'reminder_enabled': enabled ? 1 : 0,
      if (daysBefore != null) 'reminder_days_before': daysBefore,
    };
    if (values.isEmpty) return;
    await db.updatePounds('subscriptions', values,
        where: 'id = ?', whereArgs: <Object?>[id]);
  }

  /// «مش اشتراك»: بيتخزن المفتاح فمابيرجعش تاني، ومفيش اشتراك بيتحذف لو
  /// كان مثبّت من قبل.
  Future<void> dismissSubscription(String merchantKey) async {
    final db = await database;
    await db.insert(
      'subscription_dismissals',
      <String, Object?>{
        'merchant_key': merchantKey,
        'dismissed_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// حذف اشتراك مثبّت، ومعاه خصوماته المربوطة. تنبيهه بيتلغي عند المستدعي.
  Future<void> deleteSavedSubscription(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('subscription_charges',
          where: 'subscription_id = ?', whereArgs: <Object?>[id]);
      await txn.delete('subscriptions', where: 'id = ?', whereArgs: <Object?>[id]);
    });
  }

  Future<String> _backupDirectory(Database database) async =>
      database.path == inMemoryDatabasePath
          ? await getDatabasesPath()
          : p.dirname(database.path);

  /// النسخة الكاملة بتدخل نفس طابور الكتابة: من غيره باك أب بيتطلب وقت
  /// استيراد بياخد قفل القاعدة في نص الاستيراد، والصفوف اللي بعده بتضيع
  /// (اختبار backup_concurrent_export_test بيمسك ده: ١٢٠ حركة بتطلع ١).
  Future<String> exportBackupJson() =>
      serializedWrite(() => _exportBackupJson());

  Future<String> _exportBackupJson() async {
    final db = await database;
    return exportWalletSnapshotJson(db, await _backupDirectory(db));
  }

  Future<Uint8List> exportBackupArchive() =>
      serializedWrite(() => _exportBackupArchive());

  Future<Uint8List> _exportBackupArchive() async {
    final db = await database;
    return exportWalletArchive(db, await _backupDirectory(db));
  }

  /// الجداول اللي مالهاش مفتاح خاص في نسخة الـJSON (كل حاجة غير الحسابات
  /// والمعاملات). مسار الاستعادة القديم لسه بيقرا المفتاح ده، فبيفضل هنا.
  ///
  /// app_meta مقصود إنه برّه: فيه علامة آخر استيراد من صندوق الرسائل،
  /// ولو رجعت قديمة التطبيق هيعيد استيراد رسايل قديمة على إنها جديدة.
  /// simulator_transactions كذلك: بيانات اختبار مش بيانات المستخدم.
  static const Set<String> kBackupExcludedTables = <String>{
    'accounts',
    'transactions',
    'app_meta',
    'simulator_transactions',
  };

  Future<int> restoreBackupBytes(Uint8List bytes) =>
      serializedWrite(() => _restoreBackupBytes(bytes));

  Future<int> _restoreBackupBytes(Uint8List bytes) async {
    if (bytes.length > maxWalletBackupBytes) {
      throw const FormatException('Backup is too large');
    }
    if (!isWalletArchive(bytes)) return restoreBackupJson(utf8.decode(bytes));
    final db = await database;
    return restoreWalletArchive(db, await _backupDirectory(db), bytes,
        createObligations: SqliteObligationsRepository.createBackupSchema);
  }

  Future<int> restoreBackupJson(String jsonString) =>
      serializedWrite(() => _restoreBackupJson(jsonString));

  Future<int> _restoreBackupJson(String jsonString) async {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup root');
    }
    if (decoded.containsKey('backup_format') || decoded.containsKey('tables')) {
      final db = await database;
      return restoreWalletSnapshot(db, await _backupDirectory(db), decoded,
          createObligations: SqliteObligationsRepository.createBackupSchema);
    }
    // أي ملف JSON تاني مينفعش يتحسب نسخة فاضية ويقول للمستخدم «تم الاسترداد».
    // النسخ القديمة (والاختبارات) مابتكتبش مفتاح app، فعلامة النسخة كافية لو
    // الملف فيه accounts أو transactions.
    final bool looksLikeBackup = decoded['app'] == 'SmartBankTrackerEgypt' ||
        decoded['accounts'] is List ||
        decoded['transactions'] is List;
    if (!looksLikeBackup) {
      throw const FormatException('Not a SmartWallet backup file');
    }
    final db = await database;
    // ملف نسخة قديمة كان بيكتب رصيد الكارت بمعنى «الحد المتاح» (1.7.1)،
    // والنسخة الجديدة بتقراه مديونية. الملف الجديد بيقول معنى الرصيد بنفسه
    // في `card_balance_model`، والملف اللي مالوش العلامة دي بيتحوّل هنا بنفس
    // تحويل الترقية — وإلا الاستعادة بعد التحديث كانت بترجّع الأرقام مقلوبة
    // من غير ما حد ياخد باله.
    final bool debtBalances = decoded['card_balance_model'] == 'debt';
    return db.transaction((txn) async {
      int restoredCount = 0;
      final restoredAccountIds = <int, int>{};

    if (decoded['accounts'] is List) {
      for (final Object? acc in decoded['accounts'] as List<Object?>) {
        if (acc is Map && acc['bank_name'] != null && acc['last4'] != null && acc['balance'] != null) {
          final bankName = acc['bank_name'].toString();
          final accountType = (acc['account_type'] ?? 'bank_account').toString();
          final last4 = EgyptSmsParser.normalizeTo123(acc['last4'].toString());
          double balance = (acc['balance'] as num).toDouble();
          final double? limit = (acc['credit_limit'] as num?)?.toDouble();
          int legacy = (acc['legacy_available'] as num?)?.toInt() ?? 0;
          if (!debtBalances && accountType == 'credit_card') {
            if (limit != null && limit > 0) {
              balance = poundsFromPiastres(piastresFromPounds(limit) - piastresFromPounds(balance));
              legacy = 0;
            } else {
              legacy = 1;
            }
          }
          final Map<String, Object?> values = <String, Object?>{
            'balance': balance,
            'legacy_available': legacy,
            if (acc.containsKey('credit_limit')) 'credit_limit': limit,
          };
          final existing = await txn.queryPounds('accounts', columns: ['id'], where: 'bank_name = ? AND account_type = ? AND last4 = ?', whereArgs: [bankName, accountType, last4], limit: 1);
          if (existing.isNotEmpty) {
            // الحساب موجود: بنربطه بالمعاملة وبنلمسهش. رصيده هو الحقيقة الحية
            // (رسايل اتستوردت بعد النسخة)، والاستعادة اللي بترجّع رصيد قديم
            // بتسيب الحركات الجديدة والرصيد بيتناقض معاها. الاستعادة بتعمل
            // الناقص وتضيف المعاملات بس.
            if (acc['id'] is num) {
              restoredAccountIds[(acc['id'] as num).toInt()] = existing.first['id'] as int;
            }
          } else {
            final newAccountId = await txn.insertPounds('accounts', <String, Object?>{
              'bank_name': bankName,
              'account_type': accountType,
              'last4': last4,
              ...values,
            });
            if (acc['id'] is num) {
              restoredAccountIds[(acc['id'] as num).toInt()] = newAccountId;
            }
          }
        }
      }
    }

    if (decoded['transactions'] is List) {
      for (final Object? tx in decoded['transactions'] as List<Object?>) {
        if (tx is Map && tx['title'] != null && tx['type'] != null && tx['amount'] != null && tx['raw_sms'] != null) {
          // المعاملة اللي بتشاور على حساب مش موجود في النسخة **بتتستورد من
          // غير حساب** بدل ما ترمي الاستعادة كلها (قرار صاحب المشروع، ١٩ ديسمبر:
          // الخيار ٢). الصف بيتكتب، والحساب بيفضل غير محدد، وبيظهر في
          // «معاملات من غير حساب»، والرصيد مابيتحركش عليه — الاستعادة
          // مابتلمسش أي رصيد أصلاً.
          final normSms = EgyptSmsParser.normalizeTo123(tx['raw_sms'].toString());
          final senderFromBackup = (tx['source_sender'] ?? '').toString().trim().toLowerCase();
          final receivedAtText = (tx['received_at'] ?? tx['created_at'] ?? DateTime.now().toIso8601String()).toString();
          final backupDedupeKey = (tx['dedupe_key'] ?? '').toString();
          final dup = await txn.queryPounds(
            'transactions',
            columns: ['id'],
            where: backupDedupeKey.isNotEmpty
                ? 'dedupe_key = ?'
                : senderFromBackup.isNotEmpty
                    ? 'source_sender = ? AND raw_sms = ? AND received_at = ?'
                    : 'raw_sms = ? AND source_sender IS NULL',
            whereArgs: backupDedupeKey.isNotEmpty
                ? [backupDedupeKey]
                : senderFromBackup.isNotEmpty
                    ? [senderFromBackup, normSms, receivedAtText]
                    : [normSms],
            limit: 1,
          );
          if (dup.isEmpty) {
            final generatedDedupeKey = backupDedupeKey.isNotEmpty
                ? backupDedupeKey
                : senderFromBackup.isEmpty
                    ? null
                    : '$senderFromBackup|$normSms|'
                        '${(DateTime.tryParse(receivedAtText)?.millisecondsSinceEpoch ?? 0) ~/ 60000}';
            final id = await txn.insertPounds(
              'transactions',
              {
                'account_id': tx['account_id'] is num
                    ? restoredAccountIds[(tx['account_id'] as num).toInt()]
                    : null,
                'title': tx['title'].toString(),
                'type': tx['type'].toString(),
                'amount': (tx['amount'] as num).toDouble(),
                'category': (tx['category'] ?? 'مصاريف عامة').toString(),
                'raw_sms': normSms,
                'source_sender': senderFromBackup.isEmpty ? null : senderFromBackup,
                'received_at': receivedAtText,
                'dedupe_key': generatedDedupeKey,
                'created_at': (tx['created_at'] ?? receivedAtText).toString(),
                'manual_account_choice':
                    tx['manual_account_choice'] == 1 ? 1 : 0,
                'sync_balance_excluded':
                    tx['sync_balance_excluded'] == 1 ? 1 : 0,
                // الحقول اللي كانت بتضيع في الاستعادة قبل 2.0.0. الملفات
                // القديمة مش فيها المفاتيح دي، وnull هو اللي كانت بترجع بيه
                // بالظبط، فالتوافق محفوظ.
                'category_rule': tx['category_rule'],
                'account_tail': tx['account_tail'],
                'counterparty': tx['counterparty'],
                'reference': tx['reference'],
                'keyword_word': tx['keyword_word'],
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
            if (id > 0) restoredCount++;
          }
        }
      }
    }
    // الجداول التانية (2.0.0): الميزانيات، الاشتراكات، الأقساط، التصنيفات
    // المخصصة، قواعد التصنيف، الكلمات، الجداول الاختيارية… الملفات القديمة مش فيها
    // المفتاح ده، فبترجع زي ما كانت.
    if (decoded['tables'] is Map) {
      final Map<dynamic, dynamic> schema =
          decoded['schema'] is Map ? decoded['schema'] as Map : <dynamic, dynamic>{};
      for (final MapEntry<dynamic, dynamic> entry
          in (decoded['tables'] as Map).entries) {
        final String table = '${entry.key}';
        final Object? rows = entry.value;
        if (rows is! List || DatabaseService.kBackupExcludedTables.contains(table)) {
          continue;
        }
        final List<Map<String, Object?>> existing = await txn.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
          <Object?>[table],
        );
        if (existing.isEmpty) {
          final Object? ddl = schema[table];
          if (ddl is! String) continue; // جدول مالوش DDL محفوظ: منخمّنش
          await txn.execute(ddl);
        }
        for (final Object? row in rows) {
          if (row is! Map) continue;
          // الصفوف بتتكتب بأعمدتها زي ما اتخزنت (الفلوس قروش في القاعدة)،
          // والصف الموجود بيفوز على صف النسخة: بيانات المستخدم الحالية أصدق.
          final Map<String, Object?> values = <String, Object?>{
            for (final MapEntry<dynamic, dynamic> field in row.entries)
              '${field.key}': field.value,
          };
          await txn.insert(table, values,
              conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
    }

      return restoredCount;
    });
  }

  Future<void> clearAllForTesting() async {
    final db = await database;
    await db.delete('subscription_charges');
    await db.delete('transactions');
    await db.delete('accounts');
    // المسح ده من جوه التطبيق: الجهاز متثبت من زمان والمستخدم بيمسح دلوقتي.
    // فبدل ما العلامة تتمسح (وتبقى زي تثبيت جديد يرجّع الأرشيف)، بتتحرك
    // لوقت المسح: اللي قبله مايرجعش، واللي بعده يتسجل عادي.
    await db.insert(
      'app_meta',
      <String, Object?>{
        'key': lastInboxImportKey,
        'value': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// عدد الرسايل المحفوظة اللي «مسح كل الرسائل» هيمسحها: المعاملات
  /// والقايمة اللي المحلّل رفضها. بيستخدمه التأكيد عشان يقول الرقم بالظبط.
  Future<int> storedMessageCount() async {
    final db = await database;
    final List<Map<String, Object?>> tx =
        await db.rawQuery('SELECT COUNT(*) AS n FROM transactions');
    final List<Map<String, Object?>> queued =
        await db.rawQuery('SELECT COUNT(*) AS n FROM sms_review_queue');
    return ((tx.first['n'] as num?)?.toInt() ?? 0) +
        ((queued.first['n'] as num?)?.toInt() ?? 0);
  }

  /// مسح كل الرسايل المحفوظة: المعاملات وصفوف قايمة المراجعة.
  ///
  /// مابيلمسش الحسابات ولا الأرصدة ولا الخطط ولا الاشتراكات: اللي بيتشال هو
  /// الرسايل اللي اتقريت منها. وبيرجّع عدد الصفوف اللي اتحذفت فعلاً.
  ///
  /// بعد المسح علامة آخر استيراد بتتحرك لوقت المسح — نفس سلوك
  /// `clearAllForTesting` — عشان الأرشيف القديم مايرجعش لوحده مع أول فتح.
  ///
  /// آمن لو اتنادى مرتين: التاني بيلاقي صفر ويرجّع صفر. ومابيشتغلش وسط
  /// استيراد شغّال، عشان مايحصلش نص استيراد قبل المسح ونص بعده.
  /// هل فيه رصيد نقدي مش صفر يتصفّر؟ الصف بيعرض نفسه حتى لو مفيش رسايل.
  Future<bool> hasCashToZero() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT COUNT(*) AS n FROM accounts '
        'WHERE closed_at IS NULL AND balance != 0');
    return ((rows.first['n'] as num?)?.toInt() ?? 0) > 0;
  }

  Future<int> clearAllMessages() async {
    final db = await database;
    return db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> tx =
          await txn.rawQuery('SELECT COUNT(*) AS n FROM transactions');
      final List<Map<String, Object?>> queued =
          await txn.rawQuery('SELECT COUNT(*) AS n FROM sms_review_queue');
      final int before = ((tx.first['n'] as num?)?.toInt() ?? 0) +
          ((queued.first['n'] as num?)?.toInt() ?? 0);
      final List<Map<String, Object?>> cash =
          await txn.rawQuery('SELECT COUNT(*) AS n FROM accounts '
              'WHERE closed_at IS NULL AND balance != 0');
      final int cashWithMoney = ((cash.first['n'] as num?)?.toInt() ?? 0);
      if (before == 0 && cashWithMoney == 0) return 0;
      if (before > 0) {
        await txn.delete('transactions');
        await txn.delete('sms_review_queue');
      }
      // الأرصدة النقدية بترجع صفر مع الرسايل. المعاملات كلها في التطبيق جاية
      // من رسالة (استيراد حقيقي أو تاريخي أو محاكي) — مفيش معاملة بيكتبها
      // المستخدم بإيده من الشاشة — فمفيش صف بتاعه بيتمسح مع رسايل مش بتاعته.
      //
      // الكارت بيتصفّر هو كمان: من 1.8.0 `balance` بتاع الكارت هو **اللي
      // عليه** (مديونية)، والمتاح بيتحسب على الشاشة ومابيتخزنش. فصفر معناها
      // «مفيش مديونية» — اللي المستخدم يقصده — مش «مفيش حد متاح».
      //
      // والحساب المقفول تاريخ مابيتصفّرش: رصيده جزء من سجله القديم ومش داخل
      // في رصيده الحالي أصلاً.
      //
      // وعلامة `legacy_available` بتتشال مع التصفير: الرقم اللي كان «حد
      // متاح» بقى صفر، وصف صفر معناها «مفيش مديونية» — نفس اللي المستخدم
      // قصده لما يمسح. لو العلامة فضلت، الكارت كان هيعرض «حد متاح ٠».
      await txn.rawUpdate(
          'UPDATE accounts SET balance = 0, legacy_available = 0 '
          'WHERE closed_at IS NULL');
      await txn.insert(
        'app_meta',
        <String, Object?>{
          'key': lastInboxImportKey,
          'value': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return before;
    });
  }

  Future<SimulatorCleanupPreview> previewSimulatorCleanup() async {
    if (!kShowTestMenu) throw StateError('SMS simulation is disabled');
    return (await database).transaction(_planSimulatorCleanup);
  }

  Future<SimulatorCleanupPreview> _planSimulatorCleanup(Transaction txn) async {
    final rows = await txn.rawQuery('SELECT t.id, t.account_id, p.ever_linked '
        'FROM simulator_transactions p JOIN transactions t ON p.transaction_id = t.id '
        'ORDER BY t.id');
    return SimulatorCleanupPreview(
      [for (final row in rows)
        if (row['account_id'] == null && row['ever_linked'] == 0) row['id'] as int],
      rows.length,
    );
  }

  /// No balances are reviewed or written by cleanup. Require exactly the
  /// reviewed candidates and keep the confirmation valid only for that set.
  Future<int?> applySimulatorCleanup(SimulatorCleanupPreview preview) async {
    if (!kShowTestMenu) throw StateError('SMS simulation is disabled');
    return (await database).transaction((txn) async {
      final current = await _planSimulatorCleanup(txn);
      if (current.ids.isEmpty ||
          current.markedCount != preview.markedCount ||
          !listEquals(current.ids, preview.ids)) {
        return null;
      }
      var removed = 0;
      for (final id in current.ids) {
        removed += await txn.delete('transactions',
            where: 'id = ? AND account_id IS NULL', whereArgs: [id]);
      }
      return removed;
    });
  }

  /// شكل الحسابات اللي زرعها الاختبار: الذيل، النوع، ورقم البنك على السجل.
  /// المطابقة بالهوية (رقم البنك) مش بالاسم، زي قاعدة الربط.
  static const List<({String tail, String type, int bank})> _seededAccounts =
      <({String tail, String type, int bank})>[
    (tail: '6520', type: 'credit_card', bank: 10), // CIB
    (tail: '4512', type: 'debit_card', bank: 2), // NBE
    (tail: '3091', type: 'bank_account', bank: 1), // Banque Misr
    (tail: '5678', type: 'wallet', bank: 101), // Vodafone Cash
  ];

  /// كل الصفوف اللي زرعها مسار المحاكاة، من غير ما نلمس أي صف تاني.
  ///
  /// العلامة هي جدول `simulator_transactions` نفسه (بيتكتب من مسار المحاكاة
  /// بس)، و`dedupe_key` اللي بيبدأ بـ`simulator|` علامة تانية مستقلة.
  ///
  /// ومعاها الأربعة اللي زرعهم الاختبار: كل واحد بيتحذف بس لو ماعليهوش أي
  /// رسالة حقيقية. أي حساب تاني — أو واحد من الأربعة عليه رسالة حقيقية —
  /// بيتساب زي ما هو وبيتعرض في القايمة بسببه.
  Future<SimulatedCleanupReview> reviewSimulatedTransactions() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQueryPounds(
      'SELECT t.id, t.title, t.type, t.amount, t.account_id, '
      'a.bank_name, a.last4 FROM simulator_transactions p '
      'JOIN transactions t ON p.transaction_id = t.id '
      'LEFT JOIN accounts a ON a.id = t.account_id ORDER BY t.id',
      const {'amount'},
    );
    final List<Map<String, Object?>> accounts =
        await db.queryPounds('accounts', orderBy: 'id');
    final List<SeededAccountRow> seeded = <SeededAccountRow>[];
    for (final Map<String, Object?> account in accounts) {
      final String tail = normalizeLast4('${account['last4'] ?? ''}');
      final String type = '${account['account_type'] ?? ''}';
      final int? bank = bankEntryFor('${account['bank_name'] ?? ''}')?.number;
      final bool shapeMatches = _seededAccounts.any((s) =>
          s.tail == tail && s.type == type && s.bank == bank);
      if (!shapeMatches) continue;
      final int realRows = await _realTransactionsOn(db, account['id'] as int);
      final String label =
          '${bankDisplayName('${account['bank_name'] ?? ''}')} • $tail';
      seeded.add(SeededAccountRow(
        id: account['id'] as int,
        label: label,
        removable: realRows == 0,
        reason: realRows == 0
            ? 'زرعه الاختبار وماعليهوش رسالة حقيقية — هيتحذف'
            : 'عليه $realRows رسالة حقيقية — هيفضل زي ما هو',
      ));
    }
    return SimulatedCleanupReview(
      rows: <SimulatedRow>[
        for (final Map<String, Object?> row in rows)
          SimulatedRow(
            id: row['id'] as int,
            title: '${row['title'] ?? ''}',
            type: '${row['type'] ?? 'debit'}',
            amount: (row['amount'] as num?)?.toDouble() ?? 0,
            accountId: row['account_id'] as int?,
            accountLabel: row['account_id'] == null
                ? ''
                : '${bankDisplayName('${row['bank_name'] ?? ''}')} • ${row['last4'] ?? ''}',
          ),
      ],
      seededAccounts: seeded,
    );
  }

  /// عدد الصفوف الحقيقية (اللي مش من المحاكاة) على حساب.
  static Future<int> _realTransactionsOn(DatabaseExecutor db, int accountId) async {
    final List<Map<String, Object?>> real = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM transactions t WHERE t.account_id = ? '
      'AND t.id NOT IN (SELECT transaction_id FROM simulator_transactions)',
      <Object?>[accountId],
    );
    return (real.first['n'] as num?)?.toInt() ?? 0;
  }

  /// بيحذف معاملات المحاكاة، ويرجّع أثرها على الأرصدة، وبعدها يحذف الأربعة
  /// المزروعين اللي ماعليهمش أي رسالة حقيقية.
  ///
  /// الترتيب مقصود: (١) عكس أثر الرصيد، (٢) حذف صفوف المحاكاة، (٣) الحسابات.
  /// شرط الحساب بيتأكد جوه المعاملة نفسها بعد الحذف، فلو فيه أي صف حقيقي
  /// بيفضل الحساب وبيتبلّغ بيه. أي حساب مش من الأربعة مابيتلمسش خالص.
  ///
  /// حد معروف: لو رسالة المحاكاة كان فيها رصيد مكتوب واتاخد كلقطة، اللي
  /// بيتشال هو أثر المبلغ مش الفرق بين اللقطة والرصيد.
  ///
  /// بيرجّع النتيجة، أو null لو القايمة اتغيّرت بين المراجعة والتنفيذ.
  Future<SimulatedCleanupResult?> applySimulatedTransactionsCleanup(
      SimulatedCleanupReview review) async {
    final db = await database;
    return db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.rawQuery(
        'SELECT t.id, t.type, t.amount, t.account_id FROM simulator_transactions p '
        'JOIN transactions t ON p.transaction_id = t.id ORDER BY t.id',
      );
      final List<int> now = <int>[for (final r in rows) r['id'] as int];
      final List<int> reviewed = <int>[for (final r in review.rows) r.id];
      if (now.length != reviewed.length || !listEquals(now, reviewed)) {
        return null;
      }
      for (final Map<String, Object?> row in rows) {
        final int? accountId = row['account_id'] as int?;
        if (accountId == null) continue;
        final int effect = balanceEffectPiastres(
            '${row['type'] ?? 'debit'}', row['amount'] as int);
        await shiftBalancePiastres(txn, accountId, -effect);
      }
      var removed = 0;
      for (final int id in reviewed) {
        removed += await txn
            .delete('transactions', where: 'id = ?', whereArgs: <Object?>[id]);
      }

      final List<SeededAccountRow> outcomes = <SeededAccountRow>[];
      for (final SeededAccountRow account in review.seededAccounts) {
        final List<Map<String, Object?>> still = await txn.queryPounds('accounts',
            columns: <String>['id', 'bank_name', 'last4', 'account_type'],
            where: 'id = ?',
            whereArgs: <Object?>[account.id]);
        if (still.isEmpty) {
          outcomes.add(SeededAccountRow(
              id: account.id,
              label: account.label,
              removable: true,
              reason: 'اتحذف'));
          continue;
        }
        // الشرط الحقيقي: مفيش ولا صف مش من المحاكاة على الحساب.
        final int realRows = await _realTransactionsOn(txn, account.id);
        if (realRows > 0) {
          outcomes.add(SeededAccountRow(
              id: account.id,
              label: account.label,
              removable: false,
              reason: 'عليه $realRows رسالة حقيقية — هيفضل زي ما هو'));
          continue;
        }
        final String tail = normalizeLast4('${still.first['last4'] ?? ''}');
        final String type = '${still.first['account_type'] ?? ''}';
        final int? bank =
            bankEntryFor('${still.first['bank_name'] ?? ''}')?.number;
        final bool shapeMatches = _seededAccounts.any(
            (s) => s.tail == tail && s.type == type && s.bank == bank);
        if (!shapeMatches) {
          outcomes.add(SeededAccountRow(
              id: account.id,
              label: account.label,
              removable: false,
              reason: 'مابقاش مطابق للأربعة — هيفضل زي ما هو'));
          continue;
        }
        await txn.delete('accounts',
            where: 'id = ?', whereArgs: <Object?>[account.id]);
        outcomes.add(SeededAccountRow(
            id: account.id,
            label: account.label,
            removable: true,
            reason: 'اتحذف'));
      }
      return SimulatedCleanupResult(removedRows: removed, accounts: outcomes);
    });
  }

  Future<Map<String, dynamic>> runMandatory1000SmsBenchmark() async {
    // أداة تطوير بس، وبترمي بدل ما تزرع حسابات تجريبية في نسخة release.
    // kShowTestMenu ثابت وقت الترجمة، فالفرع ده بيتشال من نسخة release أصلاً.
    if (!kShowTestMenu) {
      throw StateError('Mandatory 1000-message benchmark is debug-only');
    }
    final stopwatch = Stopwatch()..start();
    const int targetCount = benchmarkMessageCount;
    int parsedValid = 0;
    int filteredOut = 0;
    int savedNew = 0;
    int duplicatesIgnored = 0;

    for (int i = 1; i <= targetCount; i++) {
      final (:sender, body: sms) = benchmarkSmsAt(i);

      final parsed = EgyptSmsParser.parse(sender, sms);
      if (parsed == null) {
        filteredOut++;
        continue;
      }
      parsedValid++;

      final wasSaved = await _simulateSms(sender, sms);
      if (wasSaved) {
        savedNew++;
      } else {
        duplicatesIgnored++;
      }
    }

    stopwatch.stop();
    return {
      'total_tested': targetCount,
      'parsed_valid': parsedValid,
      'filtered_out': filteredOut,
      'saved_new': savedNew,
      'duplicates_ignored': duplicatesIgnored,
      'elapsed_ms': stopwatch.elapsedMilliseconds,
    };
  }

  /// أثر المعاملة على رصيد الحساب اللي هي متسجلة عليه: الداخل بيزوّد،
  /// والمصروف بينقص. والحركة اللي المستخدم عاملها «تحويل» بين حساباته مش
  /// معروف منها ناحية الحساب ده لوحده، فبتتساب زي ما هي بدل ما تتخمّن.
  static int balanceEffectPiastres(String type, int amount) {
    if (type == 'credit') return amount;
    if (type == 'transfer') return 0;
    return -amount;
  }

  static double balanceEffectOf(String type, double amount) => poundsFromPiastres(
      balanceEffectPiastres(type, piastresFromPounds(amount)));

  static Future<void> _shiftBalance(
      DatabaseExecutor db, int accountId, double delta) =>
      shiftBalancePiastres(db, accountId, piastresFromPounds(delta));

  static Future<void> shiftBalancePiastres(
      DatabaseExecutor db, int accountId, int delta) async {
    if (delta == 0) return;
    await db.rawUpdate('UPDATE accounts SET balance = balance + ? WHERE id = ?',
        <Object?>[delta, accountId]);
  }

  /// بيكتب الحقول اللي اتغيّرت، وبيحرّك الرصيد معاها.
  ///
  /// المعاملة اللي بتستقر على حساب هي فلوس الحساب ده خدها أو دفعها. كتابة
  /// الصف لوحده كانت بتسيب الحساب على رقم مش شايف المعاملة: الرسالة في القائمة
  /// والحساب زي ما هو. فالأثر القديم بيترجع والأثر الجديد بيتحسب، جوّه نفس
  /// الترانزاكشن اللي بيكتب الصف.
  Future<void> _writeTransactionFields(
      int transactionId, Map<String, Object?> values) async {
    if (values.isEmpty) return;
    final db = await database;
    await db.transaction(
        (txn) => _writeTransactionFieldsIn(txn, transactionId, values));
  }

  Future<void> _writeTransactionFieldsIn(
      Transaction txn, int transactionId, Map<String, Object?> values) async {
    final List<Map<String, Object?>> rows = await txn.query(
      'transactions',
      columns: <String>[
        'account_id',
        'type',
        'amount',
        'sync_balance_excluded'
      ],
      where: 'id = ?',
      whereArgs: <Object?>[transactionId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final Map<String, Object?> row = rows.first;
    final int? oldAccount = row['account_id'] as int?;
    final String oldType = (row['type'] ?? 'debit').toString();
    final int amount = row['amount'] as int;
    final int? newAccount = values.containsKey('account_id')
        ? values['account_id'] as int?
        : oldAccount;
    final String newType =
        values['type'] == null ? oldType : values['type'].toString();

    await txn.updatePounds('transactions', values,
        where: 'id = ?', whereArgs: <Object?>[transactionId]);

    final oldExcluded = row['sync_balance_excluded'] == 1;
    final newExcluded =
        (values['sync_balance_excluded'] ?? row['sync_balance_excluded']) == 1;
    final bool accountMoved = oldAccount != newAccount;
    final bool typeMoved = newType != oldType;
    if (!accountMoved && !typeMoved && oldExcluded == newExcluded) return;
    if (oldAccount != null && !oldExcluded) {
      await shiftBalancePiastres(txn, oldAccount, -balanceEffectPiastres(oldType, amount));
    }
    if (newAccount != null && !newExcluded) {
      await shiftBalancePiastres(txn, newAccount, balanceEffectPiastres(newType, amount));
    }
  }

  /// تعديل حقول معاملة واحدة. بيتبعت اللي اتغيّر بس، و`clearAccount` بتفصل
  /// المعاملة عن الحساب. ولمّا الحساب أو النوع يتغيّر، الرصيد بيتحرّك معاهم:
  /// المعاملة اللي على حساب لازم تبان في رصيده.
  Future<void> updateTransactionFields(
    int transactionId, {
    String? type,
    int? accountId,
    bool clearAccount = false,
    String? title,
    String? category,
    bool clearCategoryRule = false,
  }) async {
    final Map<String, Object?> values = <String, Object?>{};
    if (type != null && type.trim().isNotEmpty) values['type'] = type.trim();
    if (clearAccount) {
      values['account_id'] = null;
      values['manual_account_choice'] = 1;
    } else if (accountId != null) {
      values['account_id'] = accountId;
      values['manual_account_choice'] = 1;
    }
    if (title != null && title.trim().isNotEmpty) {
      values['title'] = title.trim();
    }
    if (clearCategoryRule) values['category_rule'] = null;
    if (category != null && category.trim().isNotEmpty) {
      values['category'] = category.trim();
      // تصنيف اختاره المستخدم بإيده، مش قاعدة: الصف ما يفضلش معلّق على
      // قاعدة بتقول إن التصنيف جه منها.
      values['category_rule'] = null;
    }
    await _writeTransactionFields(transactionId, values);
  }

  /// إرجاع معاملة لحالتها قبل التعديل: بيكتب الحقول الأربعة زي ما كانت بالظبط،
  /// بما فيها إنها ترجع «من غير حساب». ده اللي بيخلي «تراجع» يرجّع الصف
  /// والمجاميع، مش الاسم بس.
  Future<void> restoreTransactionFields(
    int transactionId, {
    required String type,
    required String title,
    required String category,
    required int? accountId,
    int? manualAccountChoice,
  }) async {
    await _writeTransactionFields(transactionId, <String, Object?>{
      'type': type,
      'title': title,
      'category': category,
      'account_id': accountId,
      if (manualAccountChoice != null) 'manual_account_choice': manualAccountChoice,
    });
  }
}

class NotificationTrackerService {
  /// الحزم اللي بندخلها الشرط بتاع المبلغ: تطبيق شركة فيه محفظة جواه، وبيبعت
  /// معاها فواتير وإعلانات، فالمبلغ هو اللي بيفرّق الإشعار.
  static const Set<String> _walletAppsNeedingAmount = <String>{
    'com.emeint.android.myservices',
    'com.etisalat.flous',
    'com.orange.mobinilandme',
  };

  /// عملة مكتوبة: الرمز أو الكلمة، قبل المبلغ أو بعده.
  static const String _currency = r'(?:جم|جنيه|ج\.م|EGP|L\.?E)';

  /// مبلغ مكتوب بعملته: «500 جم»، «جم 500»، «1,250.75 EGP».
  static final RegExp _amountWithCurrency = RegExp(
    '$_currency\\s*[:\\-]?\\s*\\d[\\d,]*\\.?\\d{0,2}'
    '|\\d[\\d,]*\\.?\\d{0,2}\\s*$_currency',
    caseSensitive: false,
  );

  /// مبلغ بخانتين عشريتين من غير عملة («500.00»): دي الصيغة اللي البنوك
  /// بتكتب بيها المبلغ، والنسبة المئوية («20%») مابتتحسبش.
  static final RegExp _twoDecimals =
      RegExp(r'\d[\d,]*[.,]\d{2}(?!\s*%)');

  /// هل النص فيه مبلغ؟ الشرط ده هو عزل المحافظ التلاتة: الإشعار اللي مالوش
  /// مبلغ مش إشعار معاملة، فمابيتقراش أصلاً.
  ///
  /// المبلغ = رقم **بعملة** (جم/جنيه/ج.م/EGP/LE قبله أو بعده)، أو رقم
  /// بخانتين عشريتين (500.00) زي ما البنوك بتكتب. الرقم اللي جوه نسبة مئوية
  /// («خصم 20%») أو رقم في عرض من غير عملة مابيتحسبش مبلغ، فالعرض مايتقراش.
  @visibleForTesting
  static bool notificationCarriesAmount(String? body) {
    final String text = (body ?? '').trim();
    if (text.isEmpty) return false;
    return _amountWithCurrency.hasMatch(text) || _twoDecimals.hasMatch(text);
  }

  /// هل الإشعار ده مصدر تاني لنفس الرسالة، ولا مصدر وحيد؟
  ///
  /// إشعار تطبيق رسايل هو الرسالة نفسها: لو التطبيق قادر يقرا صندوق النظام،
  /// الرسالة بتوصله مرتين — مرة من مستقبل الرسايل ومرة من الإشعار. ونص الإشعار
  /// ساعات مختصر أو منسّق غير النص الأصلي، فالمفتاح مابيتطابقش وبيتسجل صفين
  /// لنفس العملية. فإشعار الرسايل بيتساب للصندوق، والصندوق هو اللي بيستوردها
  /// (حتى لو التطبيق كان مقفول وقت وصولها).
  ///
  /// إنستاباي مش تطبيق رسايل: إشعاره هو المصدر الوحيد، فبيفضل يتقرا، بس
  /// مابننسبهوش لبنك من الحزمة (نسبة التحويل لبنك تخمين).
  ///
  /// وتطبيقات البنوك بتيجي من `notification_sources.dart` — قايمة مكتوبة
  /// بإيد، حزمة حزمة، وكل حزمة وبنكها. القراءة مش على كل حزمة على الموبايل.
  ///
  /// والمحافظ التلاتة (101/102/103) ليهم شرط زيادة: النص لازم فيه مبلغ، عشان
  /// الحزمة دي بتاعت الشركة كلها وبتاخد فواتير وإعلانات. الباقي زي ما هو.
  @visibleForTesting
  static bool shouldReadNotification(
    String packageName, {
    required bool smsPermissionGranted,
    String? body,
  }) {
    final bool messageApp = isMessageNotificationPackage(packageName);
    final bool known = messageApp ||
        bankNotificationSource(packageName) != null ||
        isUnattributedNotificationPackage(packageName) ||
        _walletAppsNeedingAmount.contains(packageName);
    if (!known) return false;
    if (smsPermissionGranted && messageApp) return false;
    if (_walletAppsNeedingAmount.contains(packageName)) {
      return notificationCarriesAmount(body);
    }
    return true;
  }
  static Function? _onNewTransactionCallback;
  static StreamSubscription<dynamic>? _notificationSubscription;

  /// إشعار واحد وصل من حزمة: بيتحوّل لمعاملة ولا بيتساب؟
  ///
  /// المسار كله في مكان واحد — الفلترة، ومين المُرسل، والتسجيل، والنسخة
  /// الاحتياطية — عشان الاختبار يمشي نفس الطريق اللي الإشعار بيمشيه في
  /// التطبيق، مش نسخة تانية منه. [save] بيتساب للاختبار.
  ///
  /// [save] بيرجّع [InboxImportOutcome] مش bool: التلات نتايج (اتسجل / مكرر /
  /// مرفوض) كانوا بيتحوّلوا لـ«اتسجل ولا لأ»، فالإشعار اللي المحلّل رفضه كان
  /// بيرجع false ويتشال من غير أي نسخة. الإشعار مش ملف على الجهاز زي طابور
  /// الرسايل، فمفيش نسخة تانية أصلاً. المرفوض بيتحفظ في قايمة المراجعة قبل ما
  /// الدالة ترجّع false، بنفس المخزن اللي الطابور بيستخدمه.
  ///
  /// وقت الالتقاط ([capturedAt]) بيدخل صف المراجعة بس، ومابيتعدّاش
  /// لـ[DatabaseService.importSms]: هناك `receivedAt` بيغلب تاريخ النص، فتمريره
  /// كان بيغير تاريخ المعاملة. تاريخ المعاملة بيفضل زي ما هو النهاردة.
  @visibleForTesting
  static Future<bool> handleNotification(
    String packageName, {
    String? title,
    String? content,
    int? notificationId,
    required bool smsPermissionGranted,
    DateTime? capturedAt,
    Future<InboxImportOutcome> Function(String sender, String body)? save,
    Future<int> Function(List<InboxSms> messages)? quarantine,
  }) async {
    if (!shouldReadNotification(packageName,
        smsPermissionGranted: smsPermissionGranted, body: content)) {
      return false;
    }
    // تطبيق بنك: الحزمة بتقول البنك، فالمُرسل مايفضلش جملة زي «تنبيه».
    // تطبيق رسايل أو إنستاباي: العنوان هو اللي بيقول، ومابنضيفش بنك من عندنا.
    final BankNotificationSource? source = bankNotificationSource(packageName);
    final String sender =
        source == null ? (title ?? 'Unknown') : notificationSenderName(source, title);
    final String body = content ?? '';
    final InboxImportOutcome outcome = await (save ??
        (String sender, String body) =>
            DatabaseService.instance.importSms(sender, body))(sender, body);
    if (outcome == InboxImportOutcome.rejected) {
      // نسخة قبل ما نرجّع false. لو الحفظ نفسه فشل، الرسالة بتضيع زي الأول،
      // بس بنقولها في اللوج بدل ما نسكت.
      final DateTime at = capturedAt ?? DateTime.now();
      try {
        await (quarantine ??
            DatabaseService.instance.quarantineRejectedMessages)(
          <InboxSms>[
            InboxSms(
              sender: sender,
              body: body,
              receivedAt: at.toIso8601String(),
              parts: 1,
              source: 'notification:$packageName',
              // الحزمة ومعرّف الإشعار جوّه المفتاح: إشعارين من غير عنوان من
              // نفس الحزمة في نفس اللحظة صفين مش صف واحد.
              identity: 'notification:$packageName#${notificationId ?? ''}',
            ),
          ],
        );
      } catch (error) {
        debugPrint('Notification quarantine failed for $packageName: $error');
      }
      return false;
    }
    if (outcome == InboxImportOutcome.saved) _onNewTransactionCallback?.call();
    return outcome == InboxImportOutcome.saved;
  }

  // Never open Android Settings during app startup. Notification access is
  // special access and requires a user action; prompting during initialization
  // can background the app and block startup/integration tests indefinitely.
  static Future<bool> requestAccess() async {
    if (!Platform.isAndroid) return false;
    try {
      await NotificationListenerService.requestPermission();
    } catch (error) {
      debugPrint('Notification access request failed: $error');
    }
    return _attachListenerIfGranted();
  }

  static Future<void> initialize(Function onNewTransactionCallback) async {
    if (!Platform.isAndroid) return;
    _onNewTransactionCallback = onNewTransactionCallback;
    await _attachListenerIfGranted();
  }

  static Future<bool> _attachListenerIfGranted() async {
    if (!Platform.isAndroid) return false;
    bool isGranted = false;
    try {
      isGranted = await NotificationListenerService.isPermissionGranted();
    } catch (error) {
      debugPrint('Notification access status unavailable: $error');
    }
    if (!isGranted) {
      await _notificationSubscription?.cancel();
      _notificationSubscription = null;
      return false;
    }
    if (_notificationSubscription != null) return true;

    _notificationSubscription =
        NotificationListenerService.notificationsStream.listen((event) async {
      final String? packageName = event.packageName;
      if (packageName == null) return;
      bool smsGranted = false;
      try {
        smsGranted = (await Permission.sms.status).isGranted;
      } catch (error) {
        debugPrint('SMS permission check failed: $error');
      }
      if (!shouldReadNotification(packageName,
          smsPermissionGranted: smsGranted, body: event.content)) {
        return;
      }
      await handleNotification(
        packageName,
        title: event.title,
        content: event.content,
        notificationId: event.id,
        smsPermissionGranted: smsGranted,
      );
    }, onError: (Object error, StackTrace stackTrace) {
      // الحالة الحقيقية هي _notificationSubscription؛ مفيش داعي لعلامة تانية
      // بتتكتب ومحدش بيقراها.
      debugPrint('Notification stream error: $error');
    }, onDone: () {
      _notificationSubscription = null;
    });
    return true;
  }
}

class CategoryRingPainter extends CustomPainter {
  final List<double> percentages;
  final List<Color> colors;

  CategoryRingPainter({required this.percentages, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width / 2, size.height / 2) - 10;
    const strokeWidth = 16.0;
    double startAngle = -math.pi / 2;

    final bgPaint = Paint()
      ..color = Colors.grey.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, bgPaint);

    for (int i = 0; i < percentages.length; i++) {
      if (percentages[i] <= 0) continue;
      final sweepAngle = 2 * math.pi * percentages[i];
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle + 0.03,
        math.max(0.02, sweepAngle - 0.06),
        false,
        paint,
      );
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class SmartBankTrackerApp extends StatefulWidget {
  const SmartBankTrackerApp({
    super.key,
    this.lockController,
    this.initialDarkMode = true,
  });

  /// اختبار الويدجت بيمرّر كنترولر بمخزن وهمي عشان يشوف حالة القفل من غير
  /// نافذة بصمة حقيقية. التطبيق نفسه بيبني واحد من قاعدة البيانات.
  final AppLockController? lockController;

  /// الثيم اللي التطبيق بيفتح بيه. الافتراضي غامق زي ما هو؛ الاختبار بيمرّره
  /// عشان ياخد لقطات الثيمين من غير ما يدوس على زرار التبديل — والحوار
  /// اللي بيطلع عند أول فتح بيغطّي الزرار ده.
  final bool initialDarkMode;

  @override
  State<SmartBankTrackerApp> createState() => _SmartBankTrackerAppState();
}


class _SmartBankTrackerAppState extends State<SmartBankTrackerApp> {
  late bool isDarkMode = widget.initialDarkMode;

  /// حالة القفل عايشة على مستوى التطبيق كله: الشاشة اللي فوق كل الصفحات،
  /// والغلاف اللي بيقرا الإعدادات من القاعدة مرة واحدة عند الفتح.
  late final AppLockController lock = widget.lockController ??
      AppLockController(
        store: AppLockStore(DatabaseService.instance),
        authenticator: LocalAuthAuthenticator(),
      );

  @override
  void initState() {
    super.initState();
    // القراءة غير متزامنة، والشاشة محايدة لحد ما تخلص (initializing)، فالرصيد
    // ما بيظهرش لحظة قبل القفل.
    unawaited(lock.load());
    // سطح الشاشة الرئيسية: بيفرّغ إدخالات الودجت وبينشر أرقام الشهر. مابيوقفش
    // فتح التطبيق ولا بيظهر رسالة لو فشل.
    OraSurfaceSync.instance
        .start(database: () => DatabaseService.instance.database);
  }

  @override
  void dispose() {
    lock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // الثيم الكحلي ثيم تالت: بيتقري من القيمة اللي الإعدادات بتكتبها، ومش
    // بيلمس الغامق ولا الفاتح — ولما يتقفل، التطبيق بيرجع للاتنين زي ما هما.
    return ValueListenableBuilder<bool>(
      valueListenable: kNavySkin,
      builder: (BuildContext context, bool navy, Widget? _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: kAppName,
      // من غير كده نصوص النظام جوه التطبيق (قائمة النسخ واللصق، وتسميات
      // قارئ الشاشة) بتظهر بالإنجليزي رغم إن الواجهة كلها عربي.
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      theme: AppTheme.light(),
      darkTheme: navy ? AppTheme.navy() : AppTheme.dark(),
      // القفل فوق الـNavigator: كل صفحة بتتفتح من جوه التطبيق بتتغطى بشاشة
      // القفل، والتطبيق اللي تحتها بيفضل عايش فاستيراد الرسايل ما بيتوقفش.
      builder: (BuildContext context, Widget? child) => AppLockGate(
        controller: lock,
        child: child ?? const SizedBox.shrink(),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: DashboardScreen(
          isDarkMode: isDarkMode,
          onToggleTheme: () => setState(() => isDarkMode = !isDarkMode),
          navySkin: navy,
          onToggleNavySkin: _toggleNavySkin,
          lock: lock,
        ),
      ),
      ),
    );
  }

  /// تبديل الثيم الكحلي: بيتحفظ في القاعدة عشان يفضل بعد إعادة الفتح.
  ///
  /// الكحلي غامق، فتشغيله بيودّي الوضع الليلي معاه لو كان فاتح — من غير
  /// كده السويتش بيقول شغال والشاشة فاتحة.
  Future<void> _toggleNavySkin() async {
    final bool next = !kNavySkin.value;
    kNavySkin.value = next;
    setState(() {
      if (next) isDarkMode = true;
    });
    await DatabaseService.instance
        .writeMeta(kNavySkinMetaKey, next ? '1' : '0');
  }
}

class DashboardScreen extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  /// الثيم الكحلي شغال، وتبديله من الإعدادات.
  final bool navySkin;
  final Future<void> Function() onToggleNavySkin;
  final AppLockController lock;

  const DashboardScreen({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.navySkin = false,
    required this.onToggleNavySkin,
    required this.lock,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

/// Subscribes to the receiver's queue events, calling [onMessage] for each one.
///
/// The native side emits as soon as a message is queued, so the app imports and
/// refreshes while it is open instead of waiting for a restart. Stream errors
/// are logged and do not stop the subscription.
StreamSubscription<dynamic> listenForQueuedSms(
  Stream<dynamic> events,
  Future<void> Function() onMessage,
) {
  return events.listen(
    (dynamic _) => unawaited(onMessage()),
    onError: (Object error) {
      debugPrint('SMS queue event stream error: $error');
    },
  );
}

/// True when returning to the foreground should drain the SMS queue.
///
/// The receiver only enqueues: while the app runs, nothing drains the queue, so
/// a bank message that arrives with the app open would wait for a restart.
bool shouldDrainInboxOnLifecycle(AppLifecycleState state) =>
    state == AppLifecycleState.resumed;

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  StreamSubscription<dynamic>? _inboxEventsSubscription;

  /// Imports anything the receiver queued, then refreshes the list.
  ///
  /// Nothing starts if the screen is already gone: an import that outlives the
  /// widget keeps a database read open, and sqflite holds a ten second lock
  /// timer while it waits.
  Future<void> _importQueuedSms() async {
    if (!mounted) return;
    final int imported = await _drainNativeSmsInbox();
    // مفيش رسالة جديدة؟ مفيش داعي نبني الشاشة من جديد. التحديث الكامل كل ٥
    // ثواني كان بيرجّع قايمة المعاملات لأول صفحة، وبيزنق قاعدة البيانات على
    // حساب قراءة التحليلات اللي المستخدم واقف عليها، وبيسب قراءة شغّالة
    // وقت ما الشجرة بتتمسح.
    if (imported > 0 && mounted) await _refreshData();
  }

  /// One tick every five seconds, and never a second one on top of a run that
  /// has not finished yet.
  ///
  /// The event channel covers the normal case; this is the fallback for a
  /// missed or unavailable event, and it is why a queued record still appears
  /// without the user touching anything. Five seconds keeps a bank message
  /// feeling immediate without reading the queue file more than twelve times a
  /// minute. The poller itself refuses to stack ticks, which is what used to
  /// happen whenever the database was busy: every tick queued another read
  /// behind the lock, each one holding a timeout timer of its own.
  late final InboxPoller _inboxPoller =
      InboxPoller(const Duration(seconds: 5), _importQueuedSms);

  void _startInboxPolling() {
    _inboxPoller.start();
  }

  void _stopInboxPolling() {
    _inboxPoller.stop();
  }
  int _currentIndex = 0;
  int _cardIndex = 0;
  List<Map<String, dynamic>> accounts = [];
  // الصفحة اللي على الشاشة. القايمة ما بتحمّلش الجدول كله: التصفية
  // والترتيب والحد في القاعدة.
  List<Map<String, dynamic>> transactions = [];
  static const int _txPageSize = 50;
  /// هل آخر صفحة رجعت مليانة؟ ده اللي بيقول إن فيه صفحات تانية، بدل ما نقارن
  /// طول القايمة (بعد تصفية العرض) بعدد الصفوف الخام في القاعدة: أي صف مخفي
  /// كان بيخلي الطول أقل من العدد للأبد، والسطر يفضل موجود وهو مش صحيح.
  bool _txMorePages = true;
  /// عدد الصفوف الخام اللي بنفس التصفية. مش بيقول للقايمة تعرض إيه؛ بيسدّ
  /// الحالة الوحيدة اللي «آخر صفحة مليانة» فيها بتغلط: لما العدد نفسه يطلع
  /// مضاعف لحجم الصفحة، آخر صفحة بترجع مليانة واللي بعدها فاضية.
  int _txTotal = 0;
  // شهور القايمة، بتتقرا مع الصفحة الأولى عشان شيت التصفية يفتح فوراً من غير
  // استنّا قاعدة البيانات.
  List<DateTime> _txMonths = <DateTime>[];
  bool _txLoadingMore = false;
  final ScrollController _homeScroll = ScrollController();

  // التحليلات بتحتاج كل الصفوف، فبتتحمّل لما التبويب يتفتح — مش مع الفتح.
  List<Map<String, dynamic>> _analyticsTransactions = [];
  // الفترة اللي التحليلات بتتكلم عنها. «هذا الشهر» هي الافتراضي لأنها نفس
  // اللي الشاشة كانت بتعرضه قبل ما يبقى في اختيار، فمفيش حد بيفتح التطبيق
  // ويلاقي أرقامه اتغيّرت. الاختيار بيعيش مع الصفحة مش في القاعدة: الرجوع
  // للتطبيق بعد إغلاقه بيفتح على الشهر، وده أوضح من إعداد مخفي محدش شافه.
  AnalyticsRange _analyticsRange = AnalyticsRange.thisMonth;
  // الميزانيات والاشتراكات بتتحمّل مع التحليلات، مش مع فتح التطبيق.
  List<budget_rules.BudgetLimit> _budgets = <budget_rules.BudgetLimit>[];
  Set<String> _dismissedSubs = <String>{};
  List<Map<String, dynamic>> _savedSubs = <Map<String, dynamic>>[];
  List<InstalmentPlan> _plans = <InstalmentPlan>[];
  bool _analyticsLoaded = false;

  // «تقدر تصرف النهاردة» ومسار الرصيد: الاشتراكات المثبتة وحركات آخر ٦٠ يوم،
  // ويوم المرتب. بيتحمّلوا مع فتح الشاشة مش مع تبويب التحليلات، لأن الرقم
  // اللي في أول الرئيسية لازم يبقى صح من أول رسم.
  List<Map<String, dynamic>> _moneySubs = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _moneyTxs = <Map<String, dynamic>>[];
  /// يوم المرتب اللي المستخدم كتبه. null = مش محدد، والرقم بيتحسب على الشهر.
  int? _paydayDay;

  /// الثيم الكحلي اتقرا من القاعدة مرة واحدة، فالتحديثات اللي بعده مابتمسحهوش.
  bool _navySkinLoaded = false;
  // الحسابات التلاتة محسوبة مرة مع كل تحميل، مش مع كل رسم: كل واحدة بتلف على
  // الحركات، ورسمة زي تغيير التبويب مش سبب كافي لإعادة الحساب.
  SpendToday? _spendToday;
  MonthEndProjection? _monthEnd;
  BalancePath? _balancePath;
  bool _analyticsLoading = false;

  // أرقام شرائح الرئيسية من القاعدة، عشان تفضل صح مهما كانت الصفحة.
  double _linkedIncome = 0;
  double _linkedExpense = 0;
  int _unlinkedCount = 0;
  int _simulatedCount = 0;

  bool get _txHasMore => _txMorePages && transactions.length < _txTotal;
  // تصفية وفرز قائمة «أحدث المعاملات»: عرض فوق اللي متحمّل، مفيش جدول جديد.
  // الافتراضي: كل الشهور، كل الأنواع، الأحدث أولاً. مفيش حاجة مخفية من غير ما
  // المستخدم يطلب، عشان قائمة فاضية في أول الشهر ما تتفهمش إن الرسايل ضاعت.
  DateTime? _txMonth;
  String _txType = 'all'; // all | credit | debit
  String _txSort = 'newest'; // newest | oldest | amount
  // حساب واحد، أو «من غير حساب»، أو الكل. المعاملات اللي من غير حساب بتظهر
  // في «الكل» وتحت «من غير حساب» بس، ومش بتتدسّ تحت أي حساب.
  // القيمة -1 هي «من غير حساب»: معرّفات الحسابات بتبدأ من 1، فمفيش تعارض.
  int? _txAccount;

  static const int _txUnlinkedAccount = -1;
  bool isSyncing = false;
  // «مسح كل الرسائل» شغّال دلوقتي: دوسة تانية أثناء التنفيذ مابتفتحش حوار تاني.
  bool _clearingMessages = false;
  bool isOnline = false;
  bool isRunning1000Test = false;
  // أول تحميل من قاعدة البيانات: قبل ما يخلص، الشاشة كانت بتعرض أصفار
  // لحظة، وده كان بيبين للمستخدم إن رصيده صفر.
  bool isInitialLoading = true;
  String? loadErrorMessage;

  /// عدد الرسايل اللي مستنية قراره — بيتعرض على صفها في الإعدادات،
  /// وفيه شبه المكررة كمان.
  int reviewCount = 0;

  /// عدد قواعد التصنيف اللي التطبيق اتعلمها.
  int rulesCount = 0;

  /// عدد كلمات المستخدم في قايمة الكلمات (الجاهزة مش محسوبة).
  int keywordsCount = 0;

  /// إذن قراءة الرسايل زي ما النظام ردّ آخر مرة. `unknown` مش «مرفوض»: معناها
  /// إننا ماعرفناش نسأل، وساعتها مابنطلبش ومابنعرضش صف.
  SmsAccess _smsAccess = SmsAccess.unknown;
  // سؤال أول فتح اتعرض في الفتحة دي: مفيش سؤال تاني قبل ما التطبيق يتقفل.
  bool _smsPromptShownThisRun = false;
  // علامة «اتسأل قبل كده» زي ما اتقرت من القاعدة في الفتحة دي. null = لسه.
  bool? _smsAskedBefore;

  /// الاسم اللي المستخدم كتبه، فاضي لو مفيش. بيتقرا من `app_meta` قبل أول
  /// رسم، وبيتحفظ من الحوار، والتحية في الشريط بتقراه.
  String _userName = '';
  // سؤال الاسم اتعرض في الفتحة دي: مفيش سؤال تاني قبل ما التطبيق يتقفل.
  bool _userNamePromptShownThisRun = false;
  // علامة «اتسأل قبل كده» زي ما اتقرت من القاعدة في الفتحة دي. null = لسه.
  bool? _userNameAskedBefore;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  final List<Map<String, String>> allTestMessages = [
    {
      'label': '1. خصم ATM (البنك الأهلي NBE)',
      'sender': 'NBE',
      'sms': 'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.'
    },
    {
      'label': '2. إضافة راتب (البنك الأهلي NBE)',
      'sender': 'NBE',
      'sms': 'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 09:15 (تحويل راتب). رصيدك الحالي هو 33,450.00 جم.'
    },
    {
      'label': '3. شراء بطاقة ائتمان (CIB - كارفور)',
      'sender': 'CIB',
      'sms': 'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.'
    },
    {
      'label': '4. شراء أونلاين بطاقة خصم (QNB - أمازون)',
      'sender': 'QNB',
      'sms': 'تم خصم مبلغ 450.00 جم من بطاقة الخصم المباشر ***3321 مقابل عملية شراء عبر الإنترنت لدى AMAZON.EG بتاريخ 10/12/2026. رصيدك المتاح 11,360.00 جم.'
    },
    {
      'label': '5. تغذية بطاقة مسبقة الدفع (بنك مصر)',
      'sender': 'BM',
      'sms': 'تم إيداع مبلغ 3,000.00 جنيه مصري في بطاقتك المنتهية بـ 7740 بتاريخ 10/12/2026 الساعة 11:05. الرصيد المتاح بالبطاقة الآن هو 3,120.00 جنيه مصري.'
    },
    {
      'label': '6. استرداد أموال Refund (CIB - نون)',
      'sender': 'CIB',
      'sms': 'Refund Alert: EGP 450.00 from NOON.COM has been credited back to your card ending with 6520 on 10/12/2026. Available balance is EGP 49,209.50.'
    },
    {
      'label': '7. عملية مرفوضة (يتم تجاهلها تلقائياً)',
      'sender': 'CIB',
      'sms': 'Declined: Transaction of EGP 5,000.00 on card ***6520 at IKEA EGYPT on 10/12/2026 was declined due to insufficient funds.'
    },
    {
      'label': '8. تحويل صادر إنستاباي (InstaPay)',
      'sender': 'InstaPay',
      'sms': 'تم تنفيذ معاملة تحويل لحظي بمبلغ 2,500.00 جم إلى ahmed.ali@instapay بنجاح. رقم المرجع 610948271.'
    },
    {
      'label': '9. تحويل وارد إنستاباي (InstaPay)',
      'sender': 'InstaPay',
      'sms': 'You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 10/12/2026. Ref: 610948990.'
    },
    {
      'label': '10. تحويل فودافون كاش (VF-Cash)',
      'sender': 'VF-Cash',
      'sms': 'تم تحويل مبلغ 500 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو 1,499 جنيه.'
    },
    {
      'label': '11. استلام فودافون كاش (VF-Cash)',
      'sender': 'VF-Cash',
      'sms': 'تم استلام مبلغ 1,200 جنيه من رقم 01098765432. رصيدك الحالي في فودافون كاش هو 2,699 جنيه.'
    },
    {
      'label': '12. سداد فاتورة كهرباء (بنك مصر)',
      'sender': 'BM',
      'sms': 'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح 13,560.00 جنيه مصري.'
    },
    {
      'label': '13. طلب طعام (طلبات - Talabat)',
      'sender': 'QNB',
      'sms': 'Purchase of EGP 350.00 on card ***3321 at TALABAT EGYPT on 10/12/2026 21:05. Avl Bal: EGP 11,010.00.'
    },
    {
      'label': '14. رسالة تحقق OTP (يتم تجاهلها بأمان)',
      'sender': 'NBE',
      'sms': 'رمز التحقق الخاص بك هو 849201 لإتمام عملية بمبلغ 5,000.00 جم. لا تشارك الرمز مع أحد.'
    },
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // القفل بيتحمّل بعد الفتح، وسؤال الإذن مابيطلعش وفوق الشاشة قفل: أول ما
    // القفل يتفك، الفرصة بتبقى موجودة.
    widget.lock.addListener(_onLockChanged);
    // آخر القايمة = الصفحة اللي بعدها. الشرط بيشتغل مرة واحدة لكل صفحة،
    // والحارس جوّه الدالة بيمنع التكرار.
    _homeScroll.addListener(() {
      if (!_homeScroll.hasClients) return;
      final ScrollPosition position = _homeScroll.position;
      if (position.pixels >= position.maxScrollExtent - 400) {
        unawaited(_loadMoreTransactions());
      }
    });
    _inboxEventsSubscription = listenForQueuedSms(
      const EventChannel('smart_wallet/sms_inbox_events').receiveBroadcastStream(),
      _importQueuedSms,
    );
    _startInboxPolling();
    _initServices();
    // شاشة «الجديد» بعد أول رسم، وبعد ما القفل يتفتح لو كان مقفول — مش فوقه.
    WidgetsBinding.instance.addPostFrameCallback((_) => _startWhatsNewCheck());
  }

  /// شاشة «الجديد» بتتقرر مرة واحدة في عمر الفتحة دي، وبتتعرض مرة واحدة.
  ///
  /// القرار (قراءة النسخة المحفوظة من القاعدة) بيبدأ مع أول رسم، مش لما
  /// القفل يتفتح: القراءة بتحصل مع باقي قراءات الفتح، والشاشة نفسها بتستنى
  /// لحد ما التطبيق يبقى مفتوح عشان ما تطلعش فوق شاشة القفل.
  bool _whatsNewStarted = false;
  bool _whatsNewShown = false;
  List<AppChange> _pendingWhatsNew = const <AppChange>[];

  Future<void> _startWhatsNewCheck() async {
    if (_whatsNewStarted || !mounted) return;
    _whatsNewStarted = true;

    bool hadPreviousInstall = false;
    try {
      hadPreviousInstall = await DatabaseService.instance.hasExistingUserData();
    } catch (_) {
      // قاعدة مقفولة: منقولش إنه مستخدم قديم من غير دليل.
    }
    final WhatsNewDecision decision =
        await WhatsNewStore(DatabaseService.instance).decide(
      currentVersion: appVersion.version,
      hadPreviousInstall: hadPreviousInstall,
    );
    if (!mounted || !decision.shouldShow) return;
    _pendingWhatsNew = decision.changes;
    _showWhatsNewWhenUnlocked();
  }

  void _onLockChanged() {
    // نفس اللحظة اللي القفل بيتفك فيها محتاجة حاجتين: شاشة «الجديد» اللي
    // كانت مستنية، وسؤال إذن الرسايل اللي مابيصحّش يطلع فوق قفل.
    if (_pendingWhatsNew.isNotEmpty) _showWhatsNewWhenUnlocked();
    if (!widget.lock.initializing && !widget.lock.locked) {
      unawaited(_maybeAskForSmsAccess());
    }
  }

  void _showWhatsNewWhenUnlocked() {
    if (_whatsNewShown || !mounted || _pendingWhatsNew.isEmpty) return;
    // مقفول أو لسه بيقرا إعداداته: الشاشة محايدة، ومش معنى إن التطبيق فتح
    // إن المستخدم شاف حاجة.
    if (widget.lock.initializing || widget.lock.locked) return;
    _whatsNewShown = true;
    unawaited(showWhatsNewSheet(
      context,
      version: appVersion.version,
      changes: _pendingWhatsNew,
    ));
  }

  /// «الجديد في هذا الإصدار» من الإعدادات: نفس الشاشة، بنود النسخة الحالية،
  /// في أي وقت — مش مرة واحدة بس.
  void _showWhatsNewFromSettings() {
    final List<AppChange> changes = changelogForVersion(appVersion.version);
    if (changes.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('مفيش تغييرات مكتوبة للإصدار ده في سجل التغييرات.')));
      return;
    }
    unawaited(showWhatsNewSheet(
      context,
      version: appVersion.version,
      changes: changes,
    ));
  }

  Future<void> _initServices() async {
    await _loadCustomCategories();
    // الاسم قبل أول رسم بالأرقام: التحية تظهر كاملة من أول فريم بدل ما تنط
    // من «مرحباً» ل«مرحباً، فلان» بعد ما الشاشة تبان.
    await _loadUserName();
    await _refreshData();
    if (mounted) setState(() => isInitialLoading = false);
    await _drainNativeSmsInbox();
    // الحالة بتتقرا قبل الاستيراد عشان الشاشة تعرف من أول لحظة تقول الحقيقة.
    await _loadSmsAccess();
    await _catchUpInboxOnStartup();
    await _refreshData();
    unawaited(_reconcileSubscriptionReminders());
    _monitorConnectivity();
    await NotificationTrackerService.initialize(() async {
      await _refreshData();
    });
    // السؤالين آخر حاجة: الشاشة بقت مبنيّة والأرقام ظاهرة، فمفيش حوار بيدخل
    // وسط تحميل. واحد ورا التاني، مش فوق بعض — حوار فوق حوار بيبان كأن
    // التطبيق وقع.
    unawaited(_runFirstRunPrompts());
    // النسخة التلقائية بتتفحص بعد ما سلسلة قراءات الفتح تخلص، مش في أول
    // رسم: الفحص بيقرا من القاعدة، وقراءة زيادة في وسط قراءات الفتح بتقف
    // مستنية قفل قاعدة البيانات (sqflite بيحط مؤقت ١٠ ثواني على الانتظار)،
    // وده بيخلّي التطبيق يسيب مؤقت شغّال بعد ما الشاشة تتقفل.
    // والشغل الأسبوعي عند النظام بيتسجّل في نفس السلسلة بعدها، من الإعدادات
    // المحفوظة: لو النظام شاله، بيرجع موجود في أول فتح من غير ما المستخدم
    // يعمل حاجة. سلسلة واحدة، مش قراءتين متوازيتين.
    unawaited(_maybeRunAutoBackup().then((AutoBackupSettings? settings) {
      if (settings == null) return null;
      return applyAutoBackupSettings(
        settings: settings,
        scheduler: _autoBackupScheduler,
      );
    }));
  }

  Future<void> _runFirstRunPrompts() async {
    await _maybeAskForSmsAccess();
    await _maybeAskForUserName();
  }

  /// بيقرا الاسم المحفوظ ويحدّث التحية لو اتغير.
  Future<void> _loadUserName() async {
    final String name = await readUserName(DatabaseService.instance);
    if (!mounted || name == _userName) return;
    setState(() => _userName = name);
  }

  /// أول فتح: السؤال مرة واحدة في عمر التثبيت.
  ///
  /// بيخرج من غير سؤال في تلات حالات: اتسأل قبل كده، أو الشاشة لسه مقفولة،
  /// أو اتعرض في الفتحة دي.
  Future<void> _maybeAskForUserName() async {
    if (!mounted || _userNamePromptShownThisRun) return;
    if (widget.lock.initializing || widget.lock.locked) return;
    if (await _userNameWasAsked()) return;
    if (!mounted) return;
    _userNamePromptShownThisRun = true;
    final String? entered = await _userNameDialog(firstRun: true);
    // العلامة بتتكتب للردين: «تخطي» قرار بيتحفظ، ولو الحوار اتقفل من غير رد
    // مابنكررش عليه في كل فتح.
    try {
      await markUserNameAsked(DatabaseService.instance);
      _userNameAskedBefore = true;
    } catch (error) {
      debugPrint('user name flag unwritable: $error');
    }
    if (!mounted || entered == null) return;
    await _applyUserName(entered);
  }

  /// العلامة بتتقرا مرة واحدة في الفتحة.
  Future<bool> _userNameWasAsked() async {
    final bool? cached = _userNameAskedBefore;
    if (cached != null) return cached;
    final bool asked = await userNameAsked(DatabaseService.instance);
    _userNameAskedBefore = asked;
    return asked;
  }

  /// بيحفظ الاسم (أو بيمسحه لو الخانة فاضية) ويحدّث التحية.
  Future<void> _applyUserName(String raw) async {
    final String name = normalizeUserName(raw);
    try {
      await writeUserName(DatabaseService.instance, name);
    } catch (error) {
      debugPrint('user name unwritable: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(UserNameText.saveFailed)));
      return;
    }
    if (!mounted) return;
    setState(() => _userName = name);
  }

  /// تعديل الاسم من الإعدادات: نفس الحوار، وأزرار المسح والإلغاء.
  Future<void> _editUserName() async {
    final String? entered = await _userNameDialog(firstRun: false);
    // إلغاء: مفيش تغيير. النص الفاضي معناه «امسح».
    if (entered == null) return;
    await _applyUserName(entered);
  }

  /// حوار الاسم. بيرجّع النص اللي المستخدم كتبه، أو نص فاضي لو تخطى/مسح،
  /// أو null لو قفل الحوار من غير رد.
  Future<String?> _userNameDialog({required bool firstRun}) => showDialog<String>(
        context: context,
        barrierDismissible: !firstRun,
        builder: (BuildContext context) =>
            UserNameDialog(initialName: _userName, firstRun: firstRun),
      );

  /// بيقرا حالة الإذن من النظام ويحدّث الشاشة لو اتغيرت.
  Future<void> _loadSmsAccess() async {
    final SmsAccess access = await SmsAccessGateway.read();
    if (!mounted || access == _smsAccess) return;
    setState(() => _smsAccess = access);
  }

  /// سؤال أول فتح، مرة واحدة في عمر التثبيت.
  ///
  /// بيخرج من غير سؤال في تلات حالات: اتسأل قبل كده، أو النظام مش رادّ
  /// (`unknown`)، أو الشاشة لسه مقفولة.
  Future<void> _maybeAskForSmsAccess() async {
    if (!mounted || _smsPromptShownThisRun) return;
    if (widget.lock.initializing || widget.lock.locked) return;
    // القرار اللي مابيحتاجش قاعدة بيتم الأول: لو الإذن متفعّل أو الحالة مش
    // معروفة، مفيش سبب نلمس القاعدة أصلاً.
    if (_smsAccess != SmsAccess.denied) return;
    final bool askedBefore = await _smsWasAsked();
    if (!mounted) return;
    final SmsAccessPrompt prompt =
        SmsAccessPrompt(access: _smsAccess, askedBefore: askedBefore);
    if (!prompt.askOnLaunch) return;
    _smsPromptShownThisRun = true;
    final bool? allow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => _smsAccessDialog(),
    );
    // العلامة بتتكتب قبل أي طلب، وبتتكتب للردين: «مش دلوقتي» معناها مفيش
    // سؤال تاني، ولو المستخدم قفل الحوار من غير رد مابنكررش عليه في كل فتح.
    try {
      await DatabaseService.instance.writeMeta(kSmsAccessAskedKey, '1');
      _smsAskedBefore = true;
    } catch (error) {
      debugPrint('SMS permission flag unwritable: $error');
    }
    if (allow != true) return;
    await _requestSmsAccess();
  }

  /// العلامة بتتقرا مرة واحدة في الفتحة، ولو القاعدة مش قادرة تقرا بنعتبر
  /// إننا سألنا: حوار على قراءة فاشلة أسوأ من مفيش حوار، والصف موجود برضه.
  Future<bool> _smsWasAsked() async {
    final bool? cached = _smsAskedBefore;
    if (cached != null) return cached;
    try {
      final bool asked =
          await DatabaseService.instance.readMeta(kSmsAccessAskedKey) == '1';
      _smsAskedBefore = asked;
      return asked;
    } catch (error) {
      debugPrint('SMS permission flag unreadable: $error');
      return true;
    }
  }

  /// حوار السؤال: سطر واحد يقول الإذن ده لمين، وزرار واضح للرفض.
  Widget _smsAccessDialog() {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        key: const Key('sms-access-dialog'),
        title: const Text(SmsAccessText.dialogTitle),
        content: const Text(SmsAccessText.dialogBody),
        actions: <Widget>[
          TextButton(
            key: const Key('sms-access-not-now'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text(SmsAccessText.notNow),
          ),
          FilledButton(
            key: const Key('sms-access-allow'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(SmsAccessText.allow),
          ),
        ],
      ),
    );
  }

  /// بيطلب الإذن، ولو اتفعّل بيستورد اللي وصل وهو مقفول على طول.
  Future<void> _requestSmsAccess() async {
    final SmsAccess access = await SmsAccessGateway.ask();
    if (!mounted) return;
    setState(() => _smsAccess = access);
    if (access.isGranted) {
      // الرسايل اللي وصلت والإذن ناقص ماقريتش؛ بنقراها دلوقتي بدل ما نستنى
      // إعادة فتح التطبيق.
      await _drainNativeSmsInbox();
      await _catchUpInboxOnStartup();
      await _refreshData();
      if (!mounted) return;
      _showSnack(SmsAccessText.grantedSnack);
      return;
    }
    if (access.isMissing) {
      _showSnack(access == SmsAccess.permanentlyDenied
          ? SmsAccessText.rowBodyBlocked
          : SmsAccessText.stillDenied);
    }
  }

  Future<void> _onSmsAccessRowTap() async {
    final SmsAccessPrompt prompt =
        SmsAccessPrompt(access: _smsAccess, askedBefore: true);
    if (prompt.tapOpensSettings) {
      bool opened = false;
      try {
        opened = await SmsAccessGateway.openSettings();
      } catch (error) {
        debugPrint('Opening app settings failed: $error');
      }
      if (!opened && mounted) _showSnack(SmsAccessText.settingsNotOpened);
      return;
    }
    await _requestSmsAccess();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// صف الرئيسية: بيقول إن الرسايل مش بتتقرا طول ما الإذن ناقص، وبيسيب طريق
  /// للتفعيل. مابيتشالش بالدوس عليه — الصف ده هو الطريق الوحيد بعد «مش دلوقتي».
  Widget _smsAccessRow() {
    final SmsAccessPrompt prompt =
        SmsAccessPrompt(access: _smsAccess, askedBefore: true);
    if (!prompt.showHomeRow) return const SizedBox.shrink();
    final bool blocked = prompt.tapOpensSettings;
    final Color accent =
        blocked ? AppColors.debit(context) : const Color(0xFFF59E0B);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        // حدّ بلون التنبيه: الصف مش صف عادي في القايمة، ولازم يبان على
        // الخلفية الفاتحة من غير ظل تقيل.
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: accent.withOpacity(0.35)),
        ),
        child: InkWell(
          key: const Key('sms-access-row'),
          borderRadius: BorderRadius.circular(16),
          onTap: _onSmsAccessRowTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    blocked ? Icons.lock_outline : Icons.sms_failed_outlined,
                    color: accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        blocked
                            ? SmsAccessText.rowTitleBlocked
                            : SmsAccessText.rowTitleDenied,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        blocked
                            ? SmsAccessText.rowBodyBlocked
                            : SmsAccessText.rowBodyDenied,
                        style: TextStyle(
                          color: AppColors.secondaryText(context),
                          fontSize: 11,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(AppIcons.caretLeft,
                    color: AppColors.secondaryText(context), size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// مطابقة تنبيهات التجديد مع الاشتراكات المحفوظة عند فتح التطبيق.
  ///
  /// الجدولة بعد إعادة التشغيل بيتولّاها النظام (ScheduledNotificationBoot
  /// Receiver في البلجن)، والمطابقة دي هي الشبكة التانية: اشتراك اتوقف أو
  /// اتشال والتنبيه بتاعه لسه مجدول بيتمسح هنا. فشلها مايوقفش فتح التطبيق،
  /// والتنبيهات حاجة إضافية على السجل مش أساس.
  Future<void> _reconcileSubscriptionReminders() async {
    try {
      final List<Map<String, dynamic>> subs =
          await DatabaseService.instance.savedSubscriptions();
      await reconcileSubscriptionReminders(subs);
    } catch (error) {
      debugPrint('REMINDER_STARTUP_FAILED >>> $error');
    }
  }

  /// تحميل تصنيفات المستخدم في الذاكرة عشان `categoryFor` يعرفها في كل شاشة.
  Future<void> _loadCustomCategories() async {
    try {
      final List<Map<String, dynamic>> rows =
          await DatabaseService.instance.customCategories();
      setCustomCategories(<AppCategory>[
        for (final Map<String, dynamic> row in rows)
          AppCategory(
            id: 'custom_${row['id']}',
            nameAr: (row['name'] ?? '').toString(),
            nameEn: (row['name'] ?? '').toString(),
            icon: AppIcons.tag,
            color: const Color(0xFF64748B),
            parent: row['parent']?.toString(),
            matches: <String>[(row['name'] ?? '').toString()],
          ),
      ]);
    } catch (_) {
      // قاعدة بيانات قديمة أو مقفولة: المنتقي بيشتغل بالتصنيفات الافتراضية.
    }
  }

  /// اسم تصنيف مستخدم بالفعل — سواء من الافتراضيين أو من تصنيفات المستخدم.
  /// بنمنعه بدل ما نسمح إنه يغطي تصنيف موجود من غير ما حد يشوف.
  bool _categoryNameTaken(String name) {
    final String n = name.trim().toLowerCase();
    if (n.isEmpty) return false;
    for (final AppCategory c in kAllCategories) {
      if (c.nameAr.trim().toLowerCase() == n ||
          c.nameEn.trim().toLowerCase() == n) {
        return true;
      }
    }
    return false;
  }

  /// صف «+ تصنيف جديد» في المنتقي: بيسأل عن الاسم، بيحفظه، وبيرجّعه مختار.
  Future<AppCategory?> _createCategoryFromPicker() async {
    final TextEditingController controller = TextEditingController();
    String? error;
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) {
          void submit() {
            final String clean = controller.text.trim();
            if (clean.isEmpty) {
              setDialogState(() => error = 'اكتب اسم للتصنيف');
              return;
            }
            if (_categoryNameTaken(clean)) {
              setDialogState(() => error = 'الاسم مستخدم');
              return;
            }
            Navigator.pop(context, clean);
          }

          return AlertDialog(
            title: const Text('تصنيف جديد'),
            content: TextField(
              key: const Key('new-category-name'),
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'اسم التصنيف',
                errorText: error,
              ),
              onSubmitted: (String value) => submit(),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                key: const Key('new-category-save'),
                onPressed: submit,
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );
    final String clean = (name ?? '').trim();
    if (clean.isEmpty) return null;
    await DatabaseService.instance.addCustomCategory(clean);
    await _loadCustomCategories();
    return categoryById('custom_${kCustomCategories.first.id.replaceAll('custom_', '')}');
  }

  Future<int> _drainNativeSmsInbox() async {
    const channel = MethodChannel('smart_wallet/sms_inbox');
    // A previous interrupted batch is retried before any newer batch. The loop
    // itself lives in sms_inbox.dart so its failure behaviour is unit tested.
    final result = await drainInbox(
      take: () => channel.invokeMethod<String>('takeInbox'),
      acknowledge: () async =>
          await channel.invokeMethod<bool>('ackInbox') == true,
      importSms: (InboxSms message) =>
          DatabaseService.instance.importSms(
        message.sender,
        message.body,
        receivedAt: DateTime.tryParse(message.receivedAt),
      ),
      // رسالة المحلّل رفضها بتتحفظ قبل ما الدفعة تتفك: من غير كده الرسالة
      // الواحدة اللي مش مقروءة بتحبس الطابور كله، لأن الملف المنتظر هو
      // النسخة الوحيدة وكل فتح بياخده تاني، والرسايل اللي بتوصل بعده عمرها
      // ما تتاخد أصلاً. والرقم اللي بيرجع من المعالج هو اللي بيقرر: لو رسالة
      // واحدة مالهاش نسخة، الدفعة بتفضل على الجهاز.
      quarantine: (List<InboxSms> rejected) =>
          DatabaseService.instance.quarantineRejectedMessages(rejected),
    );
    if (result.malformed > 0) {
      // سجل مالهوش نص أصلاً: مفيش رسالة بتضيع، بس العدد بيتقال بدل ما السطر
      // يختفي في صمت.
      debugPrint('SMS inbox skipped ${result.malformed} record(s) with no body');
    }
    final bool batchKept = result.error != null || result.stoppedOnAckFailure;
    if (result.hasRejected) {
      // اللي بيتطبع هو اللي اتخزن فعلاً، والجملة التانية بتقول الدفعة فين.
      // السطر القديم كان بيقول «اتنقلت للمراجعة» حتى لما مفيش حاجة اتخزنت.
      debugPrint('SMS inbox stored ${result.quarantined} of '
          '${result.rejected.length} unreadable message(s) for review; '
          '${batchKept ? 'batch stays on disk for the next pass' : 'batch released'}: '
          '${result.rejected.map((InboxSms m) => m.sender).join(', ')}');
      if (result.quarantined > 0 && mounted) {
        final int pending = await DatabaseService.instance.pendingReviewCount();
        if (mounted) setState(() => reviewCount = pending);
      }
    }
    if (result.error != null) {
      // Keep the pending batch on disk so it can be retried next launch.
      debugPrint('Native SMS inbox sync failed: ${result.error}');
    } else if (!result.hasRejected && result.stoppedOnAckFailure) {
      debugPrint('SMS inbox batch was not acknowledged; it stays on disk');
    }
    return result.saved;
  }

  /// Imports bank SMS that arrived since the last launch and are not in the
  /// database yet.
  ///
  /// Android delivers no SMS_RECEIVED broadcast to a package that was
  /// force-stopped or has never been launched, so the durable queue never sees
  /// those messages. The system inbox still holds them, and the dedupe key
  /// stops a message the queue already imported from being stored twice.
  ///
  /// Only messages newer than the last import are taken. On a fresh install
  /// the floor is the install time, so a message that arrives between install
  /// and the first open is still imported; after an in-app wipe the floor is
  /// the wipe, so the old inbox cannot come back. Either way the older inbox is
  /// the archive: it stays behind «استيراد من الرسايل القديمة».
  Future<void> _catchUpInboxOnStartup() async {
    try {
      // نفس مصدر الحالة اللي الشاشة بتقرا منه، عشان الاستيراد والصف ما
      // يتناقضوش في نفس اللحظة.
      final SmsAccess access = await SmsAccessGateway.read();
      if (!access.isGranted) {
        // Worth a line: without it the inbox catch-up silently does nothing,
        // which looks exactly like "the message was never imported".
        debugPrint('Startup inbox catch-up skipped: sms permission is $access');
        return;
      }
      final InboxImportSummary summary =
          await _inboxImporter().importNewSinceLastRun();
      if (summary.firstRun) {
        debugPrint('Startup inbox catch-up: first launch on this install, '
            'imported ${summary.saved} message(s) that arrived after install, '
            'left ${summary.skippedOld} older one(s) behind the manual import');
        return;
      }
      debugPrint('Startup inbox catch-up scanned ${summary.scanned} inbox SMS, '
          'imported ${summary.saved}, duplicates ${summary.duplicates}, '
          'not bank ${summary.notBank}, older than last import '
          '${summary.skippedOld}');
    } catch (error) {
      debugPrint('Startup inbox catch-up failed: $error');
    }
  }

  InboxBacklogImporter _inboxImporter() => InboxBacklogImporter(
        store: DatabaseService.instance,
        source: const _SystemInboxSource(),
        firstInstallTime: _firstInstallTime,
      );

  /// وقت أول تثبيت التطبيق على الجهاز، من PackageManager. أول فتح بيستخدمه
  /// كأرضية للاستيراد: رسالة وصلت بعد التثبيت جديدة، واللي قبله أرشيف.
  /// لو النظام ماعطاش الرقم، بنرجع null والفتح الأول بيسيب الصندوق أرشيف.
  Future<DateTime?> _firstInstallTime() async {
    try {
      const MethodChannel channel = MethodChannel('smart_wallet/sms_inbox');
      final int? millis = await channel.invokeMethod<int>('firstInstallTime');
      if (millis == null || millis <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(millis);
    } catch (error) {
      debugPrint('Install time unavailable: $error');
      return null;
    }
  }

  Future<void> _monitorConnectivity() async {
    final connectivity = Connectivity();
    final result = await connectivity.checkConnectivity();
    if (!mounted) return;
    setState(() => isOnline = !result.contains(ConnectivityResult.none));

    // Avoid retaining duplicate listeners if connectivity monitoring is
    // initialized more than once during this State's lifetime.
    await _connectivitySubscription?.cancel();
    if (!mounted) return;
    _connectivitySubscription =
        connectivity.onConnectivityChanged.listen((List<ConnectivityResult> results) {
      if (mounted) {
        setState(() => isOnline = !results.contains(ConnectivityResult.none));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!shouldDrainInboxOnLifecycle(state)) {
      _stopInboxPolling();
      return;
    }
    // الإذن ممكن يتغيّر وإحنا بره التطبيق (المستخدم فعّله أو شاله من
    // الإعدادات)، فالرجوع بيقرا الحالة من جديد.
    unawaited(_refreshSmsAccessOnResume());
    // The receiver wrote the message to the queue while the app was open; import
    // it now and refresh, so it never needs a restart to appear.
    // الاستيراد الأول، وبعده فحص النسخة: الاتنين بيقروا من نفس القاعدة،
    // والتوازي بينهم بيخلي واحد يستنى قفل القاعدة بمؤقت.
    unawaited(_importQueuedSms().then((_) => _maybeRunAutoBackup()));
    _startInboxPolling();
  }

  /// بيرجع من الخلفية: لو الإذن اتفعّل وإحنا بره، بيستورد اللي فات على طول.
  Future<void> _refreshSmsAccessOnResume() async {
    final bool wasGranted = _smsAccess.isGranted;
    await _loadSmsAccess();
    if (!mounted || wasGranted || !_smsAccess.isGranted) return;
    await _drainNativeSmsInbox();
    await _catchUpInboxOnStartup();
    await _refreshData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.lock.removeListener(_onLockChanged);
    unawaited(_inboxEventsSubscription?.cancel());
    _homeScroll.dispose();
    _inboxEventsSubscription = null;
    _inboxPoller.close();
    unawaited(_connectivitySubscription?.cancel());
    _connectivitySubscription = null;
    super.dispose();
  }

  /// أول يوم في نافذة الحركات اللي الرقم بيتحسب منها: ٦٠ يوم ورا، أطول من
  /// عيّنة المعدل (٣٠) ومن أطول دورة مرتب (٣١) بهامش.
  static DateTime _moneyWindowStart() {
    final DateTime now = moneyTruthNow();
    return DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 60));
  }

  /// بيعيد حساب «تقدر تصرف النهاردة» وتوقع آخر الشهر والمسار من الحالة.
  ///
  /// بيتنادى جوّه `setState` عن قصد: الشاشة بترسم القيم الجديدة في نفس
  /// الدورة، ومفيش لحظة بتعرض فيها رقم قديم مع بيانات جديدة.
  void _recomputeMoneyTruth() {
    final DateTime now = moneyTruthNow();
    _spendToday = spendToday(
      accounts: accounts,
      transactions: _moneyTxs,
      plans: _plans,
      subscriptions: _moneySubs,
      paydayDay: _paydayDay,
      now: now,
    );
    _monthEnd = monthEndProjection(
      accounts: accounts,
      transactions: _moneyTxs,
      plans: _plans,
      subscriptions: _moneySubs,
      now: now,
    );
    _balancePath = balancePath(
      accounts: accounts,
      transactions: _moneyTxs,
      plans: _plans,
      subscriptions: _moneySubs,
      now: now,
    );
  }

  /// شيت «الرقم ده جاي منين»، ومنه لمسار الرصيد.
  Future<void> _explainSpendToday() async {
    final SpendToday? data = _spendToday;
    if (data == null) return;
    await showSpendTodaySheet(
      context,
      data: data,
      monthEnd: _monthEnd,
      onOpenPath: _openBalancePath,
    );
  }

  /// مسار الرصيد ٤٥ يوم. لو المسار لسه ما اتحسبش (أول فتحة قبل التحميل)،
  /// مابنفتحش صفحة فاضية.
  void _openBalancePath() {
    final BalancePath? path = _balancePath;
    final MonthEndProjection? end = _monthEnd;
    if (path == null || end == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BalancePathPage(
        path: path,
        monthEnd: end,
        incomeReminders: LocalIncomeReminderScheduler(),
      ),
    ));
  }

  /// تعديل يوم المرتب من الإعدادات.
  ///
  /// الافتراضي «مش محدد» مش ١ ولا ٢٥: التطبيق مش عنده طريقة يعرف يوم مرتب
  /// حد، ويوم مخمّن بيخلي العدّاد كدب طول الشهر. المستخدم هو اللي يقوله.
  Future<void> _editPayday() async {
    final int? day = await showDialog<int>(
      context: context,
      builder: (BuildContext context) =>
          PaydayDialog(initialDay: _paydayDay),
    );
    if (day == null) return;
    await DatabaseService.instance
        .writeMeta(kPaydayMetaKey, day <= 0 ? '' : '$day');
    if (!mounted) return;
    setState(() {
      _paydayDay = day <= 0 ? null : day;
      _recomputeMoneyTruth();
    });
  }

  Future<void> _refreshData() async {
    try {
      final loadedAccounts = await DatabaseService.instance.getAccounts();
      // كل قراءات الفتح بتتبعت مع بعض: خمس رحلات متتالية للقاعدة بيطوّلوا
      // أول شاشة من غير أي فايدة.
      final List<Object?> loaded = await Future.wait<Object?>(<Future<Object?>>[
        DatabaseService.instance.transactionsPage(
          type: _txType,
          month: _txMonth,
          accountId: _txAccount == _txUnlinkedAccount ? null : _txAccount,
          unlinkedOnly: _txAccount == _txUnlinkedAccount,
          sort: _txSort,
          // تحديث الخلفية (الطابور كل ٥ ثواني) بيعيد قراءة اللي المستخدم
          // وصله، مش صفحة واحدة: غير كده القايمة بتنط من ١٢٠ صف لـ٥٠ كل ما
          // رسالة تدخل، والسطر «لسه فيه معاملات أقدم» يرجع يظهر.
          limit: transactions.length > _txPageSize
              ? transactions.length
              : _txPageSize,
          offset: 0,
        ),
        DatabaseService.instance.transactionsCount(
          type: _txType,
          month: _txMonth,
          accountId: _txAccount == _txUnlinkedAccount ? null : _txAccount,
          unlinkedOnly: _txAccount == _txUnlinkedAccount,
        ),
        DatabaseService.instance.linkedTotals(),
        DatabaseService.instance.unlinkedTransactionsCount(),
        DatabaseService.instance.transactionMonths(),
        DatabaseService.instance.pendingReviewCount(),
        DatabaseService.instance.merchantRuleCount(),
        DatabaseService.instance.reviewSimulatedTransactions(),
        DatabaseService.instance.getInstalmentPlans(),
        DatabaseService.instance.keywordCount(),
        DatabaseService.instance.savedSubscriptions(),
        DatabaseService.instance.transactionsSince(_moneyWindowStart()),
        DatabaseService.instance.readMeta(kPaydayMetaKey),
        DatabaseService.instance.readMeta(kNavySkinMetaKey),
      ]);
      final List<Map<String, dynamic>> loadedTxs =
          loaded[0]! as List<Map<String, dynamic>>;
      final int totalNow = loaded[1]! as int;
      final int txLimit = transactions.length > _txPageSize
          ? transactions.length
          : _txPageSize;
      final Map<String, double> totals = loaded[2]! as Map<String, double>;
      final int unlinkedCountNow = loaded[3]! as int;
      final List<DateTime> monthsNow = loaded[4]! as List<DateTime>;
      final int pendingReview = loaded[5]! as int;
      final int learnedRules = loaded[6]! as int;
      final int simulatedNow =
          (loaded[7]! as SimulatedCleanupReview).total;
      final List<InstalmentPlan> plansNow =
          loaded[8]! as List<InstalmentPlan>;
      final int keywordsNow = loaded[9]! as int;
      final List<Map<String, dynamic>> subsNow =
          loaded[10]! as List<Map<String, dynamic>>;
      final List<Map<String, dynamic>> moneyTxsNow =
          loaded[11]! as List<Map<String, dynamic>>;
      final int? paydayNow = parsePaydayDay(loaded[12] as String?);
      // الثيم الكحلي محفوظ في app_meta، والقراءة بتحصل مرة واحدة بس عند
      // أول تحميل: التحديث اللي بعد كل صفحة مابيرجعش يكتب فوق اللي
      // المستخدم اختاره من السويتش (وإلا الثيم بيرجع لغامق وهو بيدوس).
      final bool navyNow = (loaded[13] as String?) == '1';
      if (!_navySkinLoaded) {
        _navySkinLoaded = true;
        kNavySkin.value = navyNow;
      }
      if (mounted) {
        setState(() {
          // الحساب اللي التصفية متعلّقة بيه ممكن يكون اتحذف. التصفية بترجع
          // «الكل» بدل ما القايمة تفضل فاضية من غير سبب ظاهر.
          if (_txAccount != null &&
              _txAccount != _txUnlinkedAccount &&
              !loadedAccounts
                  .any((Map<String, dynamic> a) => a['id'] == _txAccount)) {
            _txAccount = null;
          }
          accounts = loadedAccounts;
          transactions = loadedTxs;
          _txMorePages = loadedTxs.length >= txLimit;
          _txTotal = totalNow;
          reviewCount = pendingReview;
          rulesCount = learnedRules;
          keywordsCount = keywordsNow;
          _linkedIncome = totals['income'] ?? 0;
          _linkedExpense = totals['expense'] ?? 0;
          _unlinkedCount = unlinkedCountNow;
          _simulatedCount = simulatedNow;
          _plans = plansNow;
          _moneySubs = subsNow;
          _moneyTxs = moneyTxsNow;
          _paydayDay = paydayNow;
          _recomputeMoneyTruth();
          _txMonths = monthsNow;
          loadErrorMessage = null;
        });
      }
    } catch (e) {
      debugPrint('REFRESH_FAILED >>> $e');
      if (mounted) setState(() => loadErrorMessage = 'تعذر قراءة بياناتك المحفوظة.');
    }
  }

  /// Imports the whole system inbox, old messages included, because the user
  /// asked for it from «استيراد من الرسايل القديمة».
  ///
  /// The count it reports is what actually landed: pressing it twice adds
  /// nothing the second time, and it says so.
  Future<void> _importOldSmsInbox() async {
    if (isSyncing) return;
    final bool confirmed = await _confirmOldSmsImport();
    if (!confirmed || !mounted) return;
    setState(() => isSyncing = true);
    // من غير finally، أي استثناء من قراءة صندوق الرسائل (بيحصل على أجهزة
    // معينة) كان بيسيب أيقونة المزامنة بتلف للأبد ومن غير أي رسالة.
    try {
      // نفس مسار الإذن اللي الرئيسية بتستخدمه: مكان واحد بيسأل النظام، عشان
      // الطلب اللي من هنا كمان يحدّث الصف والشريحة.
      SmsAccess access = _smsAccess;
      if (!access.isGranted) {
        access = await SmsAccessGateway.ask();
        if (mounted) setState(() => _smsAccess = access);
      }

      if (access == SmsAccess.permanentlyDenied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('إذن قراءة الرسائل مرفوض نهائياً؛ يرجى تفعيله من إعدادات التطبيق.')),
          );
        }
        return;
      }

      if (!access.isGranted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('استيراد الرسايل القديمة محتاج إذن قراءة الرسائل.')),
          );
        }
        return;
      }

      // الطابور الداخلي الأول: رسالة وصلت والتطبيق مقفول ومكانتش في الصندوق
      // لأي سبب بتتسجل هنا، والعدّاد بيضمها للرقم اللي المستخدم بيشوفه.
      final int queued = await _drainNativeSmsInbox();
      final InboxImportSummary backlog =
          await _inboxImporter().importBacklog();
      final InboxImportSummary summary = InboxImportSummary(
        scanned: backlog.scanned,
        saved: backlog.saved + queued,
        duplicates: backlog.duplicates,
        notBank: backlog.notBank,
      );

      await _refreshData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(oldSmsImportMessage(summary))),
        );
      }
    } catch (e) {
      debugPrint('SYNC_FAILED >>> $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('فشل استيراد الرسايل القديمة. جرّب تاني، ولو المشكلة استمرت اقفل التطبيق وافتحه.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isSyncing = false);
    }
  }

  /// تأكيد قبل ما سنة رسايل تدخل السجل مرة واحدة. دوسة واحدة («استيراد»)
  /// وبعدها بيبدأ، ومكتوب فيها إن الأرصدة الحالية مش هتتغير.
  Future<bool> _confirmOldSmsImport() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('استيراد من الرسايل القديمة'),
          content: const Text(
              'هيقرا الرسائل البنكية اللي في صندوق الرسائل ويضيف اللي مش متسجل. '
              'القديم بيتضاف للسجل من غير ما يغيّر أرصدة حساباتك الحالية، '
              'والرسايل اللي بتوصل من دلوقتي بتتسجل لوحدها.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('استيراد'),
            ),
          ],
        ),
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _runMandatory1000MessagesTest() async {
    if (!kShowTestMenu) return;
    if (isRunning1000Test) return;
    setState(() => isRunning1000Test = true);
    try {
      final report = await DatabaseService.instance.runMandatory1000SmsBenchmark();
      await _refreshData();
      if (mounted) {
        showDialog<void>(
          context: context,
          builder: (context) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text('تقرير الاختبار الإلزامي (1000 رسالة)'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('إجمالي الرسائل المختبرة: ${report['total_tested']} رسالة'),
                  Text('رسائل صالحة ومحللة: ${report['parsed_valid']}'),
                  Text('رسائل مستبعدة (OTP / مرفوضة): ${report['filtered_out']}'),
                  Text('معاملات جديدة محفوظة: ${report['saved_new']}'),
                  Text('رسائل مكررة تم منعها: ${report['duplicates_ignored']}'),
                  Text('زمن التنفيذ: ${report['elapsed_ms']} مللي ثانية'),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('تمام'),
                ),
              ],
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isRunning1000Test = false);
    }
  }

  bool _simulatorCleanupRunning = false;

  Future<void> _confirmSimulatorCleanup() async {
    if (_simulatorCleanupRunning) return;
    _simulatorCleanupRunning = true;
    try {
      final db = DatabaseService.instance;
      final preview = await db.previewSimulatorCleanup();
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => SimulatorCleanupDialog(preview: preview),
      );
      if (confirmed != true || !mounted) return;
      final count = await db.applySimulatorCleanup(preview);
      if (count != null) await _refreshData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(count == null
            ? 'المعاملات اتغيّرت. راجع المعاينة تاني.'
            : 'اتحذفت $count معاملة تجريبية. الأرصدة زي ما هي.'),
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الحذف ماكملش. جرّب تاني.')),
        );
      }
    } finally {
      _simulatorCleanupRunning = false;
    }
  }

  /// تصدير الرسايل الخام: ملف بيخرج من التطبيق بإيد المستخدم.
  ///
  /// التطبيق مالوش صلاحية إنترنت، والملف بيوصل من منتقي النظام (SAF) أو شيت
  /// المشاركة. مفيش رفع هنا ولا في أي حتة تانية، ومفيش أي حاجة من غير نص
  /// الرسالة نفسها: مفيش جهات اتصال ولا معرّفات جهاز.
  Future<void> _exportRawMessages() async {
    List<RawMessage> messages;
    try {
      messages = await DatabaseService.instance.rawMessagesForExport();
    } catch (e) {
      debugPrint('RAW_EXPORT_READ_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تجهيز الرسايل. جرّب تاني.')),
      );
      return;
    }
    if (!mounted) return;
    if (messages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش رسايل محفوظة تتصدّر.')),
      );
      return;
    }

    final DateTime now = DateTime.now();
    final RawMessagesFile file = buildRawMessagesFile(
      messages,
      appVersion: appVersion.label,
      exportedAt: now,
    );
    final int simulated =
        messages.where((RawMessage m) => m.simulated).length;
    final String sizeText = file.byteCount < 1024 * 1024
        ? '${(file.byteCount / 1024).ceil()} كيلوبايت'
        : '${(file.byteCount / (1024 * 1024)).toStringAsFixed(1)} ميجابايت';
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        key: const Key('raw-export-dialog'),
        title: const Text('تصدير الرسايل الخام'),
        content: Text(
            '${arabicCounted(file.messageCount, one: 'رسالة', two: 'رسالتان', few: 'رسائل', many: 'رسالة')} (منهم $simulated من المحاكاة) في '
            '${file.parts.length == 1 ? 'ملف واحد' : '${file.parts.length} ملفات'}، '
            'حوالي $sizeText.\n\n'
            'الملف بيتحفظ على جهازك، والتطبيق مابيرفعوش ولا بيبعته لحاجة. '
            'إنت اللي تبعته.'),
        actions: <Widget>[
          TextButton(
            key: const Key('raw-export-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('raw-export-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(file.parts.length == 1 ? 'احفظ الملف' : 'جهّز الملفات'),
          ),
        ],
      ),
    );
    if (go != true) return;

    try {
      if (file.parts.length == 1) {
        final String name = rawMessagesFileName(1, 1, now);
        final String? savedPath = await FilePicker.platform.saveFile(
          dialogTitle: 'احفظ ملف الرسايل',
          fileName: name,
          type: FileType.any,
          bytes: Uint8List.fromList(utf8.encode(file.parts.first)),
        );
        if (savedPath == null) return; // المستخدم قفل النافذة من غير ما يحفظ.
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'خرجت ${arabicCounted(file.messageCount, one: 'رسالة', two: 'رسالتان', few: 'رسائل', many: 'رسالة')} في «$name». التطبيق مابعتش حاجة.')),
        );
        return;
      }

      // الملف كبير: بيتقسّم أجزاء، وكلها بتخرج مع بعض في شيت المشاركة.
      final Directory dir =
          await Directory.systemTemp.createTemp('raw-messages');
      final List<XFile> files = <XFile>[];
      for (var i = 0; i < file.parts.length; i++) {
        final File part = File(p.join(
            dir.path, rawMessagesFileName(i + 1, file.parts.length, now)));
        await part.writeAsString(file.parts[i], flush: true);
        files.add(XFile(part.path, mimeType: 'application/x-ndjson'));
      }
      await Share.shareXFiles(files, subject: 'الرسايل الخام');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'خرجت ${arabicCounted(file.messageCount, one: 'رسالة', two: 'رسالتان', few: 'رسائل', many: 'رسالة')} في ${file.parts.length} ملفات. التطبيق مابعتش حاجة.')),
      );
    } catch (e) {
      debugPrint('RAW_EXPORT_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر حفظ الملف. جرّب تاني.')),
      );
    }
  }

  /// حفظ النسخة الاحتياطية في ملف يختار المستخدم مكانه (منتقي النظام)، عشان
  /// تفضل معاه بعد إعادة تثبيت التطبيق. مفيش أي صلاحية إضافية: منتقي النظام
  /// (SAF) هو اللي بيمنح الوصول للملف المختار بس.
  Future<void> _exportBackupToFile() async {
    try {
      final Uint8List backup = await DatabaseService.instance.exportBackupArchive();
      final DateTime now = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final String fileName =
          'smart-wallet-backup-${now.year}-${two(now.month)}-${two(now.day)}.zip';
      final String? savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'احفظ النسخة الاحتياطية',
        fileName: fileName,
        type: FileType.any,
        bytes: backup,
      );
      if (savedPath == null) return; // المستخدم قفل النافذة من غير ما يحفظ.
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'اتحفظت النسخة الاحتياطية في «$fileName». احتفظ بالملف في مكان تقدر توصله بعد إعادة التثبيت.')),
      );
    } on WalletBackupPhotoError catch (e) {
      debugPrint('BACKUP_SAVE_PHOTO_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('النسخة ما اتحفظتش: فيه مشكلة في ملفات صور الفواتير أو حجم النسخة.')));
    } catch (e) {
      debugPrint('BACKUP_SAVE_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر حفظ ملف النسخة الاحتياطية. جرّب تاني.')),
      );
    }
  }

  /// استعادة النسخة الاحتياطية من ملف اختاره المستخدم.
  Future<void> _restoreBackupFromFile() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        dialogTitle: 'اختار ملف النسخة الاحتياطية',
        type: FileType.any,
        withData: false,
      );
      if (result == null || result.files.isEmpty) return; // اتلغى الاختيار.
      final PlatformFile picked = result.files.first;
      if (picked.size > maxWalletBackupBytes) {
        throw const FormatException('Backup is too large');
      }
      final Uint8List content;
      if (picked.bytes != null) {
        content = picked.bytes!;
      } else if (picked.path != null) {
        final file = File(picked.path!);
        if (await file.length() > maxWalletBackupBytes) {
          throw const FormatException('Backup is too large');
        }
        content = await file.readAsBytes();
      } else {
        throw const FormatException('الملف مش مقروء');
      }
      await DatabaseService.instance.restoreBackupBytes(content);
      await _refreshData();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('تمت استعادة النسخة. البيانات المطابقة ما اتكررتش.')));
    } on WalletBackupConflict catch (e) {
      debugPrint('BACKUP_RESTORE_CONFLICT >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('النسخة بتتعارض مع بيانات موجودة. ولا سجل اتغيّر.')));
    } on WalletBackupPhotoError catch (e) {
      debugPrint('BACKUP_RESTORE_PHOTO_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('الاستعادة وقفت بسبب صور فواتير ناقصة أو غير صالحة. ولا سجل اتغيّر.')));
    } on FormatException catch (e) {
      debugPrint('BACKUP_RESTORE_BAD_FILE >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('الملف ده مش نسخة احتياطية صالحة للتطبيق.')),
      );
    } catch (e) {
      debugPrint('BACKUP_RESTORE_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر استرداد النسخة الاحتياطية. جرّب تاني.')),
      );
    }
  }

  void _showBackupRestoreModal() {
    final restoreController = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            top: 24,
            left: 20,
            right: 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('النسخ الاحتياطي والاستعادة',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  'الملف فيه بيانات المحفظة وصور الفواتير. خليه في مكان آمن. '
                  'تقدر تستعيده على تثبيت جديد، أو لو البيانات الموجودة مطابقة للنسخة.',
                  style: TextStyle(color: AppColors.secondaryText(context), fontSize: 12),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _exportBackupToFile,
                    icon: const Icon(AppIcons.cloudArrowUp),
                    label: const Text('حفظ نسخة كاملة (ZIP)'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF10B981)),
                    ),
                    onPressed: _restoreBackupFromFile,
                    icon: const Icon(AppIcons.arrowDown),
                    label: const Text('استعادة من ملف (ZIP أو JSON)'),
                  ),
                ),
                const SizedBox(height: 18),
                Text('معاك نسخة JSON قديمة؟ تقدر تلصقها هنا:',
                    style: TextStyle(
                        color: AppColors.secondaryText(context), fontSize: 12)),
                const SizedBox(height: 8),
                TextField(
                  controller: restoreController,
                  maxLines: 3,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'كود JSON القديم',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF10B981)),
                    ),
                    onPressed: () async {
                      if (restoreController.text.trim().isNotEmpty) {
                        try {
                          await DatabaseService.instance.restoreBackupJson(restoreController.text.trim());
                          await _refreshData();
                          if (mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تمت استعادة النسخة. البيانات المطابقة ما اتكررتش.')),
                            );
                          }
                        } on WalletBackupConflict {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                content: Text('النسخة بتتعارض مع بيانات موجودة. ولا سجل اتغيّر.')));
                          }
                        } on WalletBackupPhotoError {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                content: Text('اختار ملف ZIP عشان تستعيد صور الفواتير.')));
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('صيغة النسخة الاحتياطية غير صحيحة.')),
                            );
                          }
                        }
                      }
                    },
                    icon: Icon(AppIcons.arrowUDownLeft, color: AppColors.credit(context)),
                    label: Text('استعادة النسخة القديمة',
                        style: TextStyle(color: AppColors.credit(context), fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showSmsSimulatorModal() {
    // مفيش أي طريق للمحاكي في نسخة release: الزر نفسه kShowTestMenu، والده حزام
    // تاني لو حد نادى الدالة من مكان تاني.
    if (!kShowTestMenu) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          initialChildSize: 0.75,
          maxChildSize: 0.9,
          minChildSize: 0.5,
          expand: false,
          builder: (context, scrollController) => Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('مُحاكي رسائل البنوك والمحافظ (14 سيناريو واقعي)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          // حسابات تجريبية للتطوير بس: ممنوعة تماماً في release.
                          if (kDebugMode && accounts.isEmpty) {
                            await DatabaseService.instance.addAccount(
                              bankName: 'البنك التجاري الدولي - CIB',
                              accountType: 'credit_card',
                              last4: '6520',
                              initialBalance: 47700.00,
                            );
                            await DatabaseService.instance.addAccount(
                              bankName: 'البنك الأهلي المصري - NBE',
                              accountType: 'debit_card',
                              last4: benchmarkAccountSuffixes['NBE']!,
                              initialBalance: 28450.00,
                            );
                            await DatabaseService.instance.addAccount(
                              bankName: 'بنك مصر - Banque Misr',
                              accountType: 'bank_account',
                              last4: '3091',
                              initialBalance: 14200.00,
                            );
                            await DatabaseService.instance.addAccount(
                              bankName: 'فودافون كاش - VF-Cash',
                              accountType: 'wallet',
                              last4: '5678',
                              initialBalance: 1499.00,
                            );
                          }
                          int count = 0;
                          for (var item in allTestMessages) {
                            bool ok = await DatabaseService.instance._simulateSms(
                              item['sender']!,
                              item['sms']!,
                            );
                            if (ok) count++;
                          }
                          await _refreshData();
                          if (mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('تم تنفيذ $count معاملة صالحة وتجاهل المرفوضة و OTP!')),
                            );
                          }
                        },
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('تشغيل الكل دفعة واحدة'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'حذف معاملات المحاكاة الآمنة',
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                      onPressed: _confirmSimulatorCleanup,
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: allTestMessages.length,
                    itemBuilder: (context, index) {
                      final item = allTestMessages[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(item['label']!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          subtitle: MessageBodyText(item['sms']!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11)),
                          trailing: const Icon(Icons.send, color: Color(0xFF10B981), size: 20),
                          onTap: () async {
                            bool saved = await DatabaseService.instance._simulateSms(
                              item['sender']!,
                              item['sms']!,
                            );
                            await _refreshData();
                            if (mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(saved
                                      ? 'تم تسجيل العملية وتحديث الرصيد بنجاح!'
                                      : 'تم تجاهل الرسالة (مرفوضة أو OTP أو مكررة).'),
                                ),
                              );
                            }
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAddCardDialog() {
    // الاسم الافتراضي من السجل، بنفس الشكل اللي المنتقي بيرجّعه — «CIB»
    // لوحدها كانت بتكتب اسم مش موجود في السجل بعد ما الاسم بقى «... - مصر (CIB)».
    String selectedBank = bankEntryLabel(bankEntryFor('CIB')!);
    String selectedType = 'credit_card';
    // كتابات الحساب: كل كتابة بتتسجل شيب فوق المربع، والمربع بيفضل سطر واحد
    // مستني اللي بعدها. الترتيب محفوظ، وأول كتابة هي اللي بتتحفظ في العمود
    // القديم `accounts.last4`.
    final List<String> tails = <String>[];
    String? tailError;
    final TextEditingController tailInputController = TextEditingController();
    final TextEditingController balanceController = TextEditingController();
    final TextEditingController limitController = TextEditingController();
    final TextEditingController walletNumberController = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) =>
            Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            top: 24,
            left: 20,
            right: 20,
          ),
          // الشيت بقى بيطول مع كل كتابة بتتضاف، فلازم يتسحب: عمود مش متسحب
          // بيطلع شريط أوڤرفلو على الأجهزة القصيرة.
          child: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setSheetState) {
                // إضافة كتابة: بتتفحص قبل ما تبقى شيب، فاللي بيتسجل سليم
                // دايمًا، والخطأ بيظهر تحت المربع اللي اتكتب فيه.
                void addTail() {
                  // اللي بيتكتب ممكن يكون الرقم كامل (لصق)، والمقصود آخر
                  // أربع خانات منه. القص هنا، مش في الخانة.
                  final String raw =
                      trailingLast4(tailInputController.text.trim());
                  final TailIssue? issue = tailIssue(raw);
                  if (issue != null) {
                    setSheetState(() => tailError = tailIssueMessage(issue));
                    return;
                  }
                  final String normalized = normalizeAccountTail(raw);
                  if (tails.contains(normalized)) {
                    setSheetState(() => tailError = 'الكتابة دي مضافة فوق');
                    return;
                  }
                  if (tails.length >= kMaxAccountTails) {
                    setSheetState(
                        () => tailError = 'الحد $kMaxAccountTails كتابات للحساب');
                    return;
                  }
                  // الكتابة اللي بتشبه حساب تاني مابتترفضش: صاحب الحساب هو
                  // اللي بيوصف حسابه، والتصادم بيتحل وقت الرسالة في قايمة
                  // المراجعة.
                  setSheetState(() {
                    tails.add(normalized);
                    tailInputController.clear();
                    tailError = null;
                  });
                }

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('إضافة حساب أو بطاقة بنكية',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    // القائمة الكاملة من سجل البنك المركزي (37 بنك) مع لوجو
                    // لكل واحد، بدل القائمة القصيرة اللي كانت بتعرض 6.
                    InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () async {
                        final BankEntry? picked = await showBankPicker(context);
                        if (picked == null) return;
                        setSheetState(
                            () => selectedBank = bankEntryLabel(picked));
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'البنك أو المحفظة',
                          border: OutlineInputBorder(),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                selectedBank.isEmpty
                                    ? 'اختر البنك'
                                    : selectedBank,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: selectedBank.isEmpty
                                      ? AppColors.secondaryText(context)
                                      : null,
                                ),
                              ),
                            ),
                            Icon(Icons.arrow_drop_down,
                                color: AppColors.secondaryText(context)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // النوع خمسة اختيارات منفصلة: «حساب بنكي جاري / توفير»
                    // كان اختيار واحد بمعنيين.
                    Text(
                      'نوع الحساب أو البطاقة',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final AccountTypeOption option in kAccountTypes)
                          _AccountTypeChip(
                            key: Key('account-type-${option.value}'),
                            label: option.label,
                            selected: selectedType == option.value,
                            onTap: () => setSheetState(
                                () => selectedType = option.value),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'أرقام الحساب في رسائل البنك',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    // الكتابات المسجّلة فوق المربع، كل واحدة ليها ×.
                    if (tails.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            for (int i = 0; i < tails.length; i++)
                              _TailChip(
                                key: Key('account-tail-chip-$i'),
                                label: tails[i],
                                onRemove: () => setSheetState(() {
                                  tails.removeAt(i);
                                  tailError = null;
                                }),
                              ),
                          ],
                        ),
                      ),
                    TextField(
                      key: const Key('account-tail-input'),
                      controller: tailInputController,
                      keyboardType: TextInputType.text,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (String _) => addTail(),
                      decoration: InputDecoration(
                        // العنوان من غير مثال: المثال مكانه الـhint جوّه
                        // الخانة، وواحد بس. قبل كده كان «(مثال: 6520 أو
                        // x007)» في العنوان، والاتنين بيتقروا كقيمة مكتوبة.
                        labelText: 'آخر أرقام الحساب',
                        // الـhint ديكور: مابيدخلش الـcontroller ومابيتحفظش.
                        hintText: kAccountTailExample,
                        // الباهت هو اللي بيفرّق الديكور عن اللي المستخدم كتبه.
                        hintStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.normal,
                          color: AppColors.secondaryText(context)
                              .withOpacity(0.55),
                        ),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        errorText: tailError,
                        errorMaxLines: 2,
                        counterText: '',
                        // الإضافة جوّه الخانة: الكتابة بتتحول شيب فوقها
                        // والمربع بيفضل سطر واحد.
                        suffixIcon: IconButton(
                          key: const Key('account-tail-add'),
                          tooltip: 'سجّل الكتابة دي',
                          icon: const Icon(Icons.add_circle_outline,
                              size: 20, color: Color(0xFF10B981)),
                          onPressed: tails.length >= kMaxAccountTails
                              ? null
                              : addTail,
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${tails.length} من $kMaxAccountTails',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.secondaryText(context),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // الجملة دي بتوصف اللي الكود بيعمله دلوقتي: الكتابات
                        // بتتحفظ كلها، والمطابقة بتستخدمها كلها.
                        Expanded(
                          child: Text(
                            'X معناها خانة مقنّعة. التطبيق بيسجّل كل الكتابات وبيطابق بيها كلها.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.secondaryText(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (selectedType == 'wallet') ...<Widget>[
                      TextField(
                        key: const Key('account-wallet-number'),
                        controller: walletNumberController,
                        keyboardType: TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        onChanged: (_) => setSheetState(() {}),
                        decoration: InputDecoration(
                          labelText: 'رقم المحفظة (مثال: 01012345678)',
                          helperText: normalizeWalletNumber(
                                      walletNumberController.text)
                                  .isEmpty
                              ? 'الرقم ده هو اللي بيربط رسايل المحفظة بالحساب، والذيل بيتحسب منه.'
                              : 'هيتحفظ: ${trailingLast4(walletNumberController.text)}',
                          helperMaxLines: 2,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    // الرصيد في كل الأنواع، بما فيهم الكارت: رصيد الكارت هو
                    // اللي عليه، مش المتاح. المتاح بيتحسب تحت ومابيتكتبش.
                    TextField(
                      key: const Key('account-money'),
                      controller: balanceController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: accountBalanceLabel(selectedType),
                        helperText: accountBalanceHelper(selectedType),
                        helperMaxLines: 2,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    if (isCreditCard(selectedType)) ...<Widget>[
                      const SizedBox(height: 8),
                      TextField(
                        key: const Key('account-credit-limit'),
                        controller: limitController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'الحد الائتماني',
                          helperText: 'أقصى حد البنك اداهولك',
                          helperMaxLines: 2,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _CreditAvailableLine(
                        balance: balanceController,
                        limit: limitController,
                      ),
                    ],
                    // سطر «المتاح للاستخدام» مش ملزوق في الزرار: ٢٤ مسافة
                    // تحته، فالزرار مايبقاش على حرف الشيت.
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () async {
                          final bool isWallet = selectedType == 'wallet';
                          final String typedWallet =
                              walletNumberController.text.trim();
                          if (isWallet &&
                              normalizeWalletNumber(typedWallet).length < 9) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'رقم المحفظة لازم يكون رقم كامل، زي 01012345678.')),
                            );
                            return;
                          }
                          // المحفظة بتتعرف برقمها: الذيل بيتحسب من آخر أربع
                          // أرقام فيه. لو المستخدم سجّل كتابة بنفسه، بنسيبها.
                          if (isWallet && tails.isEmpty) {
                            setSheetState(() =>
                                tails.add(trailingLast4(typedWallet)));
                          }
                          if (tails.isEmpty) {
                            // مفيش كتابة: الخطأ تحت المربع اللي بيتكتب فيه.
                            setSheetState(() =>
                                tailError = tailIssueMessage(TailIssue.empty));
                            return;
                          }
                          final double? typed =
                              parseMoneyInput(balanceController.text);
                          if (typed == null &&
                              balanceController.text.trim().isNotEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'الرصيد لازم يكون رقم، زي 12500 أو 12,500.00.')),
                            );
                            return;
                          }
                          double? typedLimit;
                          if (isCreditCard(selectedType)) {
                            typedLimit = parseMoneyInput(limitController.text);
                            if (typedLimit == null &&
                                limitController.text.trim().isNotEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'الحد الائتماني لازم يكون رقم، زي 50000 أو 50,000.00.')),
                              );
                              return;
                            }
                          }
                          await DatabaseService.instance.addAccount(
                            bankName: selectedBank,
                            accountType: selectedType,
                            last4: tails.first,
                            initialBalance: typed ?? 0.0,
                            walletNumber:
                                walletNumberController.text.trim().isEmpty
                                    ? null
                                    : walletNumberController.text.trim(),
                            creditLimit: typedLimit,
                            tails: tails,
                          );
                          await _refreshData();
                          if (mounted) Navigator.pop(context);
                        },
                        child: const Text('حفظ وتفعيل الربط التلقائي',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      ),
    );
  }

  /// The card's theme, from the one table.
  ///
  /// `bank_name` is free text the user typed, so it goes through
  /// [bankThemeIdFor] first, which asks the register. A name nothing recognises
  /// keeps the neutral fallback instead of being given a bank's colours it
  /// never had: a purple card for an unnamed account read as if the app knew
  /// which bank it was.
  BankCardTheme _cardThemeFor(Map<String, dynamic> card) => cardThemeFor(
      bankThemeIdFor((card['bank_name'] ?? '').toString()));

  String _getCardTypeLabel(String type) {
    switch (type) {
      case 'credit_card':
        return 'بطاقة ائتمان Titanium';
      case 'debit_card':
        return 'بطاقة خصم مباشر Platinum';
      case 'wallet':
        return 'محفظة إلكترونية';
      case 'bank_current':
        return 'حساب جاري';
      case 'bank_savings':
        return 'حساب توفير';
      default:
        return 'حساب بنكي';
    }
  }

  @override
  Widget build(BuildContext context) {
    // على الشاشات الضيقة (320dp) الأيقونات بتاكل مساحة العنوان، فبنضغطها
    // بدل ما العنوان يتقص حرفين.
    final bool compactHeader = MediaQuery.sizeOf(context).width < 380;
    final double actionSize = compactHeader ? 32 : 38;
    final double actionIconSize = compactHeader ? 19 : 22;
    final double totalBalance = calculateCashBalance(accounts);
    // نفس تعريف كارت مقارنة الشهور: الاسترداد والكاش باك مش دخل، بيقلّلوا
    // المصروف بدل ما يزوّدوا الدخل، عشان الرقمين في نفس الشاشة يتفقوا.
    // A move between his own accounts is neither income nor spending.
    // The home chips describe recorded movement on linked accounts only.
    // This is presentation: don't change available cash, analytics or rows.
    final double totalIncome = _linkedIncome;
    final double totalExpense = _linkedExpense;

    CrashLogger.instance.setScreen(
        const <String>['الرئيسية', 'التحليلات', 'الإعدادات'][_currentIndex]);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 64,
        titleSpacing: 8,
        // FittedBox.scaleDown كان بيعصر العنوان لحد ما يبقى غير مقروء على 320dp
        // لما الأدوات بتاخد مساحة الهيدر كلها؛ القص بالنقط أوضح بكتير.
        // التحية بقت الاسم المحفوظ في الإعدادات: «مرحباً، الاسم» لو فيه اسم،
        // و«مرحباً» لوحدها لو مفيش. الاسم جاي من المستخدم وقت التشغيل، مش ثابت
        // في الكود — وtest/no_personal_name_test.dart لسه بيمنع أي اسم شخص
        // مكتوب في المصدر.
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              switch (_currentIndex) {
                0 => homeGreeting(_userName),
                1 => 'التحليلات',
                _ => 'الإعدادات',
              },
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 21),
            ),
            Text(
              switch (_currentIndex) {
                0 => _homeDateLabel(),
                1 => 'نظرة على فلوسك',
                _ => 'تحكم في تفضيلاتك وبياناتك',
              },
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: AppColors.secondaryText(context)),
            ),
          ],
        ),
        actions: [
          // الشريط اتقصّ عن قصد: مزامنة، إشعارات، تبديل الوضع، والقائمة.
          // القائمة كانت آخر أيقونة في شريط مزحوم بأدوات التطوير، فكانت
          // بتتقص على 360dp وصاحب المشروع مكانش شايفها خالص. أدوات التطوير بقت جوه
          // القائمة، فالشريط ثابت على 4 عناصر مهما كانت نسخة البناء.
          IconButton(
            tooltip: 'استيراد من الرسايل القديمة',
            iconSize: actionIconSize,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
            icon: isSyncing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(AppIcons.arrowsClockwise),
            onPressed: _importOldSmsInbox,
          ),
          IconButton(
            tooltip: 'تفعيل قراءة إشعارات التطبيقات',
            iconSize: actionIconSize,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
            icon: const Icon(AppIcons.bellRinging),
            onPressed: () async {
              final granted = await NotificationTrackerService.requestAccess();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(granted
                    ? 'تم تفعيل قراءة إشعارات التطبيقات'
                    : 'لم يتم تفعيل صلاحية الإشعارات')),
              );
            },
          ),
          IconButton(
            tooltip: 'تبديل الوضع الليلي والنهاري',
            iconSize: actionIconSize,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
            icon: Icon(widget.isDarkMode ? AppIcons.sun : AppIcons.moon),
            onPressed: widget.onToggleTheme,
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() => _currentIndex = index);
          if (index == 1) unawaited(_ensureAnalyticsLoaded());
        },
        selectedItemColor: AppColors.brand(context),
        type: BottomNavigationBarType.fixed,
        // التلات تابات بنفس الشكل: نفس الأيقونة الخطية، والنشط بس بياخد
        // كبسولة بلون الهوية حواليها. قبل كده كان النشط بياخد أيقونة Fill،
        // وأيقونة «التحليلات» الممتلئة في الخط بتيجي جوه مربع — فكان شكل
        // التاب النشط مختلف من تاب لتاني.
        items: <BottomNavigationBarItem>[
          _navItem(AppIcons.house, 'الرئيسية', 0),
          _navItem(AppIcons.chartLineUp, 'التحليلات', 1),
          _navItem(AppIcons.gearSix, 'الإعدادات', 2),
        ],
      ),
      body: isInitialLoading
          ? _buildLoadingState()
          : loadErrorMessage != null && accounts.isEmpty && transactions.isEmpty
              ? _buildErrorState(loadErrorMessage!)
              : switch (_currentIndex) {
                  0 => _buildHomeTab(totalBalance, totalIncome, totalExpense),
                  1 => _buildAnalyticsTab(),
                  _ => _buildSettingsTab(),
                },
    );
  }

  /// تاب الشريط السفلي: أيقونة خطية واحدة في الحالتين، والنشط بياخد
  /// كبسولة بلون الهوية حواليها. الشكل واحد للرئيسية والتحليلات والإعدادات،
  /// والحجم ثابت في الحالتين عشان التاب مايتحركش لما تتنقل.
  BottomNavigationBarItem _navItem(IconData icon, String label, int index) {
    final bool active = _currentIndex == index;
    final Color ink = active
        ? Theme.of(context).colorScheme.onPrimary
        : AppColors.secondaryText(context);
    Widget tile({required bool selected}) => Container(
          height: 30,
          width: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? AppColors.brand(context)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Icon(icon, size: 22, color: ink),
        );
    return BottomNavigationBarItem(
      icon: tile(selected: false),
      activeIcon: tile(selected: true),
      label: label,
    );
  }

  // حالة التحميل الأولي: تمنع ظهور أرصدة صفرية قبل ما البيانات توصل.
  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 14),
          Text('بيتم تحميل بياناتك المحفوظة...',
              style: TextStyle(
                  fontSize: 13, color: Theme.of(context).textTheme.bodySmall?.color)),
        ],
      ),
    );
  }

  // حالة الخطأ: بتوضح إن القراءة فشلت وبتدي المستخدم إعادة محاولة بدل شاشة فاضية.
  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 36, color: Color(0xFFEF4444)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () async {
                setState(() {
                  isInitialLoading = true;
                  loadErrorMessage = null;
                });
                await _refreshData();
                if (mounted) setState(() => isInitialLoading = false);
              },
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  /// عنوان قسم موحّد: نفس المقاس والمسافات في كل أقسام الشاشة، عشان التسلسل
  /// البصري ما يختلفش من قسم لقسم.
  static const List<String> _arMonths = <String>[
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
  ];

  bool get _txFilterActive =>
      _txMonth != null ||
      _txType != 'all' ||
      _txSort != 'newest' ||
      _txAccount != null;

  void _clearTxFilter() {
    setState(() {
      _txMonth = null;
      _txType = 'all';
      _txSort = 'newest';
      _txAccount = null;
    });
    unawaited(_reloadTransactions());
  }

  /// اسم الحساب زي ما بيتكتب في التصفية وفي وصفها.
  String _txAccountLabel(int id) {
    if (id == _txUnlinkedAccount) return 'من غير حساب';
    for (final Map<String, dynamic> account in accounts) {
      if (account['id'] == id) {
        final bool closed = account['closed_at'] != null;
        return '${bankDisplayName('${account['bank_name']}')} • '
            '${account['last4']}${closed ? ' (مقفول)' : ''}';
      }
    }
    return 'حساب مش موجود';
  }

  /// بتعيد تحميل الصفحة الأولى بالتصفية الشغالة.
  Future<void> _reloadTransactions() async {
    try {
      final int? accountId =
          _txAccount == _txUnlinkedAccount ? null : _txAccount;
      final bool unlinkedOnly = _txAccount == _txUnlinkedAccount;
      final List<Map<String, dynamic>> rows =
          await DatabaseService.instance.transactionsPage(
        type: _txType,
        month: _txMonth,
        accountId: accountId,
        unlinkedOnly: unlinkedOnly,
        sort: _txSort,
        limit: _txPageSize,
        offset: 0,
      );
      final int total = await DatabaseService.instance.transactionsCount(
          type: _txType,
          month: _txMonth,
          accountId: accountId,
          unlinkedOnly: unlinkedOnly);
      if (!mounted) return;
      setState(() {
        transactions = rows;
        _txMorePages = rows.length >= _txPageSize;
        _txTotal = total;
      });
    } catch (error) {
      debugPrint('TX_PAGE_FAILED >>> $error');
    }
  }

  /// الصفحة اللي بعدها، لما المستخدم يوصل لآخر اللي متحمّل.
  Future<void> _loadMoreTransactions() async {
    if (_txLoadingMore || !_txHasMore) return;
    _txLoadingMore = true;
    try {
      final List<Map<String, dynamic>> rows =
          await DatabaseService.instance.transactionsPage(
        type: _txType,
        month: _txMonth,
        accountId: _txAccount == _txUnlinkedAccount ? null : _txAccount,
        unlinkedOnly: _txAccount == _txUnlinkedAccount,
        sort: _txSort,
        limit: _txPageSize,
        offset: transactions.length,
      );
      if (!mounted) return;
      setState(() {
        transactions = <Map<String, dynamic>>[...transactions, ...rows];
        _txMorePages = rows.length >= _txPageSize;
      });
    } catch (error) {
      debugPrint('TX_PAGE_MORE_FAILED >>> $error');
    } finally {
      _txLoadingMore = false;
    }
  }

  /// التحليلات: كل الصفوف، مرة واحدة، أول ما التبويب يتفتح.
  Future<void> _ensureAnalyticsLoaded() async {
    if (_analyticsLoaded || _analyticsLoading) return;
    _analyticsLoading = true;
    try {
      final List<Object?> loaded = await Future.wait<Object?>(<Future<Object?>>[
        DatabaseService.instance.getTransactions(),
        DatabaseService.instance.getCategoryBudgets(),
        DatabaseService.instance.dismissedSubscriptions(),
        DatabaseService.instance.savedSubscriptions(),
      ]);
      if (!mounted) return;
      setState(() {
        _analyticsTransactions = loaded[0]! as List<Map<String, dynamic>>;
        _budgets = loaded[1]! as List<budget_rules.BudgetLimit>;
        _dismissedSubs = loaded[2]! as Set<String>;
        _savedSubs = loaded[3]! as List<Map<String, dynamic>>;
        _analyticsLoaded = true;
      });
    } catch (error) {
      debugPrint('ANALYTICS_LOAD_FAILED >>> $error');
    } finally {
      _analyticsLoading = false;
    }
  }

  /// الصفوف اللي على الشاشة: التصفية والترتيب والقص بقوا في قاعدة البيانات،
  /// فـ `transactions` هي الصفحة الأولى اللي اتقرت خلاص.
  List<Map<String, dynamic>> _visibleTransactions() => transactions;

  /// شاشة «كل العمليات»: نفس البيانات، بس بحث وفلاتر وتجميع بالتاريخ وتحيل
  /// أقدم بزرار. القسم اللي في الرئيسية بيفضل معاينة آخر الحركات.
  Future<void> _openAllTransactions() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TransactionsPage(
        load: (TransactionsFilter filter, int limit, int offset) =>
            DatabaseService.instance.transactionsSearch(
          query: filter.query,
          type: filter.type,
          month: filter.month,
          billsOnly: filter.billsOnly,
          unlinkedOnly: filter.unlinkedOnly,
          sort: filter.sort,
          limit: limit,
          offset: offset,
        ),
        count: (TransactionsFilter filter) =>
            DatabaseService.instance.transactionsSearchCount(
          query: filter.query,
          type: filter.type,
          month: filter.month,
          billsOnly: filter.billsOnly,
          unlinkedOnly: filter.unlinkedOnly,
        ),
        totals: (TransactionsFilter filter) =>
            DatabaseService.instance.transactionsSearchTotals(
          query: filter.query,
          type: filter.type,
          month: filter.month,
          billsOnly: filter.billsOnly,
          unlinkedOnly: filter.unlinkedOnly,
        ),
        months: () => DatabaseService.instance.transactionMonths(),
        accounts: accounts,
        onOpen: (Map<String, dynamic> tx) {
          unawaited(_showTransactionDetail(tx));
        },
      ),
    ));
    if (!mounted) return;
    await _refreshData();
  }

  /// وصف التصفية الشغالة، الأهم الأول (النوع ثم الترتيب ثم الشهر) عشان لو
  /// اتقصّ في الزرار الصغير يفضل أول حاجة باينة.
  String _txFilterSummary() {
    final List<String> parts = <String>[];
    if (_txType == 'credit') parts.add('دخل');
    if (_txType == 'debit') parts.add('مصروف');
    if (_txAccount != null) parts.add(_txAccountLabel(_txAccount!));
    if (_txSort == 'oldest') parts.add('الأقدم أولاً');
    if (_txSort == 'amount') parts.add('الأكبر مبلغاً');
    if (_txMonth != null) parts.add(_arMonths[_txMonth!.month - 1]);
    return parts.join(' · ');
  }

  Future<void> _openTxFilter() async {
    final DateTime now = DateTime.now();
    final Set<String> seen = <String>{};
    final List<DateTime> months = <DateTime>[];
    // الشهور بتيجي من قاعدة البيانات، مش من الصفحة المحمّلة، عشان الشهر اللي
    // معاملاته لسه ماوصلتش مايغيبش من الفلتر.
    for (final DateTime d in <DateTime>[
      DateTime(now.year, now.month),
      ..._txMonths,
    ]) {
      if (d.year > 1970 && seen.add('${d.year}-${d.month}')) months.add(d);
    }
    months.sort((a, b) => b.compareTo(a));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setSheet) {
          Widget chip(String label, bool on, VoidCallback tap, {Key? key}) =>
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  key: key,
                  label: Text(label),
                  selected: on,
                  onSelected: (_) {
                    tap();
                    setSheet(() {});
                    // التصفية بقت في القاعدة، فكل تغيير بيعيد تحميل
                    // الصفحة الأولى.
                    unawaited(_reloadTransactions());
                  },
                ),
              );
          Widget group(String title, List<Widget> chips) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: chips)),
                  ],
                ),
              );
          return Directionality(
            textDirection: TextDirection.rtl,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    group('الشهر', <Widget>[
                      chip('الكل', _txMonth == null,
                          () => setState(() => _txMonth = null),
                          key: const Key('tx-month-all')),
                      for (final DateTime m in months)
                        chip(
                            '${_arMonths[m.month - 1]} ${m.year}',
                            _txMonth != null &&
                                _txMonth!.year == m.year &&
                                _txMonth!.month == m.month,
                            () => setState(() => _txMonth = m)),
                    ]),
                    group('النوع', <Widget>[
                      chip('الكل', _txType == 'all',
                          () => setState(() => _txType = 'all')),
                      chip('دخل', _txType == 'credit',
                          () => setState(() => _txType = 'credit')),
                      chip('مصروف', _txType == 'debit',
                          () => setState(() => _txType = 'debit'),
                          key: const Key('tx-type-debit')),
                    ]),
                    if (accounts.isNotEmpty)
                      group('الحساب', <Widget>[
                        chip('الكل', _txAccount == null,
                            () => setState(() => _txAccount = null),
                            key: const Key('tx-account-all')),
                        // مجموعة واحدة واختيار واحد: اختيار حساب بيلغي
                        // «من غير حساب» والعكس، فمستحيل يختار الاتنين مع
                        // بعض ويطلع بقايمة فاضية من غير سبب.
                        chip('من غير حساب',
                            _txAccount == _txUnlinkedAccount,
                            () => setState(
                                () => _txAccount = _txUnlinkedAccount),
                            key: const Key('tx-account-unlinked')),
                        for (final Map<String, dynamic> account in accounts)
                          chip(
                              _txAccountLabel(account['id'] as int),
                              _txAccount == account['id'],
                              () => setState(
                                  () => _txAccount = account['id'] as int),
                              key: Key('tx-account-${account['id']}')),
                      ]),
                    group('الترتيب', <Widget>[
                      chip('الأحدث أولاً', _txSort == 'newest',
                          () => setState(() => _txSort = 'newest')),
                      chip('الأقدم أولاً', _txSort == 'oldest',
                          () => setState(() => _txSort = 'oldest')),
                      chip('الأكبر مبلغاً', _txSort == 'amount',
                          () => setState(() => _txSort = 'amount')),
                    ]),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('تمام'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// عنوان «أحدث المعاملات» وجنبه زرار واحد صغير. لما فيه تصفية شغالة الزرار
  /// بيتلوّن وبيكتب هي إيه، ومعاه × بتمسحها بلمسة.
  Widget _txHeader() {
    final bool active = _txFilterActive;
    final Color accent = Theme.of(context).colorScheme.primary;
    // العنوان في سطر لوحده، والأزرار في سطر تحته: «الكل» جنب زرار التصفية.
    // قبل كده كانوا في سطر واحد، واسم حساب طويل في زرار التصفية كان بيزق
    // العنوان فينزل سطرين. كده العنوان بيفضل سطر واحد مهما طال اسم الحساب.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text('اليوم',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            // «الكل» بيفتح شاشة كل العمليات. القسم ده بيفضل معاينة آخر
            // الحركات، والشاشة الكاملة هي اللي فيها البحث والفلاتر والتجميع.
            InkWell(
              key: const Key('tx-open-all'),
              borderRadius: BorderRadius.circular(24),
              onTap: _openAllTransactions,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text('الكل',
                          style: TextStyle(
                              fontSize: 12,
                              color: accent,
                              fontWeight: FontWeight.w500)),
                      const SizedBox(width: 2),
                      Icon(AppIcons.caretLeft, size: 12, color: accent),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Tooltip(
                message: active ? _txFilterSummary() : 'تصفية وفرز',
                child: Container(
                  decoration: BoxDecoration(
                    color: active ? accent.withOpacity(0.16) : null,
                    border: Border.all(color: accent.withOpacity(0.5)),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      InkWell(
                        key: const Key('tx-filter-button'),
                        borderRadius: BorderRadius.circular(24),
                        onTap: _openTxFilter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(
                                start: 12, end: active ? 4 : 12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                if (!active) ...<Widget>[
                                  Icon(Icons.tune, size: 16, color: accent),
                                  const SizedBox(width: 6),
                                ],
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 120),
                                  child: Text(
                                    active ? _txFilterSummary() : 'تصفية',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: accent,
                                        fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (active)
                        InkWell(
                          key: const Key('tx-filter-clear'),
                          borderRadius: BorderRadius.circular(24),
                          onTap: _clearTxFilter,
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Icon(Icons.close, size: 18, color: accent),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// شارة البنك في صف المعاملة: لوجو البنك نفسه على بلاطة.
  ///
  /// البلاطة مش زينة: أغلب لوجوهات البنوك حبر غامق أو أبيض بالكامل، وعلى صف
  /// غامق اللوجو الغامق بيختفي واللوجو الأبيض بيبان. عشان كده كل لوجو بيقعد
  /// على بلاطة لونه بتحدده `needsLightPlate` في `bank_logo.dart`، ومفيش لوجو
  /// عريان على لون الصف. والمقاس 26 لأن الـ24 هو أرضية الوضوح مش أفضله.
  ///
  /// البنك اللي مالوش لوجو في السجل (فودافون كاش مثلاً، السجل فيه 37 بنك ومفيش
  /// محافظ) بياخد الكود النصي بتاعه، فالمكان مايفضلش فاضي أبداً.
  Widget _bankMark(String? sender) {
    final String raw = (sender ?? '').trim();
    if (raw.isEmpty) return const SizedBox.shrink();
    final String letters = bankMarkLetters(raw);
    if (letters.isEmpty) return const SizedBox.shrink();
    return BankLogo(
      number: bankNumberFor(raw) ?? 0,
      height: 26,
      fallbackLetters: letters,
    );
  }


  String _homeDateLabel() {
    const List<String> days = <String>['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    const List<String> months = <String>['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
    final DateTime now = DateTime.now();
    return '${days[now.weekday - 1]} ${now.day} ${months[now.month - 1]}';
  }

  String? _heroAccountChip() {
    for (final Map<String, dynamic> account in accounts) {
      final String last4 = '${account['last4'] ?? ''}'.trim();
      if (account['closed_at'] == null && last4.isNotEmpty) return '•••• $last4';
    }
    return null;
  }

  /// بطاقة مراجعة الرسائل الكريمي زي الصور: عدد، سبب، وزرار «راجع دلوقتي».
  Widget _reviewHomeCard() {
    final DesignTokens tokens = DesignTokens.of(context);
    final bool pending = reviewCount > 0;
    return Container(
      key: const Key('home-review-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.reviewSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: tokens.reviewBorder.withValues(alpha: 0.55)),
      ),
      child: Row(children: <Widget>[
        Stack(clipBehavior: Clip.none, children: <Widget>[
          Container(
            width: 46, height: 46,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.iconTile),
              border: Border.all(color: tokens.reviewBorder.withValues(alpha: 0.5)),
            ),
            child: Icon(AppIcons.envelopeSimple, size: 22, color: tokens.gold),
          ),
          if (pending)
            PositionedDirectional(
              top: -6, end: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: AppColors.debit(context), borderRadius: BorderRadius.circular(999)),
                child: Text('$reviewCount', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
              ),
            ),
        ]),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text(pending ? '$reviewCount رسايل محتاجة قرارك' : 'مفيش رسايل محتاجة قرارك',
              maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text('فواتير وخصومات بانتظار مراجعتك',
              style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText(context))),
        ])),
        Flexible(child: FilledButton(
          key: const Key('home-review-open'),
          onPressed: _showReviewQueue,
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 12)),
          child: const FittedBox(fit: BoxFit.scaleDown, child: Text('راجع دلوقتي', maxLines: 1)),
        )),
      ]),
    );
  }

  Widget _buildHomeTab(double totalBalance, double income, double expense) {
    // مفتاح للقايمة: اختبار المصفوفة بيلفّ لحد «الكل» تحت، ومحتاج يعرف
    // يلفّ أي Scrollable بدل ما يخمّن.
    return ListView(
      cacheExtent: 2200,
      key: const Key('home-list'),
      controller: _homeScroll,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        // الرقم الأول في الشاشة: تقدر تصرف كام النهاردة. إجمالي الرصيد تحته
        // لأنه الحقيقة اللي الرقم مبني عليها، مش السؤال اللي المستخدم بيسأله.
        if (_spendToday != null) ...<Widget>[
          SpendTodayCard(
            data: _spendToday!,
            monthEnd: _monthEnd,
            onExplain: _explainSpendToday,
            totalBalance: totalBalance,
            accountChip: _heroAccountChip(),
          ),
          const SizedBox(height: 14),
        ] else ...<Widget>[
          DesignHeroShell(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text('إجمالي الرصيد المتاح', style: TextStyle(fontSize: 12, color: DesignTokens.of(context).onHeroMuted)),
            const SizedBox(height: 6),
            MoneyText(formatMoney(totalBalance), textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: DesignTokens.of(context).onHero)),
          ])),
          const SizedBox(height: 14),
        ],
        Row(children: <Widget>[
          Expanded(child: DesignStatCard(
            label: 'دخل الشهر',
            value: 'إضافة: +${formatMoney(income, decimals: false)}',
            icon: AppIcons.trendUp,
            color: AppColors.credit(context),
          )),
          const SizedBox(width: 12),
          Expanded(child: DesignStatCard(
            label: 'مصروف الشهر',
            value: 'خصم: -${formatMoney(expense, decimals: false)}',
            icon: Icons.trending_down,
            color: AppColors.debit(context),
          )),
        ]),
        const SizedBox(height: 6),
        const Center(child: Text('من الحسابات المربوطة فقط', style: TextStyle(fontSize: 11))),
        const SizedBox(height: 10),
        _reviewHomeCard(),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            Chip(
              label: Text(_smsAccess.isMissing
                  ? SmsAccessText.trackingPaused
                  : SmsAccessText.trackingActive,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
              visualDensity: VisualDensity.compact,
            ),
            const Chip(
              label: Text('حفظ محلي 100%', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        // صف الإذن تحت كارت الرصيد على طول: أول حاجة المستخدم يشوفها لو
        // التطبيق مش بيقرا رسايله، مش محتاجة سكرول ولا بحث في الإعدادات.
        // لما الإذن مظبوط الصف مش بيترسم خالص.
        _smsAccessRow(),
        // الكارت بيتحط تحت كارت الرصيد على طول، والـ٢٢ اللي بعده هي نفس
        // المسافة اللي كانت بين الرصيد وقسم البطاقات قبل ما الكارت يتولد.
        // لما مفيش خطط الكارت مش بيترسم، والمسافة بتفضل زي ما هي.
        // الكارت دايماً موجود: من غيره أول خطة تقسيط ماليهاش طريق من
        // الواجهة.
        InstalmentsHomeCard(
          plans: _plans,
          onTap: () => _openInstalments(),
        ),
        const SizedBox(height: 22),
        SectionHeader(title: 'حساباتك', actionLabel: 'عرض الكل', onAction: _openAllTransactions),
        const SizedBox(height: 12),
        // المحفظة بقت جزء من الرئيسية: الكاروسيل وصفوف الحسابات وزر الإضافة
        // كلهم هنا، مش في تبويب لوحدهم.
        ..._walletSections(),
        const SizedBox(height: 22),
        _txHeader(),
        const SizedBox(height: 6),
        if (transactions.isNotEmpty && _visibleTransactions().isEmpty)
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  const Text('مفيش معاملات تطابق التصفية دي.'),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('tx-filter-empty-reset'),
                    onPressed: () => setState(() {
                      _txMonth = null;
                      _txType = 'all';
                      _txSort = 'newest';
                    }),
                    child: const Text('اعرض كل المعاملات'),
                  ),
                ],
              ),
            ),
          )
        else if (transactions.isEmpty)
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              // الفاضي وإحنا مش بنقرا مش زي الفاضي في أسبوع هادي. لو الإذن
              // ناقص، السطر بيقول كده بدل ما يعدّي الفاضي على إنه مفيش حركة.
              child: Text(_smsAccess.isMissing
                  ? SmsAccessText.emptyNoPermission
                  : 'لا توجد معاملات مسجّلة بعد. ستظهر هنا معاملاتك بعد استيراد رسائل البنك.'),
            ),
          )
        else
          ..._visibleTransactions().map((tx) {
            final bool isCredit = tx['type'] == 'credit';
            final bool isTransfer = tx['type'] == 'transfer';
            final AppCategory cat =
                categoryFor(tx['category']?.toString());
            // التحويل بين حساباتك مش دخل ولا مصروف، فبياخد لون محايد ومن غير
            // إشارة + أو -.
            final Color amountColor = isTransfer
                ? AppColors.secondaryText(context)
                : (isCredit
                    ? AppColors.credit(context)
                    : AppColors.debit(context));
            final String title = (tx['title'] ?? '').toString();
            return GestureDetector(
              onTap: () => _showTransactionDetail(tx),
              child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cat.color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(cat.icon, color: cat.color, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // شارة البنك جنب الاسم على نفس السطر، مش مربع تاني في
                        // أول الصف: المربع الكبير فضل لأيقونة التصنيف.
                        Row(
                          children: [
                            _bankMark(tx['source_sender']?.toString()),
                            const SizedBox(width: 6),
                            // على ٣٢٠ الاسم اللاتيني كان بيتكسر في نص الكلمة
                            // («CARREFOU / R EGYPT»)، ولما خليته LTR طلع بره
                            // مساحته فوق المبلغ لأن الكلمة الطويلة مابتقبلش
                            // تتقص. الحل زي اسم البنك على الكارت: سطر واحد
                            // بيصغر لحد ما يدخل، والاتجاه LTR للأسماء
                            // اللاتينية عشان الاسم يتقري من أوله.
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(title,
                                    maxLines: 1,
                                    textDirection: textDirectionFor(title),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // السطر التاني مابيكررش العنوان: لما العنوان يكون نوع
                        // العملية («سحب ATM») مفيش تصنيف تحتيه يتقال.
                        Text(isOperationTitle(title) ? 'رسالة SMS' : '${cat.label} • رسالة SMS',
                            style: TextStyle(
                                color: AppColors.secondaryText(context), fontSize: 11)),
                      ],
                    ),
                  ),
                  MoneyText(
                    '${isTransfer ? '' : (isCredit ? '+' : '-')}${formatMoney(tx['amount'] as num, withCurrency: false)}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: amountColor,
                    ),
                  ),
                ],
              ),
              ),
            );
          }),
        // آخر القايمة: بتقول إن فيه معاملات أقدم لسه مااتحمّلتش، وبتفضل
        // موجودة طول ما فيه حاجة تحتها عشان السحب ميبقاش تخمين.
        if (_txHasMore)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 18),
            child: Center(
              child: Text(
                _txLoadingMore
                    ? 'بيحمّل معاملات أقدم…'
                    : 'لسه فيه معاملات أقدم — اسحب لتحميل المزيد',
                key: const Key('tx-load-more'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 11, color: AppColors.secondaryText(context)),
              ),
            ),
          ),
      ],
    );
  }

  /// التحليلات: الأرقام والاتجاهات مش حركة اليوم. الحلقة ومقارنة الشهور
  /// اتنقلوا هنا من الرئيسية عشان كل صفحة تبقى عن حاجة واحدة.
  Widget _buildAnalyticsTab() {
    // قسم التحليلات كله بيتكلم عن الفترة اللي المستخدم اختارها من الشريط
    // فوق، بنفس التصنيفات اللي في categories.dart. الهيدر والحلقة والترتيب
    // بيتحسبوا من نفس الفترة ونفس الإجمالي، فالرقم اللي في الهيدر هو نفسه
    // اللي في الحلقة. قبل كده الحلقة كانت بتلمّ كل تصنيف بعد التالت في
    // «أخرى»، فكانت بتقول 55% والصف تحتها يقول 51% لنفس التصنيف.
    // قواعد الصرف في spending.dart: خصومات الفترة، والتحويل بين حساباتك مش
    // منها. نفس الدالة بتغذّي الهيدر والحلقة والترتيب.
    final DateTime now = analyticsNow();
    final DateRange range = resolveAnalyticsRange(_analyticsRange, now);
    final PeriodTotals totals = periodTotals(_analyticsTransactions, range);
    // عدد الحركات بيفرّق بين فترة فاضية وفترة كلها تحويلات بين حساباتك،
    // والاتنين أرقامهم صفر. الشاشة بتقول أي واحدة فيهم.
    final int movements = countInRange(_analyticsTransactions, range);
    final List<Map<String, dynamic>> rangeDebits =
        spendingTransactionsIn(_analyticsTransactions, range);
    final Map<String, double> spend =
        spendingByCategoryIn(_analyticsTransactions, range);
    final List<AppCategory> slices = kCategories
        .where((AppCategory c) => (spend[c.id] ?? 0) > 0)
        .toList()
      ..sort((AppCategory a, AppCategory b) =>
          (spend[b.id] ?? 0).compareTo(spend[a.id] ?? 0));
    final List<double> amounts = <double>[
      for (final AppCategory c in slices) spend[c.id] ?? 0
    ];
    final double totalCat =
        amounts.fold(0.0, (double s, double v) => s + v);

    // نفس تقريب الصفوف اللي تحت: (المبلغ / الإجمالي * 100).round()، عشان
    // الرقم اللي في اللجند يطابق الرقم اللي في القائمة بالحرف.
    // النسب بتتوزّع بنفس طريقة تقريب الصفوف، فبتجمع 100 بالظبط زي ما كانت.
    final List<int> percents = roundedPercents(amounts);

    // مفتاح للقايمة: اختبار المصفوفة بيلفّ لحد كارت الميزانيات، ومحتاج
    // Scrollable معيّن يلفّه بدل ما يخمّن واحد من الشاشة.
    return ListView(
      cacheExtent: 2200,
      key: const Key('analytics-list'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        PeriodSelector(
          range: _analyticsRange,
          transactions: _analyticsTransactions,
          now: now,
          onChanged: (AnalyticsRange picked) =>
              setState(() => _analyticsRange = picked),
        ),
        const SizedBox(height: 10),
        _periodSummaryCard(totals, movements),
        const SizedBox(height: 14),
        _monthChartCard(rangeDebits),
        const SizedBox(height: 14),
        _planningCard(),
        const SizedBox(height: 14),
        CommitmentsSection(
          plans: _plans,
          subscriptions: _savedSubs,
          accounts: accounts,
          transactions: _analyticsTransactions,
          onOpenBills: _openBills,
          onOpenForecast: _openForecast,
          onOpenCalendar: _openCommitmentsCalendar,
        ),
        const SizedBox(height: 22),
        SectionHeader(title: 'تحليل المصاريف', actionLabel: 'عرض الكل', onAction: _openAllTransactions),
        const SizedBox(height: 4),
        Text(
          '${_analyticsRange.labelAr} — توزيع إجمالي الخصومات قبل خصم الاستردادات والكاش باك',
          key: const Key('analytics-spend-subtitle'),
          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final ring = SizedBox(
                width: 100,
                height: 100,
                child: CustomPaint(
                  painter: CategoryRingPainter(
                    percentages:
                        percents.map((int p) => p / 100).toList(),
                    colors: slices.map((AppCategory c) => c.color).toList(),
                  ),
                ),
              );
              final legend = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (var i = 0; i < slices.length; i++)
                    _buildLegendItem(
                      slices[i].nameAr,
                      totalCat > 0 ? '${percents[i]}%' : '—',
                      slices[i].color,
                      icon: slices[i].icon,
                    ),
                  if (slices.isEmpty)
                    Text('مفيش مصاريف متسجلة في الفترة دي، فمفيش توزيع يتعرض.',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.secondaryText(context))),
                ],
              );
              if (constraints.maxWidth < 250) {
                return Column(
                  children: [
                    ring,
                    const SizedBox(height: 14),
                    legend,
                  ],
                );
              }
              return Row(
                children: [
                  ring,
                  const SizedBox(width: 16),
                  Expanded(child: legend),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        // الترتيب التنازلي تحت الحلقة، مش بدالها.
        SectionHeader(title: 'أكبر التصنيفات'),
        const SizedBox(height: 10),
        AnalyticsBreakdown(transactions: rangeDebits),
        const SizedBox(height: 22),
        // مقارنة الشهور بتفضل شهرية بطبيعتها: بتقارن شهور كاملة ببعض، وفيها
        // اختيار ٣ أو ٤ أو ٦ شهور. تحويلها لأسبوع محتاج قواعد جديدة (يعني
        // إيه «٣ شهور» لما الفترة أسبوع؟)، فبتفضل زي ما هي، بس بعنوان وسطر
        // بيقولوا ده بصراحة. السكوت هنا هو اللي كان بيخلي الهيدر يقول «أمس»
        // والكارت تحته يقول «صافي ديسمبر» من غير ما حد يفهم ليه.
        SectionHeader(title: 'مقارنة الشهور'),
        const SizedBox(height: 4),
        Text(
          'مقارنة شهرية كاملة، مش بتتأثر بالفترة المختارة فوق.',
          key: const Key('analytics-month-compare-note'),
          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
        ),
        const SizedBox(height: 10),
        MonthCompareCard(transactions: _analyticsTransactions, now: now),
        const SizedBox(height: 22),
      ],
    );
  }


  /// «نظرة الشهر»: مصروف كل يوم في الفترة، من نفس صفوف الفترة،
  /// والقمة معلّمة بنقطة وملخص نصي لقارئ الشاشة.
  Widget _monthChartCard(List<Map<String, dynamic>> debits) {
    final Map<int, double> byDay = <int, double>{};
    for (final Map<String, dynamic> tx in debits) {
      final DateTime? when = DateTime.tryParse('${tx['received_at'] ?? tx['created_at'] ?? ''}');
      if (when == null) continue;
      byDay[when.day] = (byDay[when.day] ?? 0) + (tx['amount'] as num).toDouble();
    }
    final List<int> days = byDay.keys.toList()..sort();
    final List<double> values = <double>[for (final int d in days) byDay[d]!];
    final double peak = values.isEmpty ? 0 : values.reduce((double a, double b) => a > b ? a : b);
    final int peakDay = values.isEmpty ? 0 : days[values.indexOf(peak)];
    return Container(
      key: const Key('analytics-month-chart'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Row(children: <Widget>[
          const Expanded(child: Text('نظرة الشهر', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          if (peak > 0)
            Flexible(child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: DesignTokens.of(context).reviewSurface, borderRadius: BorderRadius.circular(999)),
              child: Text('أعلى صرف يوم $peakDay: ${formatMoney(peak, decimals: false)}',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: DesignTokens.of(context).gold), maxLines: 1, overflow: TextOverflow.ellipsis),
            )),
        ]),
        const SizedBox(height: 6),
        Text(values.isEmpty ? 'مفيش مصروف في الفترة دي عشان يترسم.' : 'مصروف كل يوم، والقمة معلّمة بنقطة.',
            style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText(context))),
        const SizedBox(height: 12),
        Semantics(
          label: peak > 0 ? 'رسم مصروف الشهر، أعلى يوم $peakDay بمبلغ ${formatMoney(peak, decimals: false)}' : 'رسم مصروف الشهر فاضي',
          child: DesignLineChart(values: values, color: DesignTokens.of(context).chartIncome),
        ),
        if (days.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Row(children: <Widget>[
            Text('${days.first}', style: TextStyle(fontSize: 10, color: AppColors.secondaryText(context))),
            const Spacer(),
            Text('${days.last}', style: TextStyle(fontSize: 10, color: AppColors.secondaryText(context))),
          ]),
        ],
      ]),
    );
  }

  /// كارت الميزانيات والاشتراكات في التحليلات: الحالة بس، والتفاصيل في صفحاتها.
  Widget _planningCard() {
    // نفس قواعد شاشة الميزانيات (tracks/budgets) عشان الرقم هنا والرقم هناك
    // مايختلفوش: مصدر واحد للحساب.
    final budget_rules.BudgetHealth health = budget_rules.budgetHealth(
      _budgets,
      _analyticsTransactions,
      now: DateTime.now(),
    );
    final int over = health.over;
    final List<SubscriptionSuggestion> suggestions = detectSubscriptions(
      _analyticsTransactions,
      dismissed: _dismissedSubs,
    );
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text('ميزانيات واشتراكات',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              TextButton(
                key: const Key('analytics-open-budgets'),
                onPressed: _openBudgets,
                child: Text(_budgets.isEmpty ? 'حدّد ميزانية' : 'الميزانيات'),
              ),
            ],
          ),
          // الميزانية في التطبيق متعرّفة على الشهر، والاشتراك بيتجدد شهري،
          // فالكارت ده مابيتحركش مع الفترة اللي فوق. السطر ده بيقولها بدل ما
          // حد يفكر إن الرقم غلط.
          Text(
            'شهري، مش بيتأثر بالفترة المختارة فوق.',
            key: const Key('analytics-planning-note'),
            style: TextStyle(fontSize: 11, color: AppColors.secondaryText(context)),
          ),
          const SizedBox(height: 4),
          Text(
            health.budgeted == 0
                ? 'مفيش ميزانية محددة. الميزانية لتصنيف واحد، والمصروف بيتحسب عليه هو بس.'
                : (over == 0
                    ? '${health.budgeted} ميزانية، كلها في الحد.'
                    : '$over من ${health.budgeted} ميزانية عدّت الحد.'),
            key: const Key('analytics-budget-summary'),
            style: TextStyle(
                fontSize: 12, color: AppColors.secondaryText(context)),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  suggestions.isEmpty
                      ? (_savedSubs.isEmpty
                          ? 'مفيش اشتراكات مثبتة.'
                          : '${_savedSubs.length} اشتراك مثبّت.')
                      : '${suggestions.length} اشتراك محتمل من رسايلك.',
                  key: const Key('analytics-subs-summary'),
                  style: TextStyle(
                      fontSize: 12, color: AppColors.secondaryText(context)),
                ),
              ),
              TextButton(
                key: const Key('analytics-open-subscriptions'),
                onPressed: _openSubscriptions,
                child: const Text('الاشتراكات'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// صفحة الفواتير والاشتراكات: الأقساط والاشتراكات المؤكدة في قايمة واحدة
  /// بالتاريخ. مش بتعمل اشتراك ومابتأكّدش اقتراح — دي صفحة «الاشتراكات».
  Future<void> _openBills() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (BuildContext ctx) => BillsPage(
        plans: _plans,
        subscriptions: _savedSubs,
        onOpenSubscriptions: () {
          Navigator.of(ctx).pop();
          _openSubscriptions();
        },
      ),
    ));
  }

  /// صفحة توقع الرصيد: رصيد الحسابات ناقص الالتزامات ناقص الصرف المعتاد.
  Future<void> _openForecast() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (BuildContext ctx) => BalanceForecastPage(
        accounts: accounts,
        transactions: _analyticsTransactions,
        plans: _plans,
        subscriptions: _savedSubs,
      ),
    ));
  }

  /// تقويم الالتزامات: شهر بشهر، والأقساط والاشتراكات على أيامها.
  Future<void> _openCommitmentsCalendar() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (BuildContext ctx) => CommitmentsCalendarPage(
        plans: _plans,
        subscriptions: _savedSubs,
      ),
    ));
  }

  /// شاشة الميزانيات: واحدة بس في التطبيق، واللي في tracks/budgets.
  Future<void> _openBudgets() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (BuildContext ctx) => const BudgetHomePage(),
    ));
    if (!mounted) return;
    final List<budget_rules.BudgetLimit> fresh =
        await DatabaseService.instance.getCategoryBudgets();
    if (mounted) setState(() => _budgets = fresh);
  }

  /// صفحة الاشتراكات والأقساط: تابين فوق بعض، والبيانات من نفس القاعدة.
  Future<void> _openInstalments({int tab = 0}) async {
    final List<InstSubscription> subs = <InstSubscription>[
      for (int i = 0; i < _savedSubs.length; i++)
        instSubscriptionFromRow(_savedSubs[i], i),
    ];
    final List<String> providers = <String>[
      for (final Map<String, dynamic> account in accounts)
        '${account['bank_name']} — ${_accountTypeArabic('${account['account_type']}')}',
    ];
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (BuildContext ctx) => InstalmentsPage(
        plans: _plans,
        subscriptions: subs,
        initialTab: tab,
        providers: providers,
        onReload: DatabaseService.instance.getInstalmentPlans,
        onRecordPayment: (int id) =>
            DatabaseService.instance.recordInstalmentPayment(id),
        onSetPlanReminder: (int id, bool enabled) =>
            DatabaseService.instance.setPlanReminder(id, enabled),
        onSetSubscriptionEnabled: (int id, bool enabled) async {
          await DatabaseService.instance.setSubscriptionEnabled(id, enabled);
          // الاشتراك الموقوف مايوصلهوش تنبيه، والشغّال يتظبط تنبيهه من جديد.
          if (enabled) {
            await _reconcileSubscriptionReminders();
          } else {
            await renewalNotifier.cancel(id);
          }
        },
        onAddPlan: (NewPlanRequest request) async {
          await DatabaseService.instance.addInstalmentPlan(
            providerName: request.providerName,
            providerMark: request.providerMark,
            monthlyAmount: request.monthlyAmount,
            instalmentCount: request.instalmentCount,
            startDate: request.startDate,
            purchasePrice: request.purchasePrice,
            downPayment: request.downPayment,
            categoryId: request.categoryId,
            financedAmount: request.financedAmount,
            ratePercent: request.ratePercent,
          );
        },
        loadPayments: (int id) => DatabaseService.instance.instalmentPayments(id),
        onAddSubscription: () => _openSubscriptions(),
      ),
    ));
    if (!mounted) return;
    final List<InstalmentPlan> fresh =
        await DatabaseService.instance.getInstalmentPlans();
    final List<Map<String, dynamic>> saved =
        await DatabaseService.instance.savedSubscriptions();
    if (!mounted) return;
    setState(() {
      _plans = fresh;
      _savedSubs = saved;
    });
  }

  /// نوع الحساب بالعربي، للجهة اللي في شاشة «خطة جديدة».
  String _accountTypeArabic(String type) {
    switch (type) {
      case 'credit':
        return 'بطاقة ائتمان';
      case 'debit':
        return 'بطاقة خصم';
      case 'wallet':
        return 'محفظة';
      case 'bank':
        return 'حساب بنكي';
      default:
        return type;
    }
  }

  Future<void> _openSubscriptions() async {
    final Map<int, Map<String, dynamic>> charges =
        await DatabaseService.instance.lastSubscriptionCharges();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (BuildContext ctx) => SubscriptionsPage(
        suggestions: detectSubscriptions(_analyticsTransactions,
            dismissed: _dismissedSubs),
        saved: _savedSubs,
        lastCharges: charges,
        onConfirm: (SubscriptionSuggestion suggestion) async {
          await DatabaseService.instance.saveSubscription(suggestion);
          final List<Map<String, dynamic>> subs =
              await DatabaseService.instance.savedSubscriptions();
          await reconcileSubscriptionReminders(subs);
        },
        onDismiss: (String merchantKey) async {
          await DatabaseService.instance.dismissSubscription(merchantKey);
          if (mounted) {
            setState(() => _dismissedSubs = <String>{..._dismissedSubs, merchantKey});
          }
        },
        onRemoveSaved: (int id) async {
          await DatabaseService.instance.deleteSavedSubscription(id);
          // اشتراك اتشال: تنبيهه بيتلغي فوراً، مش يستنى إعادة تشغيل.
          await renewalNotifier.cancel(id);
          if (mounted) {
            setState(() => _savedSubs = <Map<String, dynamic>>[
                  for (final Map<String, dynamic> row in _savedSubs)
                    if (row['id'] != id) row,
                ]);
          }
        },
        onUnlinkCharge: (int subscriptionId, int chargeId) async {
          await DatabaseService.instance.unlinkSubscriptionCharge(chargeId);
          final List<Map<String, dynamic>> fresh =
              await DatabaseService.instance.savedSubscriptions();
          if (mounted) setState(() => _savedSubs = fresh);
          // الصف الجديد بيرجع للصفحة عشان سطر «الجاي» يتصلّح مكانه.
          return _subscriptionRow(fresh, subscriptionId);
        },
        onSetReminder: _setSubscriptionReminder,
        onSetReminderDays: _setSubscriptionReminderDays,
        onOpenNotificationSettings: openAppSettings,
      ),
    ));
    if (!mounted) return;
    final List<Map<String, dynamic>> saved =
        await DatabaseService.instance.savedSubscriptions();
    if (mounted) setState(() => _savedSubs = saved);
  }

  /// تشغيل/إيقاف تذكير التجديد لاشتراك.
  ///
  /// إذن الإشعارات بيتطلب هنا — أول ما المستخدم يشغّل التذكير — مش عند فتح
  /// التطبيق. والنتيجة بترجع للصفحة عشان تقول للمستخدم إيه اللي حصل بالظبط.
  Future<ReminderToggleResult> _setSubscriptionReminder(int id, bool enabled) async {
    try {
      final List<Map<String, dynamic>> subs =
          await DatabaseService.instance.savedSubscriptions();
      final Map<String, dynamic>? row = _subscriptionRow(subs, id);
      if (row == null) return ReminderToggleResult.failed;
      if (!enabled) {
        await DatabaseService.instance.setSubscriptionReminder(id, enabled: false);
        await renewalNotifier.cancel(id);
        return ReminderToggleResult.disabled;
      }
      final ReminderToggleResult result = await enableSubscriptionReminder(
        subscriptionId: id,
        label: '${row['label'] ?? ''}',
        amount: (row['amount'] as num?)?.toDouble() ?? 0,
        dueAt: DateTime.tryParse('${row['next_due_at'] ?? ''}'),
        daysBefore: reminderDaysOf(row),
      );
      if (result == ReminderToggleResult.granted ||
          result == ReminderToggleResult.grantedNothingToSchedule) {
        await DatabaseService.instance.setSubscriptionReminder(id, enabled: true);
      }
      return result;
    } catch (error) {
      debugPrint('REMINDER_TOGGLE_FAILED >>> $error');
      return ReminderToggleResult.failed;
    }
  }

  Future<void> _setSubscriptionReminderDays(int id, int days) async {
    await DatabaseService.instance.setSubscriptionReminder(id, daysBefore: days);
    await _reconcileSubscriptionReminders();
  }

  static Map<String, dynamic>? _subscriptionRow(
      List<Map<String, dynamic>> rows, int id) {
    for (final Map<String, dynamic> row in rows) {
      if ((row['id'] as num?)?.toInt() == id) return row;
    }
    return null;
  }

  /// ملخص أرقام الفترة المختارة في أول صفحة التحليلات: دخل، مصروف، والصافي.
  ///
  /// [movements] عدد الحركات في الفترة. الصفر هنا رقم حقيقي مش حالة تحميل،
  /// فالكارت بيقول تحت الأرقام إيه اللي جاب الصفر ده: مفيش حركات خالص، ولا
  /// حركات كلها تحويلات بين حساباتك. من غير السطر ده الشاشة اللي ملهاش
  /// بيانات شكلها شبه الشاشة اللي لسه بتحمّل.
  Widget _periodSummaryCard(PeriodTotals totals, int movements) {

    // الاسترداد مش دخل، فبيتعرض سطر لوحده بدل ما يتخبّى جوه المصروف: الصافي
    // بيتحسب دخل − مصروف + استرداد، واللي بيجمع بنفسه على الشاشة يوصل لنفس
    // الرقم.
    // الأربعة اللي بيتعرضوا لازم يجمعوا لبعضهم: الصافي بيتقرب من قيمته
    // الحقيقية، والتلاتة التانية بتتظبط بواحد جوه أو بره لو التقريب بوّظ
    // الجمع (spending.dart، roundedTotals). من غير كده الكارت بيقول 1,596
    // والصافي اللي بيتجمع من اللي جنبه 1,595.
    final RoundedTotals shown = roundedTotals(totals);
    final int net = shown.net;
    // الصفر لونه رمادي محايد، ومكتوب «0» من غير إشارة: «+0» شكله رقم اتحسب،
    // والأخضر والأحمر بيقولوا خبر حلو أو وحش، والصفر مش أي واحد فيهم.
    final Color muted = AppColors.secondaryText(context);
    String signed(int value, String sign) => value == 0
        ? formatMoney(0, decimals: false)
        : '$sign${formatMoney(value.abs(), decimals: false)}';
    // الفاصل حوالين كل خانة مش زينة: بأربع خانات («استرداد» بيفتح رابعة)
    // الأرقام بتلزق في بعض، و«-1,305 ج.م» و«+3,000 ج.م» بيبانوا رقم واحد.
    final String? emptyNote = movements == 0
        ? 'مفيش حركات مسجّلة في الفترة دي، فالأرقام دي صفر حقيقي.'
        : (totals.hasNoData
            ? 'الحركات اللي في الفترة دي كلها تحويلات بين حساباتك، فمفيش دخل ولا مصروف.'
            : null);
    final DesignTokens tokens = DesignTokens.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
      DesignHeroShell(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Row(children: <Widget>[
          Expanded(child: Text('صافي التدفق', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: tokens.onHeroMuted))),
          Icon(AppIcons.chartLineUp, size: 18, color: tokens.onHeroGold),
        ]),
        const SizedBox(height: 6),
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart,
          child: MoneyText(signed(net, net < 0 ? '-' : '+'), textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: net < 0 ? tokens.onHeroExpense : tokens.onHeroIncome))),
        const SizedBox(height: 4),
        Text(_analyticsRange.labelAr, style: TextStyle(fontSize: 11.5, color: tokens.onHeroMuted)),
        if (shown.refund > 0) ...<Widget>[
          const SizedBox(height: 6),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: <Widget>[
            Text('استرداد ', style: TextStyle(fontSize: 11.5, color: tokens.onHeroMuted)),
            MoneyText(signed(shown.refund, '+'), textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 11.5, color: tokens.onHeroMuted)),
            Text(' داخل في الصافي', style: TextStyle(fontSize: 11.5, color: tokens.onHeroMuted)),
          ]),
        ],
        if (emptyNote != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(emptyNote, key: const Key('analytics-period-empty'),
              style: TextStyle(fontSize: 11.5, color: tokens.onHeroMuted)),
        ],
      ])),
      const SizedBox(height: 14),
      Row(children: <Widget>[
        Expanded(child: DesignStatCard(label: 'الدخل', value: signed(shown.income, '+'),
            icon: AppIcons.trendUp, color: shown.income == 0 ? muted : AppColors.credit(context))),
        const SizedBox(width: 12),
        Expanded(child: DesignStatCard(label: 'المصروف', value: signed(shown.expense, '-'),
            icon: Icons.trending_down, color: shown.expense == 0 ? muted : AppColors.debit(context))),
      ]),
    ]);
  }

  bool _accountSyncRunning = false;

  Future<void> _showAccountSync() async {
    if (_accountSyncRunning) return;
    _accountSyncRunning = true;
    try {
      final db = DatabaseService.instance;
      final preview = await db.previewAccountSync();
      if (!mounted) return;
      final mode = await showDialog<AccountSyncMode>(
        context: context,
        builder: (_) => AccountSyncDialog(preview: preview),
      );
      if (mode == null || !mounted) return;
      final applied = await db.applyAccountSync(preview, mode);
      if (applied != null) await _refreshData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(applied != null
            ? 'اتربطت ${preview.links.length} من ${preview.storedMessages} '
                'رسالة مخزّنة بالحسابات.'
            : 'البيانات اتغيّرت. افتح المزامنة تاني وراجع المعاينة الجديدة.'),
        action: applied == null
            ? null
            : SnackBarAction(
                label: 'تراجع',
                onPressed: () => _undoAccountSync(applied),
              ),
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('المزامنة ماكملتش. جرّب تاني.'),
        ));
      }
    } finally {
      _accountSyncRunning = false;
    }
  }

  Future<void> _undoAccountSync(AccountSyncReceipt receipt) async {
    final bool undone;
    try {
      undone = await DatabaseService.instance.undoAccountSync(receipt);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('التراجع ماكملش. مفيش حاجة اتغيّرت.'),
        ));
      }
      return;
    }
    if (undone) await _refreshData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(undone
          ? 'المزامنة اتلغت.'
          : 'مقدرناش نتراجع من غير ما نمسح تغييرات حصلت بعد المزامنة.'),
    ));
  }

  /// شاشة قايمة الكلمات: الكلمات الجاهزة وكلماته، والإضافة والشيل.
  Future<void> _showKeywords() async {
    final KeywordsStore store = await DatabaseService.instance.keywordsStore();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => KeywordsPage(
        canEdit: true,
        load: store.entries,
        onAdd: (String word, KeywordMeaning meaning, int? accountId) =>
            store.add(word: word, meaning: meaning, accountId: accountId),
        onRemove: store.remove,
        acceptedCount: store.acceptedCount,
        loadOrphans: store.messagesWithoutTheirWord,
        loadAccounts: () async =>
            DatabaseService.instance.getAccounts(),
      ),
    ));
    if (mounted) await _refreshData();
  }

  Future<void> _showMerchantRules() async {
    final db = DatabaseService.instance;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MerchantRulesPage(
        load: db.merchantRules,
        remove: db.deleteMerchantRule,
      ),
    ));
    if (mounted) await _refreshData();
  }

  /// صفحة معاملات المحاكاة: القايمة كاملة، والحذف بعد تأكيد.
  /// شاشة البطاقة كحساب: الحد والكشف والسداد اللي بيكتبهم هو، والمتاح من
  /// رصيد الحساب نفسه، والمشتريات من معاملات البطاقة.
  Future<void> _openCardAccount(Map<String, dynamic> card) async {
    final int accountId = card['id'] as int;
    final ({double? creditLimit, int? statementDay, int? dueDay}) settings =
        await DatabaseService.instance.cardSettings(accountId);
    final List<Map<String, dynamic>> rows = transactions
        .where((Map<String, dynamic> t) =>
            t['account_id'] == accountId && t['type'] != 'credit')
        .take(20)
        .toList();
    if (!mounted) return;
    String two(int v) => v.toString().padLeft(2, '0');
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (BuildContext ctx) => CardAccountPage(
        dark: Theme.of(ctx).brightness == Brightness.dark,
        data: CardAccountData(
          bankName: '${card['bank_name']}',
          last4: '${card['last4']}',
          available: (card['balance'] as num?)?.toDouble(),
          creditLimit: settings.creditLimit,
          statementDay: settings.statementDay,
          dueDay: settings.dueDay,
          purchases: <CardPurchase>[
            for (final Map<String, dynamic> t in rows)
              CardPurchase(
                title: '${t['title']}',
                amount: (t['amount'] as num).toDouble(),
                dateText: () {
                  final DateTime? at = DateTime.tryParse(
                      '${t['received_at'] ?? t['created_at'] ?? ''}');
                  return at == null
                      ? null
                      : '${at.day}/${at.month}/${at.year}';
                }(),
                timeText: () {
                  final DateTime? at = DateTime.tryParse(
                      '${t['received_at'] ?? t['created_at'] ?? ''}');
                  return at == null ? null : '${two(at.hour)}:${two(at.minute)}';
                }(),
              ),
          ],
        ),
        onSaveSettings:
            ({double? creditLimit, int? statementDay, int? dueDay}) async {
          await DatabaseService.instance.saveCardSettings(
            accountId,
            creditLimit: creditLimit,
            statementDay: statementDay,
            dueDay: dueDay,
          );
          await _refreshData();
        },
      ),
    ));
    if (mounted) await _refreshData();
  }

  Future<void> _openSimulatedTransactions() async {
    final SimulatedCleanupReview review =
        await DatabaseService.instance.reviewSimulatedTransactions();
    if (!mounted) return;
    if (review.total == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش معاملات محاكاة.')),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (BuildContext ctx) => SimulatedTransactionsPage(
        review: review,
        onDelete: () async {
          final SimulatedCleanupResult? result = await DatabaseService.instance
              .applySimulatedTransactionsCleanup(review);
          if (result != null) await _refreshData();
          return result;
        },
      ),
    ));
    if (mounted) await _refreshData();
  }

  /// «مسح كل الرسائل»: بيقول العدد الأول، وبعد التأكيد بيمسح الرسايل المحفوظة
  /// بس. الحسابات والأرصدة والخطط مابتتلمسش.
  Future<void> _confirmClearMessages() async {
    if (_clearingMessages) return;
    if (isSyncing) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('فيه استيراد شغّال دلوقتي. استنى يخلص وبعدين امسح.')),
      );
      return;
    }
    _clearingMessages = true;
    final int count = await DatabaseService.instance.storedMessageCount();
    if (!mounted) {
      _clearingMessages = false;
      return;
    }
    // الصف بقى بيمسح الرسايل **وبيصفّر الأرصدة**، فحتى بصندوق فاضي بيبقى
    // ليه شغل لو فيه رصيد مش صفر. الحوار هو اللي بيقول الشغل ده إيه.
    final bool hasCash = await DatabaseService.instance.hasCashToZero();
    if (!mounted) {
      _clearingMessages = false;
      return;
    }
    if (count == 0 && !hasCash) {
      _clearingMessages = false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش رسايل محفوظة ولا أرصدة تتصفّر.')),
      );
      return;
    }
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        key: const Key('clear-messages-dialog'),
        scrollable: true,
        title: const Text('مسح كل الرسائل'),
        content: Text(
          '${count > 0 ? 'هيتحذف $count رسالة محفوظة (المعاملات وقايمة الرسايل '
              'اللي المحلّل مارضيهاش).\n\n' : ''}'
          'وأرصدة حساباتك هترجع صفر${count > 0 ? ' معاهم' : ''} — مش هتفضل '
          'زي ما هي.\n\n'
          '${count > 0 ? 'الحذف وتصفير الأرصدة نهائيين، ومفيش تراجع. ' : 'تصفير الأرصدة نهائي، ومفيش تراجع. '}'
          'حساباتك نفسها وخططك واشتراكاتك وميزانياتك مش هتتلمس.',
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('clear-messages-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('clear-messages-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) {
      _clearingMessages = false;
      return;
    }
    final int deleted = await DatabaseService.instance.clearAllMessages();
    _clearingMessages = false;
    if (!mounted) return;
    await _refreshData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const Key('clear-messages-result'),
        content: Text(deleted == 0
            ? 'الأرصدة رجعت صفر.'
            : 'اتحذف $deleted رسالة، والأرصدة رجعت صفر.'),
      ),
    );
  }

  /// «إعادة قراءة كل الرسائل»: بتوصف الشغل الأول (كام رسالة، كام صف هيتصلح)
  /// وبعدين بتنفّذه. آمنة لو اتشغلت تاني: التاني بيلاقي صفر تغيير.
  Future<void> _showReparseAll() async {
    final ReparsePlan plan = await DatabaseService.instance.planReparseAll();
    if (!mounted) return;
    if (plan.total == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('مفيش رسايل محفوظة تعيد قراءتها.')),
    );
      return;
    }
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        key: const Key('reparse-preview-dialog'),
        title: const Text('إعادة قراءة كل الرسائل'),
        content: Text(plan.changed == 0
            ? '${arabicCounted(plan.total, one: 'رسالة محفوظة', two: 'رسالتان محفوظتان', few: 'رسائل محفوظة', many: 'رسالة محفوظة')}، وكلها متقراية صح. مفيش حاجة هتتغيّر.'
            : '${arabicCounted(plan.total, one: 'رسالة محفوظة', two: 'رسالتان محفوظتان', few: 'رسائل محفوظة', many: 'رسالة محفوظة')}. ${plan.changed} صف هيتصلح '
                '(النوع والتصنيف وآخر الأرقام والمرجع). '
                'مفيش صف بيتزاد أو بيتمسح، والرصيد مابيتحركش.'),
        actions: <Widget>[
          TextButton(
            key: const Key('reparse-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('reparse-confirm'),
            onPressed: plan.changed == 0
                ? null
                : () => Navigator.of(ctx).pop(true),
            child: const Text('إعادة القراءة'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final int changed = await DatabaseService.instance.reparseAllMessages();
    if (!mounted) return;
    await _refreshData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const Key('reparse-result'),
        content: Text(changed == 0
            ? 'مفيش حاجة اتغيرت.'
            : 'اتقرأت ${plan.total} رسالة، واتصلح $changed صف. مفيش رصيد اتحرك.'),
      ),
    );
  }

  Future<void> _showReviewQueue() async {
    final db = DatabaseService.instance;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ReviewQueuePage(
        load: db.pendingReviewMessages,
        loadIgnored: db.ignoredReviewMessages,
        loadPossibleDuplicates: db.possibleDuplicateReviewMessages,
        loadDuplicateLabels: db.possibleDuplicateLabels,
        dismiss: db.dismissReviewMessage,
        createTransaction: (ReviewTransactionDraft draft) =>
            db.createTransactionFromReviewMessage(
          reviewId: draft.reviewId,
          title: draft.title,
          type: draft.type,
          amount: draft.amount,
          category: draft.category,
          date: draft.date,
          accountId: draft.accountId,
        ),
        createTransactionOnAccounts: (ReviewTransactionDraft draft) async {
          final List<int> rows =
              await db.createTransactionFromReviewMessageOnAccounts(
            reviewId: draft.reviewId,
            accountIds: draft.accountIds,
            title: draft.title,
            type: draft.type,
            amount: draft.amount,
            category: draft.category,
            date: draft.date,
          );
          return rows.length;
        },
        loadAccounts: db.getAccounts,
        matchAccounts: (String sender, String body) async {
          final List<Map<String, Object?>> matches =
              await DatabaseService.matchingAccountsForSms(sender, body);
          return <Map<String, dynamic>>[
            for (final Map<String, Object?> account in matches)
              <String, dynamic>{...account},
          ];
        },
      ),
    ));
    if (mounted) await _refreshData();
  }

  Future<void> _showUnlinkedTransactions() async {
    final db = DatabaseService.instance;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => UnlinkedTransactionsPage(
        load: db.loadUnlinkedTransactions,
        assign: db.assignUnlinkedTransactions,
        undo: db.undoManualAssignment,
        effect: DatabaseService.balanceEffectOf,
      ),
    ));
    if (mounted) await _refreshData();
  }

  /// النسخة التلقائية: نفس المخزن اللي القفل بيستخدمه (app_meta).
  late final AutoBackupStore _autoBackupStore =
      AutoBackupStore(DatabaseService.instance);
  final AutoBackupScheduler _autoBackupScheduler =
      const WorkManagerAutoBackupScheduler();

  /// بيعمل نسخة واحدة دلوقتي ويرجّع مسارها **بره** التطبيق. بيرجّع null لو
  /// فشلت.
  Future<String?> _runAutoBackupNow() async {
    try {
      return await AutoBackupRunner(
        store: _autoBackupStore,
        storage: const DownloadsBackupStorage(),
        exportArchive: DatabaseService.instance.exportBackupArchive,
      ).run();
    } catch (e) {
      debugPrint('AUTO_BACKUP_FAILED >>> $e');
      return null;
    }
  }

  /// بتنفّذ النسخة لو عدّى موعدها الأسبوعي. بتتنادى مع الفتح والرجوع من
  /// الخلفية — مفيش تنفيذ في الخلفية من غير ما التطبيق يتفتح، وده مكتوب في
  /// صف الإعدادات.
  /// بترجّع الإعدادات اللي قارتها، عشان اللي جاي في نفس السلسلة يستخدمها من
  /// غير قراءة تانية.
  Future<AutoBackupSettings?> _maybeRunAutoBackup() async {
    if (!mounted) return null;
    try {
      final AutoBackupSettings settings = await _autoBackupStore.read();
      if (!mounted) return null;
      if (isAutoBackupDue(now: DateTime.now(), settings: settings)) {
        await _runAutoBackupNow();
      }
      return settings;
    } catch (e) {
      debugPrint('AUTO_BACKUP_CHECK_FAILED >>> $e');
      return null;
    }
  }

  void _openMonthlyReport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MonthlyReportPage(
          load: () => DatabaseService.instance.getTransactions(),
          now: debugMonthlyReportNow,
        ),
      ),
    );
  }

  /// Connects Settings to the dashboard actions.
  Widget _buildSettingsTab() {
    return SettingsPage(
      isDarkMode: widget.isDarkMode,
      navySkin: widget.navySkin,
      onToggleNavySkin: widget.onToggleNavySkin,
      userName: _userName,
      onEditUserName: _editUserName,
      paydayDay: _paydayDay,
      onEditPayday: _editPayday,
      onToggleTheme: widget.onToggleTheme,
      onBackupRestore: _showBackupRestoreModal,
      onInstalments: () => _openInstalments(),
      onImportOldSms: _importOldSmsInbox,
      onSyncAccounts: _showAccountSync,
      unlinkedCount:
          _unlinkedCount,
      onUnlinkedTransactions: _showUnlinkedTransactions,
      reviewCount: reviewCount,
      onReviewMessages: _showReviewQueue,
      onReparseAll: _showReparseAll,
      onClearMessages: _confirmClearMessages,
      showTestTools: kShowTestMenu,
      onManualTests: _openManualTests,
      onSmsSimulator: _showSmsSimulatorModal,
      onBenchmark: _runMandatory1000MessagesTest,
      simulatedCount: _simulatedCount,
      onSimulatedTransactions: _openSimulatedTransactions,
      rulesCount: rulesCount,
      onCategoryRules: _showMerchantRules,
      keywordsCount: keywordsCount,
      onKeywords: _showKeywords,
      lock: widget.lock,
      onContact: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ContactScreen()),
      ),
      onCrashLog: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const CrashLogScreen()),
      ),
      onExportRawMessages: _exportRawMessages,
      onWhatsNew: _showWhatsNewFromSettings,
      onMonthlyReport: _openMonthlyReport,
      autoBackup: _autoBackupStore,
      onRunAutoBackup: _runAutoBackupNow,
      autoBackupScheduler: _autoBackupScheduler,
    );
  }

  Widget _buildLegendItem(String title, String percent, Color color,
      {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null)
                  Icon(icon, size: 13, color: color)
                else
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(title, style: const TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(percent,
              style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontWeight: FontWeight.bold,
                  fontSize: 12)),
        ],
      ),
    );
  }

  /// تأكيد حذف حساب: بيقول للمستخدم إيه اللي بيروح وإيه اللي بيفضل قبل ما يوافق.
  ///
  /// الرسايل مابتتمسحش مع الحساب — بتفصل عنه وتبقى «من غير حساب» وبتفضل في
  /// المجاميع — فالجملة لازم تقول ده، وإلا المستخدم يتفاجئ بمصروف فضل بعد ما
  /// مسح الحساب.
  Future<void> _confirmDeleteAccount(Map<String, dynamic> account) async {
    final int accountId = account['id'] as int;
    final int linked =
        await DatabaseService.instance.countTransactionsForAccount(accountId);
    if (!mounted) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AccountDeleteDialog(
        bankName: account['bank_name'] as String,
        last4: account['last4'] as String,
        transactionCount: linked,
      ),
    );
    if (confirmed != true) return;
    final int detached =
        await DatabaseService.instance.deleteAccountCascade(accountId);
    await _refreshData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(detached == 0
                ? 'اتحذف الحساب.'
                : 'اتحذف الحساب. $detached معاملة بقت من غير حساب '
                    'ولسه محسوبة في المجاميع.')),
      );
    }
  }

  /// فتح قائمة الاختبار اليدوي. الحراسة جوه الدالة نفسها، وkShowTestMenu
  /// ثابت وقت الترجمة، فالكود ده بيتشال من نسخة release بالكامل.
  void _openManualTests() {
    if (!kShowTestMenu) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ManualTestsScreen()),
    );
  }

  /// لون/اسم البنك اللي بيتعرض في بطاقة المعاملة، من مُرسل الرسالة.
  /// لو المُرسل مش معروف بنستخدم اسم الحساب نفسه، وما بنخترعش هوية بنك.
  BankCardTheme _bankThemeForTransaction(
      Map<String, dynamic> tx, Map<String, dynamic>? account) {
    final String sender =
        (tx['source_sender'] ?? '').toString().trim().toLowerCase();
    String? id;
    if (sender.contains('cib')) {
      id = 'cib';
    } else if (sender.contains('nbe')) {
      id = 'nbe';
    } else if (sender.contains('bm') ||
        sender.contains('misr') ||
        sender.contains('مصر')) {
      id = 'banque_misr';
    } else if (sender.contains('qnb')) {
      id = 'qnb';
    } else if (sender.contains('instapay') || sender.contains('ipn')) {
      id = 'instapay';
    } else if (sender.contains('vf') || sender.contains('vodafone')) {
      id = 'vodafone_cash';
    } else if (sender.contains('alex')) {
      id = 'alex_bank';
    }
    final BankCardTheme? known = id == null ? null : kBankCardThemes[id];
    if (known != null) return known;
    final String label =
        (account?['bank_name'] ?? tx['source_sender'] ?? 'غير معروف').toString();
    return BankCardTheme(
      id: 'unknown',
      nameAr: label,
      nameEn: label,
      primary: const Color(0xFF37474F),
      secondary: const Color(0xFF263238),
      pattern: CardPattern.diagonalLines,
      logoLetters: label.length <= 3 ? label : label.substring(0, 3),
      source: ThemeSource.estimate,
      sourceNote: 'مفيش هوية محفوظة للمُرسل ده، فاستخدمنا لون محايد.',
    );
  }

  /// تفاصيل المعاملة: البطاقة الكاملة زي ما البنك بعتها، وتحتها التحكم اللي
  /// بيخلي الصف في القائمة يتغيّر فوراً: النوع، الحساب، اسم المتجر، والتصنيف.
  Future<void> _showTransactionDetail(Map<String, dynamic> tx) async {
    Map<String, dynamic> current = Map<String, dynamic>.from(tx);
    final TextEditingController merchantController =
        TextEditingController(text: current['title']?.toString() ?? '');

    final double cardWidth = MediaQuery.sizeOf(context).width - 32;

    // سجل آخر تغيير عشان «تراجع». الشريط بيظهر جوه الورقة: أي SnackBar على
    // الشاشة اللي وراها بيختفي تحت الورقة، فالتراجع لازم يبقى في نفس المكان
    // اللي حصل فيه التغيير.
    Map<String, dynamic>? undoBefore;

    // القاعدة اللي اتعلّمت من آخر تعديل تصنيف، والتصنيف اللي كان محفوظ قبلها،
    // عشان «تراجع» يرجّع الاتنين مع بعض: الصف والقاعدة.
    String? learnedRuleKey;
    String? learnedRulePrevious;

    Map<String, dynamic>? accountFor(Map<String, dynamic> row) {
      for (final Map<String, dynamic> a in accounts) {
        if (a['id'] == row['account_id']) return a;
      }
      return null;
    }

    /// بيحفظ التغيير، وبعدين بيقرا الصف من جديد ويعيد بناء الورقة والقائمة،
    /// فالصف والمجاميع بيتغيّروا قبل ما الورقة تتقفل.
    Future<void> apply(
      StateSetter setSheetState, {
      String? type,
      int? accountId,
      bool clearAccount = false,
      String? title,
      String? category,
      String? label,
    }) async {
      final Map<String, dynamic> before =
          Map<String, dynamic>.from(current);
      if (category != null &&
          category != (current['category'] ?? '').toString()) {
        final String? key = ruleKeyFor(current['title']?.toString());
        if (key != null) {
          learnedRulePrevious = await DatabaseService.instance
              .learnMerchantRule(
                  merchant: current['title']?.toString() ?? '',
                  category: category);
          learnedRuleKey = key;
        }
      }
      await DatabaseService.instance.updateTransactionFields(
        current['id'] as int,
        type: type,
        accountId: accountId,
        clearAccount: clearAccount,
        title: title,
        category: category,
      );
      await _refreshData();
      final Map<String, dynamic> updated = transactions.firstWhere(
        (Map<String, dynamic> t) => t['id'] == current['id'],
        orElse: () => current,
      );
      if (!mounted) return;
      undoBefore = before;
      setSheetState(() => current = Map<String, dynamic>.from(updated));
    }

    /// بترجّع الصف لحالته قبل آخر تغيير — النوع والاسم والتصنيف والحساب —
    /// وبعدها بتقرا القائمة من جديد فالمجاميع بترجع زي ما كانت.
    Future<void> undo(StateSetter setSheetState) async {
      final Map<String, dynamic>? before = undoBefore;
      if (before == null) return;
      final String? learnedKey = learnedRuleKey;
      if (learnedKey != null) {
        // التراجع بيرجّع اللي اتعلم كمان، مش الصف بس: قاعدة اتكتبت من
        // تعديل اترجع كانت هتفضل شغالة من غير ما حد يشوفها.
        await DatabaseService.instance
            .restoreMerchantRule(learnedKey, learnedRulePrevious);
        learnedRuleKey = null;
        learnedRulePrevious = null;
      }
      await DatabaseService.instance.restoreTransactionFields(
        current['id'] as int,
        type: (before['type'] ?? 'debit').toString(),
        title: (before['title'] ?? '').toString(),
        category: (before['category'] ?? '').toString(),
        accountId: before['account_id'] as int?,
        manualAccountChoice: before['manual_account_choice'] as int?,
      );
      await _refreshData();
      final Map<String, dynamic> restored = transactions.firstWhere(
        (Map<String, dynamic> t) => t['id'] == current['id'],
        orElse: () => before,
      );
      if (!mounted) return;
      undoBefore = null;
      setSheetState(() => current = Map<String, dynamic>.from(restored));
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) {
          final Map<String, dynamic>? account = accountFor(current);
          final AppCategory cat =
              categoryFor(current['category']?.toString());
          final String type = (current['type'] ?? 'debit').toString();
          final DateTime? when = DateTime.tryParse(
              (current['received_at'] ?? current['created_at'] ?? '')
                  .toString());
          String two(int v) => v.toString().padLeft(2, '0');
          // آخر الأرقام اللي الرسالة كتبتها. الصفوف القديمة (قبل عمود
          // account_tail) بتتحسب بإعادة قراءة نصها، عشان ما نسمّيهاش
          // «الرسالة مافهاش رقم» وهي فيها.
          final String? messageTail = (current['account_tail'] ??
                  EgyptSmsParser.parse(
                          '${current['source_sender'] ?? ''}',
                          '${current['raw_sms'] ?? ''}')
                      ?.last4Digits)
              ?.toString();
          // اقتراح ربط بلمسة واحدة: الذيل بيطابق حساب واحد مفتوح. التطبيق
          // ما بيربطش لوحده — اسم المرسل مش دليل — بس بيقترح، والمستخدم هو
          // اللي بيقرر. لو أكتر من حساب طابق، مفيش اقتراح.
          Map<String, dynamic>? suggestedAccount() {
            if (current['account_id'] != null) return null;
            final String? tail = messageTail;
            if (tail == null) return null;
            final bool maskedTail = !RegExp(r'^\d+$').hasMatch(tail);
            final String visible =
                RegExp(r'\d+').firstMatch(tail)?.group(0) ?? '';
            final List<Map<String, dynamic>> candidates = accounts.where((a) {
              if (a['closed_at'] != null) return false;
              final String stored = normalizeLast4('${a['last4']}');
              if (!maskedTail) return stored == tail;
              return visible.length >= 3 && stored.endsWith(visible);
            }).toList();
            return candidates.length == 1 ? candidates.single : null;
          }

          final TransactionCardData data = TransactionCardData(
            bankTheme: _bankThemeForTransaction(current, account),
            amount: (current['amount'] as num).toDouble(),
            direction: type == 'credit'
                ? TxDirection.income
                : (type == 'transfer'
                    ? TxDirection.transfer
                    : TxDirection.expense),
            merchant: current['title']?.toString(),
            dateText: when == null
                ? null
                : '${two(when.day)}/${two(when.month)}/${when.year}',
            timeText:
                when == null ? null : '${two(when.hour)}:${two(when.minute)}',
            // ذيل المحفظة هو رقم الطرف التاني، وبيتعرض بدل «مش مقروء» لأن
            // الرسالة فيها رقم فعلاً.
            last4: messageTail ??
                walletTailFromRow(current) ??
                account?['last4']?.toString(),
            noAccountNumber: messageTail == null &&
                walletTailFromRow(current) == null &&
                account == null,
            rawText: (current['raw_sms'] ?? '').toString(),
            // رقم البنك من السجل، و«كارت ائتمان» من نوع الحساب نفسه: نفس
            // الرقم على حساب جاري رصيد، وعلى كارت ائتمان حد متاح.
            bankNumber: bankNumberFor('${current['source_sender'] ?? ''}'),
            isCreditCard:
                '${account?['account_type'] ?? ''}' == 'credit_card',
            // الرسالة نفسها بتقول الحد المتاح على كارت الائتمان، والكارت
            // بيعرضه بالاسم الصح بدل ما يسيبه مخفي.
            availableLimit:
                '${account?['account_type'] ?? ''}' == 'credit_card'
                    ? EgyptSmsParser.parse(
                            '${current['source_sender'] ?? ''}',
                            '${current['raw_sms'] ?? ''}')
                        ?.newAvailableCredit
                    : null,
          );

          return Directionality(
            textDirection: TextDirection.rtl,
            child: ConstrainedBox(
              // الورقة ليها سقف ارتفاع، فالتحكم بيسكرول وشريط «تراجع» بيفضل
              // مثبّت في القاع ومش بيحتاج سكرول.
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.9),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 12,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('تفاصيل المعاملة',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  TransactionCard(data: data, width: cardWidth),
                  const SizedBox(height: 18),

                  // الاتجاه C: البطاقة فوق، وتحتها تحكم له وزن حقيقي — كبسولة
                  // مجمّعة للنوع بارتفاع لمس 44، وصفوف بارتفاع 52 بقيم واضحة.
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      children: <Widget>[
                        _typeSegment(context, 'debit', 'مصروف',
                            Icons.arrow_upward, type,
                            () => apply(setSheetState,
                                type: 'debit', label: 'مصروف')),
                        _typeSegment(context, 'credit', 'دخل',
                            Icons.arrow_downward, type,
                            () => apply(setSheetState,
                                type: 'credit', label: 'دخل')),
                        _typeSegment(context, 'transfer', 'تحويل',
                            Icons.swap_horiz, type,
                            () => apply(setSheetState,
                                type: 'transfer', label: 'تحويل')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // الحساب.
                  InkWell(
                    key: const Key('tx-account-row'),
                    onTap: () async {
                      final int? picked = await _pickAccountForTransaction(
                          account?['id'] as int?);
                      if (picked == null) return;
                      await apply(setSheetState,
                          accountId: picked == -1 ? null : picked,
                          clearAccount: picked == -1,
                          label: 'الحساب');
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: _sheetValueRow(
                      context,
                      icon: Icons.account_balance,
                      iconColor: AppColors.secondaryText(context),
                      label: 'الحساب',
                      value: account == null
                          ? 'مش مرتبط بحساب'
                          : '${account['bank_name']} • ***${account['last4']}',
                      hint: account == null,
                    ),
                  ),
                  if (suggestedAccount() != null) ...<Widget>[
                    const SizedBox(height: 8),
                    InkWell(
                      key: const Key('tx-suggest-account'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => apply(setSheetState,
                          accountId: suggestedAccount()!['id'] as int,
                          label: 'الحساب'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withOpacity(0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(Icons.link,
                                size: 18,
                                color: Theme.of(context).colorScheme.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'اربط بـ '
                                '${bankDisplayName('${suggestedAccount()!['bank_name']}')}'
                                ' • ${suggestedAccount()!['last4']}',
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                            Text('بلمسة',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.secondaryText(context))),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),

                  // التصنيف: أيقونة السجل في حبة ملوّنة.
                  InkWell(
                    key: const Key('tx-category-row'),
                    onTap: () async {
                      final AppCategory? picked =
                          await _pickCategoryForTransaction(cat.id);
                      if (picked == null) return;
                      await apply(setSheetState,
                          category: picked.id, label: picked.nameAr);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: _sheetValueRow(
                      context,
                      icon: cat.icon,
                      iconColor: cat.color,
                      label: 'التصنيف',
                      value: cat.nameAr,
                      pill: cat,
                    ),
                  ),
                  if (current['category_rule'] != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Container(
                      key: const Key('tx-category-rule-note'),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .scaffoldBackgroundColor
                            .withOpacity(0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.auto_awesome,
                              size: 16,
                              color: AppColors.secondaryText(context)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'التصنيف ده جاي من قاعدة اتعلمتها من تعديلك '
                              'على «${current['category_rule']}».',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.secondaryText(context)),
                            ),
                          ),
                          TextButton(
                            key: const Key('tx-category-rule-delete'),
                            onPressed: () async {
                              await DatabaseService.instance
                                  .deleteMerchantRule(
                                      current['category_rule'].toString());
                              await DatabaseService.instance
                                  .updateTransactionFields(current['id'] as int,
                                      clearCategoryRule: true);
                              await _refreshData();
                              final Map<String, dynamic> updated =
                                  transactions.firstWhere(
                                (Map<String, dynamic> t) =>
                                    t['id'] == current['id'],
                                orElse: () => current,
                              );
                              if (!mounted) return;
                              setSheetState(() => current =
                                  Map<String, dynamic>.from(updated));
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(const SnackBar(
                                    content: Text(
                                        'القاعدة اتشالت. الرسايل الجديدة هترجع للتصنيف التلقائي.')));
                            },
                            child: const Text('امسح القاعدة'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),

                  // اسم المتجر: نفس ارتفاع الصفوف، والقيمة قابلة للتعديل.
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.storefront,
                            size: 20, color: AppColors.secondaryText(context)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            key: const Key('tx-merchant-field'),
                            controller: merchantController,
                            textInputAction: TextInputAction.done,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700),
                            decoration: InputDecoration(
                              labelText: 'اسم المتجر',
                              labelStyle: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.secondaryText(context)),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                            onSubmitted: (String value) => apply(
                                setSheetState,
                                title: value,
                                label: 'اسم المتجر'),
                          ),
                        ),
                        IconButton(
                          key: const Key('tx-merchant-save'),
                          tooltip: 'حفظ الاسم',
                          icon: const Icon(Icons.check,
                              color: Color(0xFF10B981), size: 20),
                          onPressed: () => apply(setSheetState,
                              title: merchantController.text,
                              label: 'اسم المتجر'),
                        ),
                      ],
                    ),
                  ),

                ],
              ),
            ),
                  ),
                  if (undoBefore != null)
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.check_circle,
                                  size: 16, color: Color(0xFF10B981)),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text('اتحفظ التغيير',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              TextButton(
                                key: const Key('tx-undo'),
                                onPressed: () => undo(setSheetState),
                                child: const Text('تراجع'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    merchantController.dispose();
  }

  /// قطعة واحدة من كبسولة النوع: ارتفاع لمس كامل وحالة اختيار واضحة.
  Widget _typeSegment(BuildContext context, String value, String label,
      IconData icon, String current, VoidCallback onTap) {
    final bool selected = current == value;
    return Expanded(
      child: GestureDetector(
        key: Key('tx-type-$value'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF10B981) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon,
                  size: 16,
                  color: selected
                      ? Colors.white
                      : AppColors.secondaryText(context)),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? Colors.white
                          : AppColors.secondaryText(context))),
            ],
          ),
        ),
      ),
    );
  }

  /// صف قيمة في ورقة التفاصيل: أيقونة، تسمية صغيرة باهتة، القيمة تقيلة على
  /// الطرف، وسهم. التصنيف بياخد حبّة ملوّنة بأيقونة السجل.
  Widget _sheetValueRow(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    bool hint = false,
    AppCategory? pill,
  }) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 12),
          Text(label,
              style: TextStyle(
                  fontSize: 12, color: AppColors.secondaryText(context))),
          const Spacer(),
          if (pill != null)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: pill.color.withOpacity(0.16),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(pill.icon, size: 14, color: pill.color),
                  const SizedBox(width: 5),
                  Text(pill.nameAr,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: pill.color)),
                ],
              ),
            )
          else
            Flexible(
              child: Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: hint
                          ? AppColors.debit(context)
                          : Theme.of(context).textTheme.bodyMedium?.color)),
            ),
          const SizedBox(width: 6),
          Icon(AppIcons.caretLeft,
              size: 18, color: AppColors.secondaryText(context)),
        ],
      ),
    );
  }

  /// اختيار حساب للمعاملة. بترجع `-1` لـ«من غير حساب»، و`null` لو المستخدم
  /// قفل الورقة من غير ما يختار.
  Future<int?> _pickAccountForTransaction(int? currentId) async {
    final List<Map<String, dynamic>> open = accounts
        .where((Map<String, dynamic> a) => a['closed_at'] == null)
        .toList();
    return showModalBottomSheet<int>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text('اربط المعاملة بحساب',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              if (open.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Text(
                      'مفيش حسابات مضافة. ضيف حساب من الرئيسية الأول، وبعدين اربط المعاملة بيه.'),
                ),
              for (final Map<String, dynamic> a in open)
                ListTile(
                  key: Key('tx-account-${a['id']}'),
                  leading: Icon(Icons.account_balance,
                      color: a['id'] == currentId
                          ? const Color(0xFF10B981)
                          : AppColors.secondaryText(context)),
                  title: Text(a['bank_name'].toString(),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('***${a['last4']}'),
                  trailing: a['id'] == currentId
                      ? const Icon(Icons.check, color: Color(0xFF10B981))
                      : null,
                  onTap: () => Navigator.pop(context, a['id'] as int),
                ),
              ListTile(
                key: const Key('tx-account-none'),
                leading: Icon(Icons.link_off,
                    color: AppColors.secondaryText(context)),
                title: const Text('من غير حساب'),
                onTap: () => Navigator.pop(context, -1),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  /// اختيار تصنيف من السجل نفسه.
  Future<AppCategory?> _pickCategoryForTransaction(String currentId) async {
    return showModalBottomSheet<AppCategory>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text('اختار التصنيف',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              for (final AppCategory c in kAllCategories)
                ListTile(
                  key: Key('tx-category-${c.id}'),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(c.icon, size: 18, color: c.color),
                  ),
                  title: Text(c.nameAr),
                  // التصنيف المخصص اسمه الإنجليزي هو نفسه العربي، فالسطر
                  // التاني بيبقى تكرار. بيظهر بس لما يضيف حاجة.
                  subtitle: c.nameEn.trim() == c.nameAr.trim()
                      ? null
                      : Text(c.nameEn,
                          style: TextStyle(
                              fontSize: 11,
                              color: AppColors.secondaryText(context))),
                  trailing: c.id == currentId
                      ? const Icon(Icons.check, color: Color(0xFF10B981))
                      : null,
                  onTap: () => Navigator.pop(context, c),
                ),
              ListTile(
                key: const Key('new-category-row'),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.add,
                      size: 18, color: Color(0xFF10B981)),
                ),
                title: const Text('+ تصنيف جديد'),
                subtitle: Text('بيتحفظ في حسابك',
                    style: TextStyle(
                        fontSize: 11, color: AppColors.secondaryText(context))),
                onTap: () async {
                  final AppCategory? created = await _createCategoryFromPicker();
                  if (created != null && context.mounted) {
                    Navigator.pop(context, created);
                  }
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  /// شيت الحساب: بيتفتح بالضغط على صف المحفظة أو الحساب في الرئيسية.
  /// «كشف الحساب» بقي هنا بدل أيقونة تالتة في الصف: على 320dp الأيقونة كانت
  /// بتزنق اسم المحفظة، والبند ٦٢ طالب الوصول من الضغط على الحساب.
  Future<void> _showAccountSheet(Map<String, dynamic> account) async {
    final String name = bankDisplayName(account['bank_name'].toString());
    final String last4 = account['last4'].toString();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15)),
                          const SizedBox(height: 2),
                          Text('•••• $last4',
                              style: TextStyle(
                                  color: AppColors.secondaryText(context),
                                  fontSize: 12)),
                        ],
                      ),
                    ),
                    MoneyText(
                      formatMoney(account['balance'] as num),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ],
                ),
              ),
              ListTile(
                key: const Key('account-sheet-statement'),
                leading: Icon(Icons.receipt_long_outlined,
                    color: AppColors.brand(context)),
                title: const Text('كشف الحساب'),
                subtitle: const Text('حركات الحساب شهر بشهر'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext _) => StatementPage(
                        accountId: account['id'] as int,
                        accountName: account['bank_name'].toString(),
                        bankName: account['bank_name'].toString(),
                        // يوم المرتب من الإعدادات: الكشف بس هو اللي بيستخدمه،
                        // وباقي الشاشات بتفضل على الشهر الميلادي.
                        paydayDay: _paydayDay,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                key: const Key('account-sheet-edit'),
                leading: Icon(Icons.edit_outlined,
                    color: AppColors.secondaryText(context)),
                title: const Text('تعديل الحساب'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _showEditAccountDialog(account);
                },
              ),
              ListTile(
                key: const Key('account-sheet-delete'),
                leading: Icon(Icons.delete_outline, color: AppColors.debit(context)),
                title: const Text('حذف الحساب'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _confirmDeleteAccount(account);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  /// تعديل حساب: لو الأرقام زي ما هي بنعدّل في مكانه، ولو اتغيرت بنقفل القديم
  /// ونفتح واحد جديد — بعد ما نقول للمستخدم بالحرف إيه اللي هيحصل.
  /// تعديل حساب موجود: الرصيد، الحد الائتماني للكارت، وكتابات الحساب.
  ///
  /// الكتابات نفس قواعد شاشة الإضافة: بتتوحّد قبل الحفظ، أول كتابة بتفضل في
  /// `accounts.last4`، وأي كتابة تتشال بتسيب رسايلها مربوطة بالحساب — بس
  /// المستخدم بيشوف عددها قبل ما يشيلها.
  Future<void> _showEditAccountDialog(
    Map<String, dynamic> account, {
    bool focusCreditLimit = false,
  }) async {
    final int accountId = account['id'] as int;
    final bool isCredit = isCreditCard('${account['account_type'] ?? ''}');
    final bool legacyAvailable =
        ((account['legacy_available'] as num?)?.toInt() ?? 0) == 1;
    final TextEditingController last4Controller =
        TextEditingController(text: account['last4'].toString());
    final TextEditingController balanceController = TextEditingController(
        text: (account['balance'] as num).toDouble().toStringAsFixed(2));
    final TextEditingController limitController = TextEditingController(
        text: account['credit_limit'] == null
            ? ''
            : (account['credit_limit'] as num).toDouble().toStringAsFixed(2));
    final TextEditingController tailController = TextEditingController();
    // رقم المحفظة الكامل: بيتعرض زي ما هو، وبيتعدّل من هنا. شيت الإضافة كان
    // بيسأل عنه وبعد كده مفيش مكان تصلّحه فيه.
    final TextEditingController walletNumberController =
        TextEditingController(text: '${account['wallet_number'] ?? ''}');
    final bool isWallet = '${account['account_type'] ?? ''}' == 'wallet';
    final List<String> writings = <String>[
      ...await DatabaseService.instance.accountWritings(accountId),
    ];
    final String primary = writings.isEmpty ? '' : writings.first;
    final List<String> removedWritings = <String>[];
    String? tailError;
    String? limitError;

    if (!mounted) return;
    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            void addWriting() {
              final String raw = tailController.text.trim();
              final TailIssue? issue = tailIssue(raw);
              if (issue != null) {
                setDialogState(() => tailError = tailIssueMessage(issue));
                return;
              }
              final String normalized = normalizeAccountTail(raw);
              if (writings.contains(normalized)) {
                setDialogState(() => tailError = 'الكتابة دي مضافة فوق');
                return;
              }
              if (writings.length >= kMaxAccountTails) {
                setDialogState(
                    () => tailError = 'الحد $kMaxAccountTails كتابات للحساب');
                return;
              }
              setDialogState(() {
                writings.add(normalized);
                removedWritings.remove(normalized);
                tailController.clear();
                tailError = null;
              });
            }

            return AlertDialog(
              key: const Key('edit-account-dialog'),
              scrollable: true,
              title: const Text('تعديل الحساب'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextField(
                    key: const Key('edit-account-last4'),
                    controller: last4Controller,
                    keyboardType: TextInputType.text,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 4,
                    decoration: const InputDecoration(
                      labelText: 'آخر 4 (أرقام أو حروف)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (isWallet) ...<Widget>[
                    const SizedBox(height: 8),
                    // العنوان بيقول الرقم كامل، والسطر اللي تحته بيفرّق بينه
                    // وبين خانة آخر الأربع فوقه.
                    TextField(
                      key: const Key('edit-account-wallet-number'),
                      controller: walletNumberController,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'رقم المحفظة (الرقم كامل)',
                        helperText:
                            'الرقم كامل زي ما بييجي في الرسايل — بيتطابق بيه كامل، وآخر أربع أرقام فوق مش بديل عنه.',
                        helperMaxLines: 3,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  // الخانة دي بتخزن `accounts.balance` وبس: للكارت هي
                  // المديونية، ولغيره الرصيد. «الحد المتاح» حاجة تانية وله
                  // خانته تحت، فمينفعش يتكتبوا في نفس العنوان.
                  TextField(
                    key: const Key('edit-account-balance'),
                    controller: balanceController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: accountBalanceLabel(
                          '${account['account_type'] ?? ''}'),
                      helperText: legacyAvailable
                          ? 'الحد مش مسجل، والرقم ده الحد المتاح اللي الرسالة كتبته — أول ما تسجل الحد بيتحول لمديونية.'
                          : accountBalanceHelper(
                              '${account['account_type'] ?? ''}'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (isCredit) ...<Widget>[
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('edit-account-credit-limit'),
                      controller: limitController,
                      autofocus: focusCreditLimit,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'الحد الائتماني',
                        helperText: 'الحد اللي البنك حدده للكارت',
                        errorText: limitError,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text('كتابات الحساب',
                      style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondaryText(context))),
                  const SizedBox(height: 4),
                  Text(
                    'كل شكل الحساب بييجي بيه في رسايل البنك. الأساسي بيفضل زي '
                    'ما هو، والباقي بيتضاف أو يتشال.',
                    style: TextStyle(
                        fontSize: 11, color: AppColors.secondaryText(context)),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final String writing in writings)
                        InputChip(
                          key: Key('edit-account-writing-$writing'),
                          label: Text(
                              writing == primary ? '$writing (الأساسي)' : writing),
                          onDeleted: writing == primary
                              ? null
                              : () => setDialogState(() {
                                    writings.remove(writing);
                                    removedWritings.add(writing);
                                  }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('edit-account-writing-input'),
                          controller: tailController,
                          textCapitalization: TextCapitalization.characters,
                          maxLength: kMaxTailLength,
                          decoration: InputDecoration(
                            labelText: 'كتابة جديدة',
                            errorText: tailError,
                            counterText: '',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        key: const Key('edit-account-writing-add'),
                        onPressed: addWriting,
                        child: const Text('ضيف'),
                      ),
                    ],
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  key: const Key('edit-account-cancel'),
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('إلغاء'),
                ),
                TextButton(
                  key: const Key('edit-account-save'),
                  onPressed: () {
                    // الرصيد بيتفحص هنا مش بعد ما الورقة تتقفل: لو النص مش
                    // رقم، الورقة تفضل مفتوحة واللي كتبه ما يضيعش.
                    if (parseMoneyInput(balanceController.text) == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text(
                                'الرصيد لازم يكون رقم، زي 12500 أو 12,500.00.')),
                      );
                      return;
                    }
                    if (isCredit &&
                        limitController.text.trim().isNotEmpty &&
                        parseMoneyInput(limitController.text) == null) {
                      setDialogState(
                          () => limitError = 'الحد لازم يكون رقم، زي 30000');
                      return;
                    }
                    Navigator.pop(context, true);
                  },
                  child: const Text('حفظ'),
                ),
              ],
            );
          },
        ),
      ),
    );
    if (proceed != true) return;

    final String oldLast4 = normalizeLast4(account['last4'].toString());
    final String newLast4 = trailingLast4(last4Controller.text);
    final double balance = parseMoneyInput(balanceController.text)!;
    if (!isValidLast4(newLast4)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('آخر 4 لازم تكون 4 خانات: أرقام أو حروف.')),
        );
      }
      return;
    }

    // الحد الائتماني بيتحفظ في الحالتين: تغيير الأرقام بيفتح حساب جديد،
    // والحد لازم يروح معاه.
    final double? limit = !isCredit
        ? null
        : (limitController.text.trim().isEmpty
            ? null
            : parseMoneyInput(limitController.text));

    if (newLast4 == oldLast4) {
      await DatabaseService.instance.updateAccountDetails(
        accountId: accountId,
        bankName: account['bank_name'].toString(),
        balance: balance,
      );
      if (isCredit) {
        await DatabaseService.instance.saveAccountCreditLimit(accountId, limit);
      }
      await DatabaseService.instance.saveAccountWritings(accountId, writings);
      if (isWallet) {
        await DatabaseService.instance
            .saveAccountWalletNumber(accountId, walletNumberController.text);
      }
      // عدد الرسايل اللي كانت الكتابات المشالة بتطابقها — بيتقال، مابيتشالش.
      var affected = 0;
      for (final String removed in removedWritings) {
        affected += await DatabaseService.instance
            .messagesMatchedByWriting(accountId, removed);
      }
      await _refreshData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            key: const Key('edit-account-result'),
            content: Text(removedWritings.isEmpty
                ? 'اتحدث الحساب.'
                : 'اتحدث الحساب. شلت ${removedWritings.length} كتابة، و$affected رسالة كانت بتطابقها وفضلت على الحساب زي ما هي.'),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تغيير أرقام الحساب'),
          content: Text(
            'هيتقفل «${account['bank_name']} — ***$oldLast4» ومعاملاته القديمة '
            'تفضل عليه زي ما هي، وهيتفتح حساب جديد بـ***$newLast4 بنفس الرصيد '
            '— يعني عدد الحسابات هيزيد واحد.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('تمام'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    await DatabaseService.instance.replaceAccountWithNewIdentity(
      accountId: accountId,
      bankName: account['bank_name'].toString(),
      accountType: account['account_type'].toString(),
      last4: newLast4,
      balance: balance,
      creditLimit: limit,
      walletNumber:
          isWallet ? walletNumberController.text.trim() : null,
    );
    await _refreshData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'اتقفل الحساب القديم واتفتح حساب جديد بـ***$newLast4.')),
      );
    }
  }

  /// محتوى المحفظة كقائمة عناصر، عشان الرئيسية تحطه تحت كارت الإجمالي مباشرة
  /// بدل ما يبقى تبويب لوحده.
  List<Widget> _walletSections() {
    final openAccounts =
        accounts.where((a) => a['closed_at'] == null).toList();
    final closedAccounts =
        accounts.where((a) => a['closed_at'] != null).toList();
    final cards = openAccounts
        .where((a) => a['account_type'].toString().contains('card'))
        .toList();
    final otherAccounts = openAccounts
        .where((a) => !a['account_type'].toString().contains('card'))
        .toList();

    return <Widget>[
        // شريط ممتلئ زي المرجع، مش إطار.
        SizedBox(
          height: 46,
          child: ElevatedButton.icon(
            key: const Key('home-add-account'),
            // اللون من الثيم: أخضر الهوية في الفاتح بيبقى #0B7C56 مع نص
            // أبيض (7.05:1)، وفي الغامق والكحلي الثيم بيدي النص الغامق
            // المناسب. الزرار نفسه (الارتفاع والحواف والظل) زي ما هو.
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _showAddCardDialog,
            icon: const Icon(Icons.add_card, size: 20),
            label: const Text('إضافة حساب أو بطاقة بنكية',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ),
        ),
        const SizedBox(height: 20),

        if (cards.isNotEmpty) ...[
          _buildCardsCarousel(cards),
          const SizedBox(height: 18),
        ],

        if (accounts.isEmpty)
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Text('اضغط على "+ إضافة حساب أو بطاقة بنكية" بالأعلى لربط بطاقاتك.'),
            ),
          )
        else if (otherAccounts.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text('كل حساباتك بطاقات بنكية، ومعروضة فوق.',
                style: TextStyle(color: AppColors.secondaryText(context), fontSize: 12)),
          )
        else ...[
          SectionHeader(title: 'الحسابات والمحافظ المرتبطة'),
          const SizedBox(height: 12),
        ],
        // البطاقات معروضة في الكاروسيل فوق، فمينفعش تتكرر هنا؛ القائمة للمحافظ والحسابات بس.
        if (otherAccounts.isNotEmpty) SizedBox(
          height: 138,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: otherAccounts.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (BuildContext ctx, int index) {
            final Map<String, dynamic> acc = otherAccounts[index];
            final String name = acc['bank_name'].toString();
            final String display = bankDisplayName(name);
            final String last4 = acc['last4'].toString();
            return GestureDetector(
              key: Key('account-row-${acc['id']}'),
              // الصف كله بيفتح شيت الحساب، و«كشف الحساب» جواه — مش أيقونة تالتة
              // في الصف: على 320dp كانت بتزنق اسم المحفظة، والبند ٦٢ أصلاً
              // طالب الوصول من الضغط على الحساب.
              onTap: () => _showAccountSheet(acc),
              child: Container(
                width: 232,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                ),
                child: Row(
                children: [
                  _bankLogoTile(name),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // على ٣٢٠ اسم المحفظة كان بيتقص («فودافون ...»)
                        // ونوعها كمان («محفظة إلكترون...»). الاتنين بيصغروا
                        // بدل ما يتقصوا، زي اسم البنك على الكارت.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(display,
                              maxLines: 1,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14)),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            '${_accountKindLabel('${acc['account_type']}')} •••• $last4',
                            maxLines: 1,
                            style: TextStyle(
                                color: AppColors.secondaryText(context),
                                fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      SizedBox(width: 96, child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: MoneyText(
                          formatMoney(acc['balance'] as num),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                      )),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: Key('account-edit-${acc['id']}'),
                            tooltip: 'تعديل الحساب',
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints.tightFor(
                                width: 30, height: 30),
                            icon: Icon(Icons.edit_outlined,
                                size: 18,
                                color: AppColors.secondaryText(context)),
                            onPressed: () => _showEditAccountDialog(acc),
                          ),
                          IconButton(
                            key: Key('account-delete-${acc['id']}'),
                            tooltip: 'حذف الحساب',
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints.tightFor(
                                width: 30, height: 30),
                            icon: Icon(Icons.delete_outline,
                                size: 18, color: AppColors.debit(context)),
                            onPressed: () => _confirmDeleteAccount(acc),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            );
            },
          ),
        ),

        if (closedAccounts.isNotEmpty) ...[
          const SizedBox(height: 10),
          SectionHeader(title: 'حسابات مقفولة'),
          const SizedBox(height: 4),
          Text('أرقامها اتغيرت، ومعاملاتها القديمة محفوظة عليها.',
              style: TextStyle(
                  color: AppColors.secondaryText(context), fontSize: 11)),
          const SizedBox(height: 10),
          ...closedAccounts.map((acc) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: AppColors.secondaryText(context).withOpacity(0.25)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${acc['bank_name']} — ***${acc['last4']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 2),
                        Text('مقفول — معاملاته محفوظة',
                            style: TextStyle(
                                color: AppColors.secondaryText(context),
                                fontSize: 11)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'حذف الحساب ومعاملاته',
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints.tightFor(width: 32, height: 32),
                    icon: Icon(Icons.delete_outline,
                        size: 20, color: AppColors.debit(context)),
                    onPressed: () => _confirmDeleteAccount(acc),
                  ),
                ],
              ),
            );
          }),
        ],
    ];
  }

  /// وجه البطاقة: شريحة مرسومة، علامة الاتصال اللاتلامسي، لوجو البنك في مربع،
  /// والاسم والمبلغ على هرمية واضحة (تصنيف صغير باهت فوق رقم كبير تقيل).
  Widget _buildCardSurface(
    Map<String, dynamic> card,
    BankCardTheme theme, {
    bool shadow = true,
    bool bare = false,
  }) {
    final String bankName = card['bank_name'].toString();
    final bool isCredit = card['account_type'] == 'credit_card';
    // كارت جاي من 1.7.1 لسه مالوش حد: الرقم المخزّن هو «الحد المتاح» اللي
    // الرسالة كتبته، مش المديونية. ما ينفعش يتعرض تحت اسم «المستحق».
    final bool legacyAvailable =
        ((card['legacy_available'] as num?)?.toInt() ?? 0) == 1;
    final double cardBalance = (card['balance'] as num).toDouble();
    final List<Color> gradientColors = <Color>[theme.primary, theme.secondary];
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: gradientColors[0].withOpacity(0.45),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      // الـpattern جزء من هوية البنك في الثيم، ومكانه سطح الكارت مش الأيقونة.
      // الـClipRRect عشان الرسم ما يطلعش بره الاستدارة، والـIgnorePointer عشان
      // ما يبلعش أي لمسة موجّهة للكارت. الكارت اللي ورا (bare) بياخده كمان:
      // طرفه اللي بيبان جزء من كارت.
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _CardPatternPainter(theme.pattern)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: bare
                  ? const SizedBox.shrink()
                  : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              // اللوجو في ركن البطاقة، والاسم جنبه، والشريحة على الطرف التاني.
              _bankLogoSquare(bankName, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // الاسم الطويل بيصغر بدل ما يتقص: «البنك التجاري الدولي»
                    // بياخد 194dp على 320dp وكارت معاه بلاطة ولوجو، فالقص
                    // كان بيخلّي الاسم «البنك التجا…». FittedBox بيحافظ على
                    // سطر واحد وبيمنع القص في أي مقاس خط.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        bankDisplayName(bankName),
                        maxLines: 1,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15),
                      ),
                    ),
                    // «محفظة إلكترونية» كانت بتتقص على ٣٢٠ لأن جنبها لوجو
                    // وشريحة الاتصال. بتصغر بدل ما تتقص، زي اسم البنك فوقها.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        _getCardTypeLabel('${card['account_type']}'),
                        maxLines: 1,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 10),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // الشريحة اتشالت: تفاصيلها (سبع خطوط تلامس) مش بتترسم صح على
              // 2x، وكتلة ذهبية تانية جانب المبلغ بتزاحمه. الاتصال اللاتلامسي
              // لوحده على الطرف، واللوجو على اليمين، والاسم في النص.
              const ContactlessGlyph(size: 22),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // الكارت كان بيكتب الرصيد «الحد الائتماني المتاح»، وده كان
              // بيناقض تنبيه «حدد الحد الائتماني» فوقه: سطر بيقول الحد مش
              // مسجّل، وسطر تاني بيسمّي رقم الحد. الرقم اللي على الكارت هو
              // الرصيد (المديونية)، فبيتسمّى باسمه، والحد بيتكتب في سطر
              // لوحده لما يكون مسجّل فعلاً.
              Text(
                // رصيد سالب على الكارت مش خطأ: المتاح بقى أكتر من الحد، يعني
                // عليه فلوس له هو. بيتسمّى باسمه بدل «المستحق» بالسالب.
                !isCredit
                    ? 'رصيد الحساب'
                    : (legacyAvailable
                        ? 'الحد الائتماني المتاح'
                        : (cardBalance < 0
                            ? 'رصيد دائن على الكارت'
                            : 'المستحق على الكارت')),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                // أبيض صريح مش 70%: على خطوط النقشة الأبيض70 بينزل لـ3.86:1،
                // والأبيض الصريح 5.98:1 — والاتنين على 11px.
                style: const TextStyle(
                    color: Colors.white, fontSize: 11, height: 1.2),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: MoneyText(
                  formatMoney(card['balance'] as num),
                  textDirection: TextDirection.ltr,
                  maxLines: 1,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 26,
                      height: 1.1),
                ),
              ),
              // الحد الائتماني المسجّل بيظهر في سطر لوحده تحت الرصيد، عشان
              // يبان الفرق بين «المستحق» و«الحد».
              if (isCredit && card['credit_limit'] != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  'الحد الائتماني ${formatMoney(card['credit_limit'] as num)}',
                  key: const Key('card-credit-limit-line'),
                  textDirection: TextDirection.rtl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 10, height: 1.2),
                ),
              ],
            ],
          ),
          Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    '****  ****  ****  ${card['last4']}',
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    style: const TextStyle(
                        color: Colors.white, letterSpacing: 2, fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Text('صالحة حتى',
                  style: TextStyle(color: Colors.white, fontSize: 10)),
              const SizedBox(width: 4),
              const Text('12/28',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: Colors.white70, fontSize: 11)),
            ],
          ),
        ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// مربع اللوجو في صف الحساب: أبيض على الغامق، رمادي فاتح على الفاتح، عشان
  /// يفضل واضح في الثيمين. نفس المقاس في الحالتين، فملف اللوجو لما يوصل
  /// بيدخل من غير ما الصف يتحرك.
  Widget _bankLogoTile(String bankName, {double size = 42}) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final int? number = bankNumberFor(bankName);
    // العلامة العريضة (wideMark في السجل) بتاخد بلاطة بعرض الضعف. البادج كان
    // بيطلب ٢×size من جوه، بس المربع الثابت ٤٢ كان بيقصّه لـ٣٤، فاللوك-أب
    // كان بيترسم صغير (فودافون كاش ٣٤×١٣). والبلاطة بقت بلون العلامة نفسه،
    // فمفيش بلاطة بيضا ورا بلاطة غامقة.
    final bool wide = bankLogoIsWide(number);
    return Container(
      width: wide ? size * 2 : size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bankLogoPlateColor(number, dark: isDark),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
            color: AppColors.secondaryText(context).withOpacity(0.18)),
      ),
      child: BankLogoBadge(
        number: number,
        monogram: bankMonogram(bankName),
        arabicName: bankName,
        size: size - 8,
        dark: isDark,
      ),
    );
  }

  String _accountKindLabel(String type) {
    switch (type) {
      case 'credit_card':
        return 'بطاقة ائتمان';
      case 'debit_card':
        return 'حساب جاري';
      case 'wallet':
        return 'محفظة إلكترونية';
      default:
        return 'حساب بنكي';
    }
  }

  /// لوجو البنك في مربع أبيض بحدود مدوّرة. البادج نفسه بيتعامل مع التلات حالات
  /// (لوجو، لودينج، مونوجرام)، فلما ملف اللوجو يوصل بيتغيّر من غير أي تغيير
  /// في المقاس.
  Widget _bankLogoSquare(String bankName, {double size = 34}) {
    // البادّة كانت 3dp ونصف قطر الاستدارة 0.28×34 = 9.5dp، فقوس الزاوية
    // (9.5×(1-1/√2) ≈ 2.8dp) كان بياكل البادّة كلها في الأربع أركان: شريط
    // CIB الأزرق كان بيلزق في الحد وحيطة الحرف C كانت بتتقص. البادّة بقت
    // 4dp والاستدارة 0.22×34 = 7.5dp، فالقوس 2.2dp وبيفضل 1.8dp فاضي.
    // والأبيض بقى 92% بدل 100% عشان ما يبقاش بلوك أبيض بيزاحم المبلغ.
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bankLogoPlateColor(bankNumberFor(bankName), dark: Theme.of(context).brightness == Brightness.dark),
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      child: BankLogoBadge(
        number: bankNumberFor(bankName),
        monogram: bankMonogram(bankName),
        arabicName: bankName,
        size: size - 8,
      ),
    );
  }

  /// كاروسيل مكدّس: البطاقة الحالية في المقدمة، واللي بعدها بتطل من وراها
  /// من ناحية واحدة بس. السحب بيغيّر البطاقة، والنقط تحت بتقول فين أنت.
  Widget _buildCardsCarousel(List<Map<String, dynamic>> cards) {
    final int index = _cardIndex.clamp(0, cards.length - 1);
    final Map<String, dynamic> card = cards[index];
    final Map<String, dynamic>? next =
        index + 1 < cards.length ? cards[index + 1] : null;
    void go(int delta) {
      final int target = (index + delta).clamp(0, cards.length - 1);
      if (target != index) setState(() => _cardIndex = target);
    }

    return Column(
      children: <Widget>[
        // الكارت اللي لسه مالهوش حد ائتماني بيقول كده هنا، والضغط بيفتح
        // التعديل على الخانة دي بالظبط. السطر بيختفي أول ما الحد يتسجل.
        if (needsCreditLimit(card))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: TextButton.icon(
              key: const Key('card-needs-limit'),
              onPressed: () =>
                  _showEditAccountDialog(card, focusCreditLimit: true),
              icon: const Icon(Icons.error_outline, size: 16),
              label: const Text('حدد الحد الائتماني'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.debit(context),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        SizedBox(
          height: 218,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // كارت الائتمان بيفتح شاشة البطاقة كحساب. البطاقات المدينة
            // والمحافظ مالهاش الشاشة دي، فالنقرة عليهم مابتفتحش حاجة.
            onTap: () {
              if (card['account_type'].toString() == 'credit_card') {
                _openCardAccount(card);
              }
            },
            onHorizontalDragEnd: (DragEndDetails details) {
              final double v = details.primaryVelocity ?? 0;
              if (v < -120) {
                go(1);
              } else if (v > 120) {
                go(-1);
              }
            },
            child: Stack(
              children: <Widget>[
                // اللي بعدها ورا الكارت بالكامل، والكارت الحالي بيتزحزح
                // 34px فبيبان منها طرف واحد نضيف.
                if (next != null)
                  Positioned.fill(
                    child: _buildCardSurface(
                      next,
                      _cardThemeFor(next),
                      shadow: false,
                      bare: true,
                    ),
                  ),
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: next == null ? 0 : 34,
                  right: 0,
                  // الضغط المطوّل على الكارت بيفتح نفس تأكيد الحذف اللي أيقونة
                  // الحذف في قائمة الحسابات بتفتحه. الجيستشر ده جوه واحد تاني
                  // بيسحب أفقي: الضغط المطوّل بيكسب الـarena بعد ما الـ500ms
                  // يعدّوا والصباع ساكن، والسحب بيكسب لما الصباع يتحرك، فالاتنين
                  // بيعيشوا مع بعض. (الاختبار في test/home_card_long_press_test.dart
                  // بيثبت الاتنين.)
                  child: GestureDetector(
                    key: const Key('home-card-front'),
                    behavior: HitTestBehavior.opaque,
                    onLongPress: () => _confirmDeleteAccount(card),
                    child: _buildCardSurface(card, _cardThemeFor(card)),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (cards.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (var i = 0; i < cards.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _cardIndex = i),
                    child: Container(
                      width: i == index ? 18 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i == index
                            ? const Color(0xFF10B981)
                            : AppColors.secondaryText(context)
                                .withOpacity(0.35),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        // التلميح عايش جنب اللي بيعمله. كان قبل كده بره الكاروسيل، والهاندلر
        // اللي بيتكلم عنه كان في كارت مش مستخدم — فالوعد فضل على الشاشة
        // والضغط المطوّل مش موجود.
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'اضغط مطوّل على البطاقة لحذفها، أو على أيقونة الحذف في قائمة الحسابات.',
            key: const Key('home-card-hint'),
            textAlign: TextAlign.center,
            style: TextStyle(
                color: AppColors.secondaryText(context), fontSize: 11),
          ),
        ),
      ],
    );
  }
}

/// صندوق الرسائل في النظام كمصدر للاستيراد. اللف هنا بس: المنطق كله في
/// inbox_backlog.dart عشان يتختبر من غير جهاز.
class _SystemInboxSource implements InboxMessageSource {
  const _SystemInboxSource();

  @override
  Future<List<InboxMessage>> recent({required int limit}) async {
    final List<SmsMessage> messages = await SmsQuery().querySms(
      kinds: <SmsQueryKind>[SmsQueryKind.inbox],
      count: limit,
    );
    return <InboxMessage>[
      for (final SmsMessage message in messages)
        InboxMessage(
          sender: message.address ?? '',
          body: message.body ?? '',
          receivedAt: message.date,
        ),
    ];
  }
}

/// Draws the pattern a bank's theme names, in one quiet white so it reads on
/// every gradient the table allows without touching the text contrast.
class _CardPatternPainter extends CustomPainter {
  const _CardPatternPainter(this.pattern);

  final CardPattern pattern;

  @override
  void paint(Canvas canvas, Size size) {
    if (pattern == CardPattern.none) return;
    final Paint paint = Paint()
      ..color = Colors.white.withOpacity(0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    switch (pattern) {
      case CardPattern.diagonalLines:
        // المسافة الأفقية 14 كانت بتدي دورة عمودية ≈ 9.9dp على 45°، فالخط
        // 1.4dp كان بيطلع 1px في مكان و2px في مكان على 2x. 20 بتدي ≈14.1dp.
        for (double x = -size.height; x < size.width; x += 20) {
          canvas.drawLine(
              Offset(x, size.height), Offset(x + size.height, 0), paint);
        }
        break;
      case CardPattern.hexGrid:
        const double r = 16;
        final double h = r * 1.732;
        for (double y = -h; y < size.height + h; y += h) {
          for (double x = -r; x < size.width + r; x += r * 3) {
            final Offset c = Offset(x, y);
            final Path hex = Path();
            for (int i = 0; i < 6; i++) {
              final double a = 3.14159265 / 3 * i;
              final Offset pt = c + Offset(r * math.cos(a), r * math.sin(a));
              if (i == 0) {
                hex.moveTo(pt.dx, pt.dy);
              } else {
                hex.lineTo(pt.dx, pt.dy);
              }
            }
            hex.close();
            canvas.drawPath(hex, paint);
          }
        }
        break;
      case CardPattern.arcs:
        for (double r = 40; r < size.width * 1.4; r += 34) {
          canvas.drawCircle(
              Offset(size.width * 0.86, size.height * 0.18), r, paint);
        }
        break;
      case CardPattern.dots:
        final Paint dot = Paint()..color = Colors.white.withOpacity(0.09);
        for (double y = 10; y < size.height; y += 18) {
          for (double x = 10; x < size.width; x += 18) {
            canvas.drawCircle(Offset(x, y), 1.6, dot);
          }
        }
        break;
      case CardPattern.waves:
        for (double y = 12; y < size.height; y += 26) {
          final Path wave = Path()..moveTo(0, y);
          for (double x = 0; x < size.width; x += 24) {
            wave.quadraticBezierTo(x + 6, y - 6, x + 12, y);
            wave.quadraticBezierTo(x + 18, y + 6, x + 24, y);
          }
          canvas.drawPath(wave, paint);
        }
        break;
      case CardPattern.chevron:
        for (double y = -20; y < size.height + 20; y += 26) {
          final Path chevron = Path()
            ..moveTo(0, y)
            ..lineTo(size.width / 2, y + 16)
            ..lineTo(size.width, y);
          canvas.drawPath(chevron, paint);
        }
        break;
      case CardPattern.none:
        break;
    }
  }

  @override
  bool shouldRepaint(_CardPatternPainter old) => old.pattern != pattern;
}

/// «المتاح» على كارت الائتمان: الحد ناقص الرصيد.
///
/// الرقم ده محسوب ومعروض، مابيتكتبش ومابيتخزنش: لو اتخزن كان بقى رقم تالت
/// ممكن يخالف الاتنين اللي المستخدم كتبهم.
class _CreditAvailableLine extends StatelessWidget {
  const _CreditAvailableLine({required this.balance, required this.limit});

  final TextEditingController balance;
  final TextEditingController limit;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[balance, limit]),
      builder: (BuildContext context, Widget? _) {
        final double? owed = parseMoneyInput(balance.text);
        final double? cap = parseMoneyInput(limit.text);
        final bool ready = owed != null && cap != null;
        final double available = (cap ?? 0) - (owed ?? 0);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: <Widget>[
              Text(
                'المتاح للاستخدام',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryText(context),
                ),
              ),
              const Spacer(),
              Text(
                ready ? formatMoney(available) : 'محتاج الرقمين',
                key: const Key('account-available'),
                style: TextStyle(
                  // «محتاج الرقمين» بنفس حجم عنوانه، مش خط صغير بيتقري
                  // كسطر مقطوع تحت الزرار.
                  fontSize: ready ? 13 : 12,
                  fontWeight: ready ? FontWeight.w700 : FontWeight.w400,
                  color: !ready
                      ? AppColors.secondaryText(context)
                      : (available < 0
                          ? AppColors.debit(context)
                          : AppColors.credit(context)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// شيب نوع الحساب. كان Dropdown فيه «حساب بنكي جاري / توفير» كاختيار واحد.
class _AccountTypeChip extends StatelessWidget {
  const _AccountTypeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fill = selected
        ? const Color(0xFF10B981).withOpacity(0.14)
        : (dark ? Colors.white.withOpacity(0.04) : const Color(0xFFF1F5F9));
    final Color border = selected
        ? const Color(0xFF10B981).withOpacity(0.55)
        : (dark ? Colors.white.withOpacity(0.12) : const Color(0xFFE2E8F0));
    final Color text = selected
        ? (dark ? const Color(0xFF34D399) : const Color(0xFF0B7C56))
        : AppColors.secondaryText(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: text,
          ),
        ),
      ),
    );
  }
}

/// شيب كتابة حساب: النص و× للمسح. الكتابات بتتسجل فوق مربع الإدخال، والمربع
/// بيفضل سطر واحد.
class _TailChip extends StatelessWidget {
  const _TailChip({
    super.key,
    required this.label,
    required this.onRemove,
  });

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.only(left: 6, right: 12, top: 6, bottom: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withOpacity(dark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF10B981).withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: dark ? const Color(0xFF34D399) : const Color(0xFF0B7C56),
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: onRemove,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(
                Icons.close,
                size: 15,
                color: dark ? const Color(0xFF34D399) : const Color(0xFF0B7C56),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
