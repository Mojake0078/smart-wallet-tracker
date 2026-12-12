import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'month_compare.dart';
import 'sms_inbox.dart';
import 'transfer_rules.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartBankTrackerApp());
}

/// Cash-like funds shown in the home total. Available credit is a borrowing
/// limit, not money held in a bank account or wallet, so it is excluded.
double calculateCashBalance(Iterable<Map<String, dynamic>> accounts) {
  return accounts
      .where((account) => account['account_type'] != 'credit_card')
      .fold<double>(0.0, (sum, account) {
        final balance = account['balance'];
        return sum + (balance is num ? balance.toDouble() : 0.0);
      });
}

class ParsedSmsResult {
  final String bankCode;
  final String type;
  final double amount;
  final String? last4Digits;
  final double? newBalance;
  final double? newAvailableCredit;
  final String merchant;
  final String category;
  final String normalizedRawSms;

  ParsedSmsResult({
    required this.bankCode,
    required this.type,
    required this.amount,
    this.last4Digits,
    this.newBalance,
    this.newAvailableCredit,
    required this.merchant,
    required this.category,
    required this.normalizedRawSms,
  });
}

class EgyptSmsParser {
  /// Account tails are compared after this normalisation: Arabic-Indic digits
  /// become ASCII, anything that is not a letter or a digit is dropped, and
  /// letters are upper-cased so a4b2 and A4B2 are the same tail.
  static String normalizeTail(String raw) => normalizeTo123(raw)
      .replaceAll(RegExp(r'[^0-9A-Za-z]'), '')
      .toUpperCase();

  static String normalizeTo123(String input) {
    const digits = {
      '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4',
      '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
      '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4',
      '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9',
    };
    var out = input;
    for (final entry in digits.entries) {
      out = out.replaceAll(entry.key, entry.value);
    }
    return out.replaceAll('٫', '.').replaceAll('٬', ',');
  }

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
    } else if (RegExp(
          r'(رد مبلغ|لقد تم رد|تم رد|استرداد|إلغاء تفويض|كاش باك|إضافة|قيد مبلغ|إيداع|استلام مبلغ|تحويل وارد|تحصيل شيك|تم استلام دفعة سداد|إلى حسابك|إلى حسابكم|استقبلت|Refund|Reversal|Cashback|credited|received|Top-up|Deposit|Clearance|payment.*received)',
          caseSensitive: false,
        ).hasMatch(sms)) {
      type = 'credit';
    }

    final amountMatch = RegExp(
      r'(?:بمبلغ|مبلغ|قيد مبلغ|إضافة|خصم|سحب|شراء|دفع|رد|استقبلت|استلام مبلغ|تحويل مبلغ|بقيمة|قدره|for|of|Purchase of|Debit Alert:|Credit Alert:|Top-up Alert:|Refund Alert:|Fee Alert:|Bill Payment:|Recurring Payment:|Intl Purchase:)\s*(?:(EGP|USD|EUR|SAR)\s*)?([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ).firstMatch(sms);

    // currency-first and currency-last layouts ("EGP450.00", "250.00 جم")
    final amountText = amountMatch?.group(2) ??
        RegExp(r'(?:EGP|USD|EUR|SAR)\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false).firstMatch(sms)?.group(1) ??
        RegExp(r'([\d,]+(?:\.\d{1,2})?)\s*(?:جم|EGP)', caseSensitive: false).firstMatch(sms)?.group(1);

    if (amountText == null) return null;
    final amount = double.tryParse(amountText.replaceAll(',', '')) ?? 0.0;
    if (amount <= 0) return null;

    // The trailing (?!\d) matters: without it the first four digits of a phone
    // number (01098765432) were read as a card suffix, which then blocked the
    // wallet match and left the transaction attached to no account.
    // A masked tail is not always four digits: cards are also printed as
    // 7655, a4b2 or A4B2. The lookahead keeps a longer run of characters (a
    // phone number, a reference) from being read as a tail.
    final cardMatch = RegExp(
      r'(?:\*{2,}|بـ\s*#?\s*|ending\s*(?:with\s*)?|A/C\s*\*{2,4}|رقم\s*|card\s*(?:X{2,}[- ]?)?|account\s*|01[0125]\*{4})([0-9A-Za-z]{4})(?![0-9A-Za-z])',
      caseSensitive: false,
    ).firstMatch(sms) ??
        RegExp(
          r'(?:المنتهي|المنتهية|المنتهى|ينتهي|تنتهي|ending|على|من|إلى|لحسابكم|لحسابك)[^0-9A-Za-z]{0,12}([0-9A-Za-z]{4})(?![0-9A-Za-z])',
          caseSensitive: false,
        ).firstMatch(sms);
    final last4 = cardMatch == null ? null : normalizeTail(cardMatch.group(1)!);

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
        : double.tryParse(cashBalanceMatch.group(1)!.replaceAll(',', ''));
    final newAvailableCredit = creditLimitMatch == null
        ? null
        : double.tryParse(creditLimitMatch.group(1)!.replaceAll(',', ''));

    String merchant = sender.trim().isEmpty ? 'معاملة بنكية' : sender.trim();
    final ipaMatch = RegExp(r'([a-zA-Z0-9._-]+@[a-zA-Z0-9]+)').firstMatch(sms);
    final phoneMatch = RegExp(r'(01[0125]\d{8})').firstMatch(sms);
    final merchantMatch = RegExp(
      r'(?:لدى|عند|للشراء من|سداد فاتورة|إلى المستفيد|من التاجر|محفظة|من|إلى|على|at|from|to|by)\s+(?!حسابك|حسابكم|بطاقتك|بطاقتكم|بطاقة|شبكة|رقم)(?=[^\s]*[A-Za-z\u0600-\u06FF])([A-Za-z0-9\u0600-\u06FF\s._-]+?)(?=\s+بتاريخ|\s+عبر|\s+بمبلغ|\s+باستخدام|\s+برقم|\s+رقم|\s+في\s|\s+يوم|\s+الساعة|\s+on|\s+via|\s+for|\.\s|\s*\(|$)',
      caseSensitive: false,
    ).firstMatch(sms);

    if (ipaMatch != null) {
      merchant = ipaMatch.group(1)!;
    } else if (merchantMatch != null && merchantMatch.group(1)!.trim().length > 1) {
      merchant = merchantMatch.group(1)!.trim().replaceAll(RegExp(r'[.,،؛]+$'), '');
    } else if (phoneMatch != null) {
      merchant = phoneMatch.group(1)!;
    }
    // A balance clause after the merchant name is not part of the name.
    merchant = merchant
        .replaceAll(
          RegExp(
            r'\s*(?:رصيدك|رصيد|الرصيد|المتاح|Available|Avl|Balance|Limit).*$',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'[.,،؛:\s]+$'), '')
        .trim();

    final category = ownAccountTransfer
        ? 'تحويلات'
        : _classifyCategory(merchant, sms, type);

    return ParsedSmsResult(
      bankCode: sender.trim().isEmpty ? 'BANK' : sender.toUpperCase(),
      type: type,
      amount: amount,
      last4Digits: last4,
      newBalance: newBalance,
      newAvailableCredit: newAvailableCredit,
      merchant: merchant,
      category: category,
      normalizedRawSms: sms,
    );
  }

  static String _classifyCategory(String merchant, String sms, String type) {
    final text = '${merchant.toLowerCase()} ${sms.toLowerCase()}';
    // Salary/payroll credits may contain the word "transfer"; classify them
    // as income before applying the broader transfer rule.
    if (type == 'credit' &&
        RegExp(r'(راتب|مرتب|salary|payroll|bonus|مكافأة)').hasMatch(text)) {
      return 'دخل واسترداد';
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

/// One row of the categories table. [slug] is the stable identity: names and
/// icons can change without breaking a stored transaction.
class TransactionCategory {
  const TransactionCategory({
    required this.slug,
    required this.nameAr,
    required this.nameEn,
    required this.iconKey,
  });

  final String slug;
  final String nameAr;
  final String nameEn;
  final String iconKey;

  Map<String, dynamic> toRow() => <String, dynamic>{
        'slug': slug,
        'name_ar': nameAr,
        'name_en': nameEn,
        'icon_key': iconKey,
        'is_default': 1,
      };
}

/// The category registry this build ships. It is the single place the list
/// lives: the migration seeds it, startup syncs it, and the picker reads the
/// table. Adding a category here adds it on the next start; renaming a slug is
/// what breaks a stored choice, so slugs never change.
const List<TransactionCategory> kDefaultCategories = <TransactionCategory>[
  TransactionCategory(slug: 'food', nameAr: 'أكل ومطاعم', nameEn: 'Food & dining', iconKey: 'restaurant'),
  TransactionCategory(slug: 'transport', nameAr: 'مواصلات', nameEn: 'Transport', iconKey: 'directions_car'),
  TransactionCategory(slug: 'bills', nameAr: 'فواتير ومرافق', nameEn: 'Bills & utilities', iconKey: 'receipt_long'),
  TransactionCategory(slug: 'internet_mobile', nameAr: 'إنترنت وموبايل', nameEn: 'Internet & mobile', iconKey: 'wifi'),
  TransactionCategory(slug: 'shopping', nameAr: 'تسوق', nameEn: 'Shopping', iconKey: 'shopping_bag'),
  TransactionCategory(slug: 'health', nameAr: 'صحة', nameEn: 'Health', iconKey: 'local_hospital'),
  TransactionCategory(slug: 'education', nameAr: 'تعليم', nameEn: 'Education', iconKey: 'school'),
  TransactionCategory(slug: 'entertainment', nameAr: 'ترفيه', nameEn: 'Entertainment', iconKey: 'movie'),
  TransactionCategory(slug: 'transfers', nameAr: 'تحويلات', nameEn: 'Transfers', iconKey: 'swap_horiz'),
  TransactionCategory(slug: 'income', nameAr: 'دخل', nameEn: 'Income', iconKey: 'payments'),
  TransactionCategory(slug: 'other', nameAr: 'أخرى', nameEn: 'Other', iconKey: 'category'),
];

/// The whole suggestion rule: one keyword per line, with the category it
/// points at. Specific keywords come first, so a message that names a
/// supermarket is groceries while one that names a restaurant is dining.
///
/// The value is the category slug. A slug the registry does not carry simply
/// resolves to nothing, which is why a broad parent is always a safe answer.
const Map<String, String> kKeywordToCategory = <String, String>{
  // ---- income: the specific kinds first, with `income` left as the fallback
  // for a credit that names none of them.
  'راتب': 'salary',
  'مرتب': 'salary',
  'salary': 'salary',
  'payroll': 'salary',
  'عمل حر': 'freelance',
  'freelance': 'freelance',
  'مكافأة': 'bonus',
  'bonus': 'bonus',
  'كاش باك': 'cashback',
  'cashback': 'cashback',
  'استرداد': 'refund',
  'رد مبلغ': 'refund',
  'refund': 'refund',

  // ---- coffee, before dining: a coffee shop is not a restaurant
  'قهوة': 'coffee',
  'كافيه': 'coffee',
  'كوفي': 'coffee',
  'starbucks': 'coffee',
  'costa': 'coffee',
  'espresso': 'coffee',
  'قهوجي': 'coffee',

  // ---- restaurants
  'مطعم': 'restaurants',
  'talabat': 'restaurants',
  'elmenus': 'restaurants',
  'otlob': 'restaurants',
  'breadfast': 'restaurants',
  'kfc': 'restaurants',
  'mcdonald': 'restaurants',
  'pizza': 'restaurants',
  'buffet': 'restaurants',

  // ---- groceries and food shops
  'carrefour': 'food',
  'spinneys': 'food',
  'seoudi': 'food',
  'bim': 'food',
  'kazyon': 'food',
  'metro market': 'food',
  'سوبر ماركت': 'food',
  'بقالة': 'food',
  'خضار': 'food',
  'جزارة': 'food',
  'فرن': 'food',

  // ---- mobile wallet, before the telecom rule: "فودافون كاش" is a wallet
  'vodafone cash': 'mobile_wallet',
  'فودافون كاش': 'mobile_wallet',
  'محفظة': 'mobile_wallet',
  'wallet': 'mobile_wallet',
  'e-wallet': 'mobile_wallet',

  // ---- internet and mobile
  'vodafone': 'internet_mobile',
  'orange': 'internet_mobile',
  'etisalat': 'internet_mobile',
  'we ': 'internet_mobile',
  'te data': 'internet_mobile',
  'internet': 'internet_mobile',
  'انترنت': 'internet_mobile',
  'إنترنت': 'internet_mobile',
  'شحن رصيد': 'internet_mobile',
  'باقة': 'internet_mobile',
  'داتا': 'internet_mobile',

  // ---- subscriptions
  'netflix': 'subscriptions',
  'spotify': 'subscriptions',
  'shahid': 'subscriptions',
  'anghami': 'subscriptions',
  'youtube premium': 'subscriptions',
  'اشتراك': 'subscriptions',

  // ---- transport
  'uber': 'transport',
  'careem': 'transport',
  'indrive': 'transport',
  'swvl': 'transport',
  'blablacar': 'transport',
  'تاكسي': 'transport',
  'مترو': 'transport',
  'اتوبيس': 'transport',
  'مواصلات': 'transport',

  // ---- fuel, before car: a fuel brand is not a service visit
  'بنزين': 'fuel',
  'وقود': 'fuel',
  'total': 'fuel',
  'mobil': 'fuel',
  'chillout': 'fuel',
  'wataniya': 'fuel',
  'تعاونية': 'fuel',

  // ---- car upkeep
  'صيانة': 'maintenance',
  'service center': 'maintenance',
  'زيت': 'maintenance',
  'اطارات': 'maintenance',
  'إطارات': 'maintenance',
  'غسيل سيارة': 'maintenance',

  // ---- car itself
  'سيارة': 'car',
  'car': 'car',
  'vehicle': 'car',
  'license': 'car',

  // ---- utilities before bills: naming the utility is the more specific
  // fact, so a Fawry message about electricity is utilities, while Fawry on
  // its own still falls to bills.
  'كهرباء': 'utilities',
  'electricity': 'utilities',
  'مياه': 'utilities',
  'water': 'utilities',
  'غاز': 'utilities',
  'gas': 'utilities',
  'مرافق': 'utilities',
  'fawry': 'bills',
  'فاتورة': 'bills',
  'bill': 'bills',

  // ---- rent and installments
  'ايجار': 'rent',
  'إيجار': 'rent',
  'rent': 'rent',
  'قسط': 'installments',
  'أقساط': 'installments',
  'installment': 'installments',

  // ---- shopping
  'amazon': 'shopping',
  'noon': 'shopping',
  'jumia': 'shopping',
  'shein': 'shopping',
  'تسوق': 'shopping',
  'shopping': 'shopping',
  'zara': 'clothing',
  'h&m': 'clothing',
  'ملابس': 'clothing',
  'احذية': 'clothing',
  'أحذية': 'clothing',
  'ikea': 'furniture',
  'أثاث': 'furniture',
  'اثاث': 'furniture',
  'furniture': 'furniture',
  'b.tech': 'electronics',
  'electronics': 'electronics',
  'إلكترونيات': 'electronics',
  'الكترونيات': 'electronics',
  'موبايل جديد': 'electronics',

  // ---- home and household help
  'منزل': 'home',
  'home': 'home',
  'سباك': 'home_help',
  'كهربائي': 'home_help',
  'نجار': 'home_help',
  'مساعدة منزلية': 'home_help',
  'شغالة': 'home_help',

  // ---- health
  'صيدلية': 'pharmacy',
  'pharmacy': 'pharmacy',
  'دواء': 'pharmacy',
  'مستشفى': 'health',
  'hospital': 'health',
  'عيادة': 'health',
  'clinic': 'health',
  'معمل': 'health',
  'تحاليل': 'health',
  'دكتور': 'health',
  'طبيب': 'health',

  // ---- sport
  'جيم': 'sports',
  'gym': 'sports',
  'رياضة': 'sports',
  'fitness': 'sports',

  // ---- education
  'مدرسة': 'education',
  'school': 'education',
  'جامعة': 'education',
  'university': 'education',
  'كورس': 'education',
  'دورة': 'education',
  'udemy': 'education',
  'coursera': 'education',
  'كتب': 'education',

  // ---- kids
  'اطفال': 'kids',
  'أطفال': 'kids',
  'حضانة': 'kids',
  'nursery': 'kids',
  'مدرسة اطفال': 'kids',

  // ---- entertainment and travel
  'cinema': 'entertainment',
  'سينما': 'entertainment',
  'playstation': 'entertainment',
  'ترفيه': 'entertainment',
  'سفر': 'travel',
  'travel': 'travel',
  'طيران': 'travel',
  'fly': 'travel',
  'booking': 'travel',
  'فندق': 'travel',
  'hotel': 'travel',

  // ---- personal care
  'حلاق': 'personal_care',
  'كوافير': 'personal_care',
  'salon': 'personal_care',
  'عناية': 'personal_care',
  'spa': 'personal_care',

  // ---- work and business
  'عمل': 'work',
  'business': 'business',
  'شركة': 'business',
  'مورد': 'business',

  // ---- pets
  'حيوانات': 'pets',
  'vet': 'pets',
  'بيطري': 'pets',
  'pet': 'pets',

  // ---- gifts and charity
  'هدية': 'gifts',
  'هدايا': 'gifts',
  'gift': 'gifts',
  'صدقة': 'charity',
  'charity': 'charity',
  'زكاة': 'zakat',
  'جمعية': 'gam3eya',

  // ---- insurance, taxes, loans, savings
  'تأمين': 'insurance',
  'insurance': 'insurance',
  'ضرائب': 'taxes_fees',
  'رسوم': 'taxes_fees',
  'عمولة': 'taxes_fees',
  'مصاريف ادارية': 'taxes_fees',
  'قرض': 'loans',
  'loan': 'loans',
  'مدخرات': 'savings',
  'توفير': 'savings',
  'استثمار': 'investment',
  'investment': 'investment',
  'بورصة': 'investment',

  // ---- transfers, ATM, card payment
  'instapay': 'transfers',
  'إنستاباي': 'transfers',
  'انستاباي': 'transfers',
  'ipn': 'transfers',
  '@instapay': 'transfers',
  'تحويل': 'transfers',
  'atm': 'atm_withdrawal',
  'سحب نقدي': 'atm_withdrawal',
  'ماكينة': 'atm_withdrawal',
  'سداد بطاقة': 'card_payment',
  'card payment': 'card_payment',

  // ---- family
  'أسرة': 'family',
  'اسرة': 'family',
  'family': 'family',
};

class DatabaseService {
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

  static Future<Database> _openAt(String path, {bool singleInstance = true}) => openDatabase(
      path,
      version: 3,
      // Tests open the same in-memory path more than once and must get a
      // separate database each time; the app keeps one cached handle.
      singleInstance: singleInstance,
      // Two test files can reach the same database file at once, and the app
      // itself can import SMS while a backup is running. Without a busy
      // timeout SQLite fails the second writer immediately with "database is
      // locked" instead of waiting for the first one to finish.
      onConfigure: (db) async {
        try {
          // A PRAGMA is a query on Android's sqflite, not an update: execute()
          // fails there with "Queries can be performed using ... query or
          // rawQuery methods only". Never let it block opening the database.
          await db.rawQuery('PRAGMA busy_timeout = 5000');
        } catch (error) {
          debugPrint('busy_timeout unavailable: $error');
        }
      },
      onCreate: (db, version) async {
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
            balance_applied INTEGER NOT NULL DEFAULT 0,
            category_id INTEGER,
            category_source TEXT NOT NULL DEFAULT 'auto'
          )
        ''');
        await createCategoriesTable(db);
        await seedCategories(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await migrateV1ToV2(db);
        }
        if (oldVersion < 3) {
          await migrateV2ToV3(db);
        }
      },
  );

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

  /// Adds the applied flag without touching a single row: every existing
  /// transaction starts at 0, so no balance moves during the upgrade and
  /// running the old code against the new file still works.
  @visibleForTesting
  static Future<void> migrateV2ToV3(DatabaseExecutor db) async {
    await db.execute(
      'ALTER TABLE transactions ADD COLUMN balance_applied INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute('ALTER TABLE transactions ADD COLUMN category_id INTEGER');
    // 'legacy' marks a row that predates categories, so a later suggestion
    // pass knows it may fill it in, and a manual choice is never confused
    // with one the app made.
    await db.execute(
      "ALTER TABLE transactions ADD COLUMN category_source TEXT NOT NULL DEFAULT 'legacy'",
    );
    await createCategoriesTable(db);
    await seedCategories(db);
  }

  @visibleForTesting
  static Future<void> createCategoriesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        slug TEXT NOT NULL UNIQUE,
        name_ar TEXT NOT NULL,
        name_en TEXT NOT NULL,
        icon_key TEXT NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 1
      )
    ''');
  }

  @visibleForTesting
  static Future<void> seedCategories(DatabaseExecutor db) async {
    for (final category in kDefaultCategories) {
      await db.insert('categories', category.toRow(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  /// The category slug for a merchant and message, or null when nothing
  /// matches. Pure, so the rule is testable without a database.
  static String? suggestCategorySlug(
    String merchant,
    String rawSms, {
    String? type,
  }) {
    final text = '${merchant.toLowerCase()} ${rawSms.toLowerCase()}';
    for (final entry in kKeywordToCategory.entries) {
      if (text.contains(entry.key.toLowerCase())) return entry.value;
    }
    // A credit that names no kind of income is still income, not "other".
    if (type == 'credit') return 'income';
    return null;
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
  }) async {
    final db = await database;
    final normalizedLast4 = EgyptSmsParser.normalizeTo123(last4).trim();
    final existing = await db.query(
      'accounts',
      columns: ['id'],
      where: 'bank_name = ? AND account_type = ? AND last4 = ?',
      whereArgs: [bankName.trim(), accountType, normalizedLast4],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      await db.update('accounts', {'balance': initialBalance},
          where: 'id = ?', whereArgs: [existing.first['id']]);
    } else {
      await db.insert('accounts', {
        'bank_name': bankName.trim(),
        'account_type': accountType,
        'last4': normalizedLast4,
        'balance': initialBalance,
      });
    }
  }

  Future<bool> processIncomingSms(
    String sender,
    String rawSms, {
    DateTime? receivedAt,
    bool isHistoricalImport = false,
  }) async {
    final parsed = EgyptSmsParser.parse(sender, rawSms);
    if (parsed == null) return false;
    final db = await database;
    return db.transaction((txn) async {
      // receivedAt is the SMS event timestamp supplied by Android/inbox.
      // created_at records when this app actually imported the message.
      final arrivalTime = DateTime.now();
      final eventTime = receivedAt ?? arrivalTime;
      final senderKey = sender.trim().toLowerCase();
      final dedupeKey = senderKey + '|' + parsed.normalizedRawSms + '|' +
          (eventTime.millisecondsSinceEpoch ~/ 60000).toString();
      final windowStart = eventTime.subtract(const Duration(seconds: 90)).toIso8601String();
      final windowEnd = eventTime.add(const Duration(seconds: 90)).toIso8601String();
      final existing = await txn.query(
        'transactions',
        columns: ['id'],
        where: '(dedupe_key = ?) OR (source_sender = ? AND raw_sms = ? AND received_at BETWEEN ? AND ?)',
        whereArgs: [dedupeKey, senderKey, parsed.normalizedRawSms, windowStart, windowEnd],
        limit: 1,
      );
      if (existing.isNotEmpty) return false;
      // Legacy rows have no sender identity. Only suppress a matching body
      // when its preserved creation time is near this SMS; a global text-only
      // match can hide a legitimate transaction from another bank or date.
      final legacy = await txn.query(
        'transactions',
        columns: ['id'],
        where: 'raw_sms = ? AND source_sender IS NULL AND created_at BETWEEN ? AND ?',
        whereArgs: [parsed.normalizedRawSms, windowStart, windowEnd],
        limit: 1,
      );
      if (legacy.isNotEmpty) return false;

      Map<String, dynamic>? matchedAccount;
      if (parsed.last4Digits != null) {
        final accounts = await txn.query('accounts');
        matchedAccount = matchAccountByTail(accounts, sender, parsed.last4Digits);
      } else if (parsed.bankCode.contains('VF-CASH') ||
          parsed.bankCode.contains('VODAFONE')) {
        final wallets = await txn.query('accounts',
            where: '(bank_name LIKE ? OR bank_name LIKE ? OR bank_name LIKE ?) AND account_type = ?',
            whereArgs: ['%فودافون%', '%Vodafone%', '%VF-Cash%', 'wallet'], limit: 2);
        if (wallets.length == 1) matchedAccount = wallets.first;
      }
      // No account suffix means no automatic balance mutation: do not guess.

      // Only the explicit historical inbox-sync path skips balance mutation.
      // A delayed live SMS must still be applied; event age alone cannot tell
      // whether its effect is already reflected in the current balance.
      final appliesMoney = matchedAccount != null && !isHistoricalImport;
      final suggestedSlug = suggestCategorySlug(
        parsed.merchant,
        parsed.normalizedRawSms,
        type: parsed.type,
      );
      final suggested = suggestedSlug == null
          ? const <Map<String, dynamic>>[]
          : await txn.query('categories',
              columns: <String>['id'],
              where: 'slug = ?',
              whereArgs: <Object?>[suggestedSlug],
              limit: 1);
      final txId = await txn.insert('transactions', {
        'account_id': matchedAccount?['id'],
        'title': parsed.merchant,
        'type': parsed.type,
        'amount': parsed.amount,
        'category': parsed.category,
        'raw_sms': parsed.normalizedRawSms,
        'source_sender': senderKey,
        'received_at': eventTime.toIso8601String(),
        'dedupe_key': dedupeKey,
        'created_at': arrivalTime.toIso8601String(),
        // Recorded at insert time, so a later pass can tell an already
        // applied row from one that never touched a balance.
        'balance_applied': appliesMoney ? 1 : 0,
        'category_id': suggested.isEmpty ? null : suggested.first['id'] as int,
        // 'auto' means the app chose it, so a later suggestion may refine it;
        // a hand-picked category is 'manual' and is never overwritten.
        'category_source': 'auto',
      }, conflictAlgorithm: ConflictAlgorithm.abort);

      if (appliesMoney) {
        final accountId = matchedAccount['id'] as int;
        final updated = balanceAfter(
          matchedAccount,
          parsed.amount,
          parsed.type,
          newBalance: parsed.newBalance,
          newAvailableCredit: parsed.newAvailableCredit,
        );
        await txn.update('accounts', {'balance': updated},
            where: 'id = ?', whereArgs: [accountId]);
      }
      return txId > 0;
    });
  }

  /// True when [sender] names the institution behind [bankName].
  static bool bankMatchesSender(String bankName, String sender) {
    final bank = bankName.toLowerCase();
    final senderKey = sender.toLowerCase();
    final hasAlias = (String alias) =>
        RegExp('(^|[^a-z])${RegExp.escape(alias)}([^a-z]|\$)').hasMatch(senderKey);
    if (hasAlias('nbe') || senderKey.contains('national bank') || senderKey.contains('البنك الأهلي') || senderKey.contains('البنك الاهلي')) {
      return bank.contains('nbe') || bank.contains('national bank') || bank.contains('الأهلي') || bank.contains('الاهلي');
    }
    if (hasAlias('cib') || senderKey.contains('commercial international') || senderKey.contains('التجاري الدولي')) {
      return bank.contains('cib') || bank.contains('commercial international') || bank.contains('التجاري الدولي');
    }
    if (senderKey.contains('banque misr') || senderKey.contains('bank misr') || senderKey.contains('banquemisr') || senderKey.contains('bankmisr') || hasAlias('bm')) {
      return bank == 'bm' || bank.contains('banque misr') || bank.contains('bank misr') || bank.contains('بنك مصر') || bank == 'مصر';
    }
    if (hasAlias('qnb') || senderKey.contains('qatar national')) return bank.contains('qnb') || bank.contains('قطر');
    if (senderKey.contains('mashreq') || senderKey.contains('المشرق')) return bank.contains('mashreq') || bank.contains('المشرق');
    if (bank.isEmpty || senderKey.isEmpty) return false;
    // Unknown institutions may match only by exact sender/bank name.
    return bank.trim() == senderKey.trim();
  }

  /// The balance [account] reaches when [amount] of [type] is applied, with
  /// the same rules the import path uses: an explicit credit limit wins on a
  /// credit card, and a bank balance is accepted only when it closely agrees
  /// with the derived balance.
  static double balanceAfter(
    Map<String, dynamic> account,
    double amount,
    String type, {
    double? newBalance,
    double? newAvailableCredit,
  }) {
    final current = (account['balance'] as num).toDouble();
    final isCreditCard = account['account_type'] == 'credit_card';
    var updated = current + (type == 'credit' ? amount : -amount);
    if (isCreditCard && newAvailableCredit != null && newAvailableCredit >= 0) {
      updated = newAvailableCredit;
    } else if (!isCreditCard && newBalance != null && newBalance >= 0) {
      final diff = (newBalance - updated).abs();
      if (diff <= 5.0) updated = newBalance;
    }
    return updated;
  }

  /// The account whose stored tail is [tail], after normalisation.
  ///
  /// One account with that tail is the answer: the tail is what the bank
  /// printed on the card, and requiring the sender to name the same
  /// institution left real cards unlinked. When several accounts share the
  /// tail, the sender has to pick one, and an unclear case stays unlinked
  /// rather than attaching to a guess.
  static Map<String, dynamic>? matchAccountByTail(
    List<Map<String, dynamic>> accounts,
    String sender,
    String? tail,
  ) {
    final wanted = tail == null ? '' : EgyptSmsParser.normalizeTail(tail);
    if (wanted.isEmpty) return null;
    final sameTail = accounts
        .where((a) => EgyptSmsParser.normalizeTail((a['last4'] ?? '').toString()) == wanted)
        .toList();
    if (sameTail.isEmpty) return null;
    if (sameTail.length == 1) return sameTail.single;
    final byBank = sameTail
        .where((a) => bankMatchesSender((a['bank_name'] ?? '').toString(), sender))
        .toList();
    return byBank.length == 1 ? byBank.single : null;
  }

  /// Links transactions that were stored without an account, so rows imported
  /// before a card existed attach on the next pass instead of staying orphaned.
  /// It only sets the link: it never re-applies an amount to a balance, because
  /// the row may have come from a historical inbox import.
  Future<int> linkUnassignedTransactions() async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        columns: ['id', 'raw_sms', 'source_sender'],
        where: 'account_id IS NULL',
      );
      if (rows.isEmpty) return 0;
      final accounts = await txn.query('accounts');
      var linked = 0;
      for (final row in rows) {
        final sender = (row['source_sender'] ?? '').toString();
        final parsed = EgyptSmsParser.parse(sender, (row['raw_sms'] ?? '').toString());
        final account = parsed == null
            ? null
            : matchAccountByTail(accounts, sender, parsed.last4Digits);
        if (account == null) continue;
        await txn.update(
          'transactions',
          <String, dynamic>{'account_id': account['id']},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
        linked++;
      }
      return linked;
    });
  }

  /// Applies every linked transaction that never touched a balance, oldest
  /// event first, and marks each one in the same database transaction that
  /// moves the money. The guarded UPDATE is the guarantee: a row is applied
  /// exactly once even if two passes run at the same time, because only the
  /// pass whose UPDATE reports one changed row goes on to move the balance.
  Future<int> applyUnappliedTransactions() async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        columns: <String>[
          'id', 'account_id', 'type', 'amount', 'raw_sms', 'source_sender',
          'received_at', 'created_at',
        ],
        where: 'balance_applied = 0 AND account_id IS NOT NULL',
        orderBy: 'COALESCE(received_at, created_at) ASC, id ASC',
      );
      var applied = 0;
      for (final row in rows) {
        final accountId = row['account_id'] as int;
        final accounts = await txn.query('accounts',
            where: 'id = ?', whereArgs: [accountId], limit: 1);
        if (accounts.isEmpty) continue;
        final parsed = EgyptSmsParser.parse(
          (row['source_sender'] ?? '').toString(),
          (row['raw_sms'] ?? '').toString(),
        );
        final marked = await txn.rawUpdate(
          'UPDATE transactions SET balance_applied = 1 '
          'WHERE id = ? AND balance_applied = 0',
          <Object?>[row['id']],
        );
        if (marked != 1) continue;
        final updated = balanceAfter(
          accounts.single,
          (row['amount'] as num).toDouble(),
          row['type'].toString(),
          newBalance: parsed?.newBalance,
          newAvailableCredit: parsed?.newAvailableCredit,
        );
        await txn.update('accounts', <String, dynamic>{'balance': updated},
            where: 'id = ?', whereArgs: [accountId]);
        applied++;
      }
      return applied;
    });
  }

  /// Moves one transaction to another account (or to no account), taking its
  /// money off the old account first so the amount is never counted twice.
  /// Moving to no account leaves the row unapplied and ready for a later pass.
  Future<bool> reassignTransaction(int transactionId, int? newAccountId) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('transactions',
          where: 'id = ?', whereArgs: [transactionId], limit: 1);
      if (rows.isEmpty) return false;
      final row = rows.single;
      final oldAccountId = (row['account_id'] as num?)?.toInt();
      if (oldAccountId == newAccountId) return true;

      final amount = (row['amount'] as num).toDouble();
      final type = row['type'].toString();
      final wasApplied = ((row['balance_applied'] as num?)?.toInt() ?? 0) == 1;
      final effect = type == 'credit' ? amount : -amount;

      if (wasApplied && oldAccountId != null) {
        final oldRows = await txn.query('accounts',
            where: 'id = ?', whereArgs: [oldAccountId], limit: 1);
        if (oldRows.isNotEmpty) {
          final reverted =
              (oldRows.single['balance'] as num).toDouble() - effect;
          await txn.update('accounts', <String, dynamic>{'balance': reverted},
              where: 'id = ?', whereArgs: [oldAccountId]);
        }
      }

      if (newAccountId == null) {
        await txn.update(
          'transactions',
          <String, dynamic>{'account_id': null, 'balance_applied': 0},
          where: 'id = ?',
          whereArgs: [transactionId],
        );
        return true;
      }

      final newRows = await txn.query('accounts',
          where: 'id = ?', whereArgs: [newAccountId], limit: 1);
      if (newRows.isEmpty) return false;
      final parsed = EgyptSmsParser.parse(
        (row['source_sender'] ?? '').toString(),
        (row['raw_sms'] ?? '').toString(),
      );
      final updated = balanceAfter(
        newRows.single,
        amount,
        type,
        newBalance: parsed?.newBalance,
        newAvailableCredit: parsed?.newAvailableCredit,
      );
      await txn.update('accounts', <String, dynamic>{'balance': updated},
          where: 'id = ?', whereArgs: [newAccountId]);
      await txn.update(
        'transactions',
        <String, dynamic>{'account_id': newAccountId, 'balance_applied': 1},
        where: 'id = ?',
        whereArgs: [transactionId],
      );
      return true;
    });
  }

  /// Brings the categories table in line with [registry] by adding whatever is
  /// missing. It never deletes and never renames: an existing slug keeps its
  /// row id, so a category the user picked keeps pointing at the same row.
  ///
  /// This is what keeps the table from being a fixed list in code: the app can
  /// ship a larger registry later, and the rows a device already holds stay
  /// valid.
  Future<int> syncCategoryRegistry(List<TransactionCategory> registry) async {
    final db = await database;
    return db.transaction((txn) async {
      final existing = await txn.query('categories', columns: <String>['slug']);
      final known = existing.map((row) => row['slug'] as String).toSet();
      var added = 0;
      for (final category in registry) {
        if (known.contains(category.slug)) continue;
        await txn.insert('categories', category.toRow(),
            conflictAlgorithm: ConflictAlgorithm.ignore);
        known.add(category.slug);
        added++;
      }
      return added;
    });
  }

  Future<List<Map<String, dynamic>>> getCategories() async {
    final db = await database;
    return db.query('categories', orderBy: 'id ASC');
  }

  /// Sets a category by hand. The row is marked manual, and no suggestion pass
  /// touches it afterwards.
  Future<bool> setTransactionCategory(int transactionId, int? categoryId) async {
    final db = await database;
    final changed = await db.update(
      'transactions',
      <String, dynamic>{'category_id': categoryId, 'category_source': 'manual'},
      where: 'id = ?',
      whereArgs: <Object?>[transactionId],
    );
    return changed == 1;
  }

  /// Fills in a category for rows that have none, and only where the app is
  /// still the one deciding. A manual choice is skipped, always.
  Future<int> applySuggestedCategories() async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        columns: <String>['id', 'title', 'raw_sms', 'type'],
        where: "category_id IS NULL AND category_source IN ('auto', 'legacy')",
      );
      if (rows.isEmpty) return 0;
      final categories = await txn.query('categories', columns: <String>['id', 'slug']);
      final bySlug = <String, int>{
        for (final c in categories) c['slug'] as String: c['id'] as int,
      };
      var filled = 0;
      for (final row in rows) {
        final slug = suggestCategorySlug(
          (row['title'] ?? '').toString(),
          (row['raw_sms'] ?? '').toString(),
          type: row['type']?.toString(),
        );
        final id = slug == null ? null : bySlug[slug];
        if (id == null) continue;
        final changed = await txn.update(
          'transactions',
          <String, dynamic>{'category_id': id},
          where: "id = ? AND category_source != 'manual'",
          whereArgs: <Object?>[row['id']],
        );
        filled += changed;
      }
      return filled;
    });
  }

  Future<List<Map<String, dynamic>>> getAccounts() async {
    final db = await database;
    return await db.query('accounts');
  }

  Future<List<Map<String, dynamic>>> getTransactions() async {
    final db = await database;
    // Historical imports may arrive after newer messages; show event chronology,
    // not insertion order. Legacy rows fall back to their preserved created_at.
    return await db.query(
      'transactions',
      orderBy: "COALESCE(received_at, created_at) DESC, id DESC",
    );
  }

  Future<String> exportBackupJson() async {
    final accs = await getAccounts();
    final categories = await getCategories();
    final slugById = <int, String>{
      for (final c in categories) c['id'] as int: c['slug'] as String,
    };
    // A slug travels between devices; a local row id does not.
    final txs = (await getTransactions())
        .map((row) => <String, dynamic>{
              ...row,
              'category_slug': slugById[(row['category_id'] as num?)?.toInt()],
            })
        .toList();
    final backupMap = {
      'app': 'SmartBankTrackerEgypt',
      'version': '1.1.0',
      'exported_at': DateTime.now().toIso8601String(),
      'accounts': accs,
      'transactions': txs,
    };
    return const JsonEncoder.withIndent('  ').convert(backupMap);
  }

  Future<int> restoreBackupJson(String jsonString) async {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup root');
    }
    final db = await database;
    return db.transaction((txn) async {
      int restoredCount = 0;
      final restoredAccountIds = <int, int>{};

    if (decoded['accounts'] is List) {
      for (var acc in decoded['accounts']) {
        if (acc is Map && acc['bank_name'] != null && acc['last4'] != null && acc['balance'] != null) {
          final bankName = acc['bank_name'].toString();
          final accountType = (acc['account_type'] ?? 'bank_account').toString();
          final last4 = EgyptSmsParser.normalizeTo123(acc['last4'].toString());
          final existing = await txn.query('accounts', columns: ['id'], where: 'bank_name = ? AND account_type = ? AND last4 = ?', whereArgs: [bankName, accountType, last4], limit: 1);
          if (existing.isNotEmpty) {
            if (acc['id'] is num) {
              restoredAccountIds[(acc['id'] as num).toInt()] = existing.first['id'] as int;
            }
            await txn.update('accounts', {'balance': (acc['balance'] as num).toDouble()}, where: 'id = ?', whereArgs: [existing.first['id']]);
          } else {
            final newAccountId = await txn.insert('accounts', {'bank_name': bankName, 'account_type': accountType, 'last4': last4, 'balance': (acc['balance'] as num).toDouble()});
            if (acc['id'] is num) {
              restoredAccountIds[(acc['id'] as num).toInt()] = newAccountId;
            }
          }
        }
      }
    }

    if (decoded['transactions'] is List) {
      for (var tx in decoded['transactions']) {
        if (tx is Map && tx['title'] != null && tx['type'] != null && tx['amount'] != null && tx['raw_sms'] != null) {
          if (tx['account_id'] is num &&
              !restoredAccountIds.containsKey((tx['account_id'] as num).toInt())) {
            throw const FormatException(
              'Backup transaction references an account that is missing from the backup',
            );
          }
          final normSms = EgyptSmsParser.normalizeTo123(tx['raw_sms'].toString());
          // Resolve the category on this device: by slug when the backup has
          // one, otherwise by the id it carried, otherwise leave it empty.
          int? restoredCategoryId;
          final slug = (tx['category_slug'] ?? '').toString();
          if (slug.isNotEmpty) {
            final found = await txn.query('categories',
                columns: <String>['id'],
                where: 'slug = ?',
                whereArgs: <Object?>[slug],
                limit: 1);
            if (found.isNotEmpty) {
              restoredCategoryId = found.first['id'] as int;
            } else {
              // A backup written by a build with a different slug set must
              // still restore: an unknown category becomes "other" instead of
              // failing the whole restore.
              final fallback = await txn.query('categories',
                  columns: <String>['id'],
                  where: 'slug = ?',
                  whereArgs: const <Object?>['other'],
                  limit: 1);
              if (fallback.isNotEmpty) {
                restoredCategoryId = fallback.first['id'] as int;
              }
            }
          } else if (tx['category_id'] is num) {
            final found = await txn.query('categories',
                columns: <String>['id'],
                where: 'id = ?',
                whereArgs: <Object?>[(tx['category_id'] as num).toInt()],
                limit: 1);
            if (found.isNotEmpty) restoredCategoryId = found.first['id'] as int;
          }
          final senderFromBackup = (tx['source_sender'] ?? '').toString().trim().toLowerCase();
          final receivedAtText = (tx['received_at'] ?? tx['created_at'] ?? DateTime.now().toIso8601String()).toString();
          final backupDedupeKey = (tx['dedupe_key'] ?? '').toString();
          final dup = await txn.query(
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
                    : senderFromBackup + '|' + normSms + '|' +
                        ((DateTime.tryParse(receivedAtText)?.millisecondsSinceEpoch ?? 0) ~/ 60000).toString();
            final id = await txn.insert(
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
                'balance_applied': (tx['balance_applied'] as num?)?.toInt() ?? 0,
                'category_id': restoredCategoryId,
                'category_source': (tx['category_source'] ?? 'auto').toString(),
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
            if (id > 0) restoredCount++;
          }
        }
      }
    }
      return restoredCount;
    });
  }

  Future<void> clearAllForTesting() async {
    final db = await database;
    await db.delete('transactions');
    await db.delete('accounts');
  }

  Future<Map<String, dynamic>> runMandatory1000SmsBenchmark() async {
    final stopwatch = Stopwatch()..start();
    const int targetCount = 1000;
    int parsedValid = 0;
    int filteredOut = 0;
    int savedNew = 0;
    int duplicatesIgnored = 0;

    final senders = ['NBE', 'CIB', 'BM', 'QNB', 'InstaPay', 'VF-Cash'];
    final merchantsDebit = [
      'CARREFOUR EGYPT',
      'TALABAT EGYPT',
      'AMAZON.EG',
      'VODAFONE EGYPT',
      'UBER EGYPT',
      'ZARA EGYPT',
    ];
    final cards = ['6520', '4410', '3091', '5678'];

    for (int i = 1; i <= targetCount; i++) {
      String sender;
      String sms;

      if (i % 15 == 0) {
        sender = 'NBE';
        sms = 'رمز التحقق الخاص بك هو ${100000 + i} لإتمام عملية بمبلغ 500.00 جم. لا تشارك الرمز مع أحد.';
      } else if (i % 20 == 0) {
        sender = 'CIB';
        sms = 'Declined: Transaction of EGP 1,500.00 on card ***6520 at IKEA EGYPT on 10/12/2026 was declined.';
      } else if (i % 5 == 0) {
        sender = 'NBE';
        final amt = (1000 + (i % 40) * 100).toStringAsFixed(2);
        sms = 'تم إضافة مبلغ $amt جم إلى حسابك رقم ***3091 بتاريخ 10/12/2026 (تحويل راتب) [دفعة اختبار رقم $i].';
      } else {
        sender = senders[i % senders.length];
        final merchant = merchantsDebit[i % merchantsDebit.length];
        final card = cards[i % cards.length];
        final amt = (120 + (i % 25) * 35.5).toStringAsFixed(2);
        sms = 'تم خصم مبلغ $amt جم من بطاقتك ***$card لدى $merchant بتاريخ 10/12/2026 [رسالة اختبار رقم $i].';
      }

      final parsed = EgyptSmsParser.parse(sender, sms);
      if (parsed == null) {
        filteredOut++;
        continue;
      }
      parsedValid++;

      final wasSaved = await processIncomingSms(sender, sms);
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
}

class NotificationTrackerService {
  static const List<String> _allowedApps = [
    'com.google.android.apps.messaging',
    'com.samsung.android.messaging',
    'com.android.mms',
    'com.egyptianbanks.instapay',
  ];
  static Function? _onNewTransactionCallback;
  static StreamSubscription<dynamic>? _notificationSubscription;
  static bool _isListening = false;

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
      _isListening = false;
      return false;
    }
    if (_notificationSubscription != null) return true;

    _notificationSubscription =
        NotificationListenerService.notificationsStream.listen((event) async {
      if (event.packageName == null || !_allowedApps.contains(event.packageName)) {
        return;
      }
      final sender = event.title ?? 'Unknown';
      final body = event.content ?? '';
      final isSaved = await DatabaseService.instance.processIncomingSms(sender, body);
      if (isSaved) _onNewTransactionCallback?.call();
    }, onError: (Object error, StackTrace stackTrace) {
      debugPrint('Notification stream error: $error');
      _isListening = false;
    }, onDone: () {
      _notificationSubscription = null;
      _isListening = false;
    });
    _isListening = true;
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
  const SmartBankTrackerApp({super.key});

  @override
  State<SmartBankTrackerApp> createState() => _SmartBankTrackerAppState();
}

class _SmartBankTrackerAppState extends State<SmartBankTrackerApp> {
  bool isDarkMode = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'محفظتي الذكية',
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        cardColor: Colors.white,
        primaryColor: const Color(0xFF065F46),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B1315),
        cardColor: const Color(0xFF132024),
        primaryColor: const Color(0xFF10B981),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: DashboardScreen(
          isDarkMode: isDarkMode,
          onToggleTheme: () => setState(() => isDarkMode = !isDarkMode),
        ),
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  const DashboardScreen({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _currentIndex = 0;
  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> transactions = [];
  bool isSyncing = false;
  bool isOnline = false;
  bool isRunning1000Test = false;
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
    _initServices();
  }

  Future<void> _initServices() async {
    // Whatever registry this build ships, the table ends up holding it.
    await DatabaseService.instance.syncCategoryRegistry(kDefaultCategories);
    await _refreshData();
    await _drainNativeSmsInbox();
    // A transaction imported before its card existed attaches on this pass.
    await DatabaseService.instance.linkUnassignedTransactions();
    await _refreshData();
    _monitorConnectivity();
    await NotificationTrackerService.initialize(() async {
      await _refreshData();
    });
  }

  Future<int> _drainNativeSmsInbox() async {
    const channel = MethodChannel('smart_wallet/sms_inbox');
    var saved = 0;
    try {
      // A previous interrupted batch is retried before any newer batch.
      for (var batch = 0; batch < 100; batch++) {
        final jsonl = await channel.invokeMethod<String>('takeInbox');
        if (jsonl == null || jsonl.trim().isEmpty) break;
        final messages = parseInbox(jsonl);
        for (final message in messages) {
          final receivedAt = DateTime.tryParse(message.receivedAt);
          final wasSaved = await DatabaseService.instance.processIncomingSms(
            message.sender,
            message.body,
            receivedAt: receivedAt,
          );
          if (wasSaved) saved++;
        }
        // Acknowledge only after every row in the batch has been processed.
        // Stop if deletion fails; the durable pending batch can be retried later.
        final acknowledged = await channel.invokeMethod<bool>('ackInbox');
        if (acknowledged != true) {
          throw StateError('SMS inbox batch acknowledgement failed');
        }
      }
    } catch (error) {
      // Keep the pending batch on disk so it can be retried next launch.
      debugPrint('Native SMS inbox sync failed: $error');
    }
    await DatabaseService.instance.linkUnassignedTransactions();
    return saved;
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
  void dispose() {
    unawaited(_connectivitySubscription?.cancel());
    _connectivitySubscription = null;
    super.dispose();
  }

  Future<void> _refreshData() async {
    final loadedAccounts = await DatabaseService.instance.getAccounts();
    final loadedTxs = await DatabaseService.instance.getTransactions();
    if (mounted) {
      setState(() {
        accounts = loadedAccounts;
        transactions = loadedTxs;
      });
    }
  }

  Future<void> _syncExistingSmsInbox() async {
    setState(() => isSyncing = true);
    var permission = await Permission.sms.status;
    if (!permission.isGranted) {
      permission = await Permission.sms.request();
    }

    if (permission.isPermanentlyDenied) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('إذن قراءة الرسائل مرفوض نهائياً؛ يرجى تفعيله من إعدادات التطبيق.')),
        );
      }
      setState(() => isSyncing = false);
      return;
    }

    if (permission.isGranted) {
      final SmsQuery query = SmsQuery();
      final List<SmsMessage> messages = await query.querySms(
        kinds: [SmsQueryKind.inbox],
        count: 5000,
      );

      int processedCount = await _drainNativeSmsInbox();
      for (var msg in messages) {
        bool saved = await DatabaseService.instance.processIncomingSms(
          msg.address ?? '',
          msg.body ?? '',
          receivedAt: msg.date,
          isHistoricalImport: true,
        );
        if (saved) processedCount++;
      }

      await _refreshData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تمت مزامنة $processedCount معاملة بنكية جديدة!')),
        );
      }
    }
    setState(() => isSyncing = false);
  }

  Future<void> _runMandatory1000MessagesTest() async {
    if (isRunning1000Test) return;
    setState(() => isRunning1000Test = true);
    try {
      final report = await DatabaseService.instance.runMandatory1000SmsBenchmark();
      await _refreshData();
      if (mounted) {
        showDialog(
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
                  child: const Text('تم'),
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

  Future<void> _confirmAndClearTestData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد مسح البيانات'),
          content: const Text('هل أنت متأكد من حذف جميع الحسابات والمعاملات المسجلة؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('مسح الكل', style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await DatabaseService.instance.clearAllForTesting();
      await _refreshData();
      if (mounted) Navigator.pop(context);
    }
  }

  void _showBackupRestoreModal() {
    final restoreController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('النسخ الاحتياطي واسترداد الرسائل',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text(
                'يعمل التطبيق أوفلاين 100% لحماية بياناتك. يمكنك نسخ سجل رسائلك وحساباتك احتياطياً أو استردادها في أي وقت.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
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
                  onPressed: () async {
                    final backupJson = await DatabaseService.instance.exportBackupJson();
                    await Clipboard.setData(ClipboardData(text: backupJson));
                    if (mounted) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم نسخ النسخة الاحتياطية (JSON) إلى الحافظة بنجاح!')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_all),
                  label: const Text('نسخ النسخة الاحتياطية للحافظة (Export)'),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: restoreController,
                maxLines: 3,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'ألصق كود النسخة الاحتياطية (JSON) هنا للاسترداد',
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
                        int count = await DatabaseService.instance.restoreBackupJson(restoreController.text.trim());
                        await _refreshData();
                        if (mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('تم استرداد $count رسالة وحساب بنجاح!')),
                          );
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
                  icon: const Icon(Icons.restore, color: Color(0xFF10B981)),
                  label: const Text('استرداد الرسائل والحسابات الآن (Restore)',
                      style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSmsSimulatorModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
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
                          if (accounts.isEmpty) {
                            await DatabaseService.instance.addAccount(
                              bankName: 'البنك التجاري الدولي - CIB',
                              accountType: 'credit_card',
                              last4: '6520',
                              initialBalance: 47700.00,
                            );
                            await DatabaseService.instance.addAccount(
                              bankName: 'البنك الأهلي المصري - NBE',
                              accountType: 'debit_card',
                              last4: '4410',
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
                            bool ok = await DatabaseService.instance.processIncomingSms(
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
                      tooltip: 'مسح بيانات التجربة',
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                      onPressed: _confirmAndClearTestData,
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
                          subtitle: Text(item['sms']!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                          trailing: const Icon(Icons.send, color: Color(0xFF10B981), size: 20),
                          onTap: () async {
                            bool saved = await DatabaseService.instance.processIncomingSms(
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
    String selectedBank = 'البنك التجاري الدولي - CIB';
    String selectedType = 'credit_card';
    final last4Controller = TextEditingController();
    final balanceController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('إضافة حساب أو بطاقة بنكية',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedBank,
                decoration: const InputDecoration(
                  labelText: 'البنك أو المحفظة',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'البنك التجاري الدولي - CIB', child: Text('البنك التجاري الدولي - CIB')),
                  DropdownMenuItem(value: 'البنك الأهلي المصري - NBE', child: Text('البنك الأهلي المصري - NBE')),
                  DropdownMenuItem(value: 'بنك مصر - Banque Misr', child: Text('بنك مصر - Banque Misr')),
                  DropdownMenuItem(value: 'بنك قطر الوطني - QNB', child: Text('بنك قطر الوطني - QNB')),
                  DropdownMenuItem(value: 'فودافون كاش - VF-Cash', child: Text('فودافون كاش - VF-Cash')),
                  DropdownMenuItem(value: 'إنستاباي - InstaPay', child: Text('إنستاباي - InstaPay')),
                ],
                onChanged: (val) => selectedBank = val!,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedType,
                decoration: const InputDecoration(
                  labelText: 'نوع البطاقة / الحساب',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'credit_card', child: Text('بطاقة ائتمان (Credit Card)')),
                  DropdownMenuItem(value: 'debit_card', child: Text('بطاقة خصم مباشر (Debit Card)')),
                  DropdownMenuItem(value: 'bank_account', child: Text('حساب بنكي جاري / توفير')),
                  DropdownMenuItem(value: 'wallet', child: Text('محفظة إلكترونية')),
                ],
                onChanged: (val) => selectedType = val!,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: last4Controller,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: const InputDecoration(
                  labelText: 'آخر 4 أرقام (مثال: 6520)',
                  border: OutlineInputBorder(),
                ),
              ),
              TextField(
                controller: balanceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'الرصيد المتاح / الحد الائتماني',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () async {
                    if (last4Controller.text.length == 4) {
                      await DatabaseService.instance.addAccount(
                        bankName: selectedBank,
                        accountType: selectedType,
                        last4: last4Controller.text,
                        initialBalance: double.tryParse(balanceController.text) ?? 0.0,
                      );
                      await _refreshData();
                      if (mounted) Navigator.pop(context);
                    }
                  },
                  child: const Text('حفظ وتفعيل الربط التلقائي', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Color> _getBankGradient(String bankName) {
    if (bankName.contains('CIB')) return [const Color(0xFF0A2E5C), const Color(0xFF155799)];
    if (bankName.contains('NBE') || bankName.contains('الأهلي')) return [const Color(0xFF064E3B), const Color(0xFF047857)];
    if (bankName.contains('مصر')) return [const Color(0xFF881337), const Color(0xFFBE123C)];
    if (bankName.contains('QNB')) return [const Color(0xFF581C87), const Color(0xFF7E22CE)];
    if (bankName.contains('فودافون')) return [const Color(0xFF991B1B), const Color(0xFFDC2626)];
    return [const Color(0xFF4C1D95), const Color(0xFF6D28D9)];
  }

  String _getCardTypeLabel(String type) {
    switch (type) {
      case 'credit_card':
        return 'بطاقة ائتمان Titanium';
      case 'debit_card':
        return 'بطاقة خصم مباشر Platinum';
      case 'wallet':
        return 'محفظة إلكترونية';
      default:
        return 'حساب بنكي';
    }
  }

  @override
  Widget build(BuildContext context) {
    double totalBalance = calculateCashBalance(accounts);
    // نفس تعريف كارت مقارنة الشهور: الاسترداد والكاش باك مش دخل، بيقلّلوا
    // المصروف بدل ما يزوّدوا الدخل، عشان الرقمين في نفس الشاشة يتفقوا.
    // A move between his own accounts is neither income nor spending.
    final double totalIncome = sumIncome(transactions);
    final double totalExpense = sumExpense(transactions);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 56,
        titleSpacing: 8,
        title: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              (_currentIndex == 0 ? 'مرحباً، أحمد' : 'الحسابات والبطاقات البنكية'),
              maxLines: 1,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ),
        actions: [
if (kDebugMode)
IconButton(
  tooltip: 'اختبار إلزامي لـ 1000 رسالة',
  iconSize: 22,
  padding: EdgeInsets.zero,
  constraints: const BoxConstraints.tightFor(width: 38, height: 38),
  icon: isRunning1000Test
      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
      : const Icon(Icons.speed, color: Color(0xFF10B981)),
  onPressed: _runMandatory1000MessagesTest,
),
IconButton(
  tooltip: 'النسخ الاحتياطي واسترداد الرسائل',
  iconSize: 22,
  padding: EdgeInsets.zero,
  constraints: const BoxConstraints.tightFor(width: 38, height: 38),
  icon: const Icon(Icons.cloud_sync_outlined, color: Color(0xFF10B981)),
  onPressed: _showBackupRestoreModal,
),
IconButton(
  tooltip: 'تبديل الوضع الليلي والنهاري',
  iconSize: 22,
  padding: EdgeInsets.zero,
  constraints: const BoxConstraints.tightFor(width: 38, height: 38),
  icon: Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
  onPressed: widget.onToggleTheme,
),
IconButton(
  tooltip: 'تفعيل قراءة إشعارات التطبيقات',
  iconSize: 22,
  padding: EdgeInsets.zero,
  constraints: const BoxConstraints.tightFor(width: 38, height: 38),
  icon: const Icon(Icons.notifications_active_outlined),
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
  tooltip: 'مزامنة رسائل SMS',
  iconSize: 22,
  padding: EdgeInsets.zero,
  constraints: const BoxConstraints.tightFor(width: 38, height: 38),
  icon: isSyncing
      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
      : const Icon(Icons.sync),
  onPressed: _syncExistingSmsInbox,
),
if (kDebugMode)
IconButton(
  tooltip: 'مُحاكي الرسائل البنكية (14 تجربة)',
  iconSize: 22,
  padding: EdgeInsets.zero,
  constraints: const BoxConstraints.tightFor(width: 38, height: 38),
  icon: const Icon(Icons.science, color: Colors.amber),
  onPressed: _showSmsSimulatorModal,
)
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        selectedItemColor: const Color(0xFF10B981),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'الرئيسية'),
          BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: 'المحفظة'),
        ],
      ),
      body: _currentIndex == 0
          ? _buildHomeTab(totalBalance, totalIncome, totalExpense)
          : _buildWalletTab(),
    );
  }

  Widget _buildHomeTab(double totalBalance, double income, double expense) {
    // A transaction with no account is real money the app cannot place. It is
    // counted here so the total never looks complete while rows sit unlinked.
    final unassigned = transactions.where((t) => t['account_id'] == null).toList();
    final unassignedNet = unassigned.fold<double>(
      0,
      (sum, t) => sum + (t['type'] == 'credit' ? 1 : -1) * (t['amount'] as num).toDouble(),
    );
    // المصاريف بتتجمّع للشهر الحالي بس، زي عنوان الكارت، والفئات من تصنيف
    // الرسائل نفسه. لما مفيش مصاريف الشهر ده الحصص تبقى صفر بدل نسب وهمية.
    final shares = categoryShares(transactions);
    final ringPercentages = shares.percentages;
    final hasRingData = shares.hasData;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF064E3B), Color(0xFF0F766E)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF064E3B).withOpacity(0.35),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              const Text('إجمالي الرصيد المتاح', style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 6),
              Text(
                '${totalBalance.toStringAsFixed(2)} ج.م',
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.arrow_upward, color: Color(0xFF34D399), size: 16),
                          const SizedBox(width: 4),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.center,
                              child: Text('إضافة: +${income.toStringAsFixed(0)} ج.م',
                                  style: const TextStyle(color: Color(0xFF34D399), fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.arrow_downward, color: Color(0xFFF87171), size: 16),
                          const SizedBox(width: 4),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.center,
                              child: Text('خصم: -${expense.toStringAsFixed(0)} ج.م',
                                  style: const TextStyle(color: Color(0xFFF87171), fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(
    color: Colors.black.withOpacity(0.32),
    borderRadius: BorderRadius.circular(8),
    border: Border.all(color: Colors.white.withOpacity(0.18)),
  ),
  child: Text('● تتبع الرسائل: نشط', style: TextStyle(color: const Color(0xFF6EE7B7), fontSize: 9, fontWeight: FontWeight.bold)),
),
                  Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(
    color: Colors.black.withOpacity(0.32),
    borderRadius: BorderRadius.circular(8),
    border: Border.all(color: Colors.white.withOpacity(0.18)),
  ),
  child: Text(isOnline ? '● متصل (حفظ محلي آمن 100%)' : '● يعمل أوفلاين (آمن 100%)', style: TextStyle(color: (isOnline ? const Color(0xFFBFDBFE) : const Color(0xFFFDE68A)), fontSize: 9, fontWeight: FontWeight.bold)),
),
                  if (unassigned.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.32),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFDE68A).withOpacity(0.55)),
                      ),
                      child: Text(
                        '● ${unassigned.length} معاملة غير مرتبطة بحساب',
                        style: const TextStyle(
                          color: Color(0xFFFDE68A),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              if (unassigned.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'غير المرتبط مش محسوب في الرصيد (صافي ${unassignedNet.toStringAsFixed(0)} ج.م)',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 10),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),

        const Text('تحليل المصاريف الشهرية', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(
          hasRingData
              ? 'توزيع إجمالي الخصومات قبل خصم الاستردادات والكاش باك'
              : 'مفيش مصاريف مسجلة الشهر ده',
          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final ring = SizedBox(
                width: 100,
                height: 100,
                child: CustomPaint(
                  painter: CategoryRingPainter(
                    percentages: ringPercentages,
                    colors: const [
                      Color(0xFF10B981),
                      Color(0xFF3B82F6),
                      Color(0xFFF59E0B),
                      Color(0xFFEF4444),
                    ],
                  ),
                ),
              );
              final legend = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildLegendItem('طعام وبقالة', '${(ringPercentages[0] * 100).round()}%', const Color(0xFF10B981)),
                  _buildLegendItem('تحويلات إنستاباي', '${(ringPercentages[1] * 100).round()}%', const Color(0xFF3B82F6)),
                  _buildLegendItem('فواتير واتصالات', '${(ringPercentages[2] * 100).round()}%', const Color(0xFFF59E0B)),
                  _buildLegendItem('تسوق وأخرى', '${(ringPercentages[3] * 100).round()}%', const Color(0xFFEF4444)),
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
        const SizedBox(height: 14),
        MonthCompareCard(transactions: transactions),
        const SizedBox(height: 22),

        const Text('أحدث المعاملات التلقائية', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        if (transactions.isEmpty)
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Text('لا توجد معاملات مسجّلة بعد. ستظهر هنا معاملاتك بعد استيراد رسائل البنك.'),
            ),
          )
        else
          ...transactions.map((tx) {
            final isCredit = tx['type'] == 'credit';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (isCredit ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isCredit ? Icons.arrow_downward : Icons.arrow_upward,
                      color: isCredit ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tx['title'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 4),
                        Text('${tx['category']} • رسالة SMS',
                            style: const TextStyle(color: Colors.grey, fontSize: 11)),
                      ],
                    ),
                  ),
                  Text(
                    '${isCredit ? '+' : '-'}${(tx['amount'] as num).toDouble().toStringAsFixed(2)}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: isCredit ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildLegendItem(String title, String percent, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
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
          Text(percent, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildWalletTab() {
    final cards = accounts.where((a) => a['account_type'].toString().contains('card')).toList();
    final otherAccounts = accounts.where((a) => !a['account_type'].toString().contains('card')).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            side: const BorderSide(color: Color(0xFF10B981)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: _showAddCardDialog,
          icon: const Icon(Icons.add_card, color: Color(0xFF10B981)),
          label: const Text('+ إضافة حساب أو بطاقة بنكية',
              style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 20),

        if (cards.isNotEmpty) ...[
          SizedBox(
            height: 205,
            child: PageView.builder(
              controller: PageController(viewportFraction: 0.93),
              itemCount: cards.length,
              itemBuilder: (context, index) => _buildRealistic3DCard(cards[index]),
            ),
          ),
          const SizedBox(height: 24),
        ],

        const Text('الحسابات والمحافظ المرتبطة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        if (accounts.isEmpty)
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Text('اضغط على "+ إضافة حساب أو بطاقة بنكية" بالأعلى لربط بطاقاتك.'),
            ),
          )
        else
          ...(otherAccounts.isNotEmpty ? otherAccounts : accounts).map((acc) {
            final colors = _getBankGradient(acc['bank_name']);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border(right: BorderSide(color: colors[1], width: 4)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: colors[1].withOpacity(0.15),
                    child: Icon(Icons.account_balance, color: colors[1]),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(acc['bank_name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 4),
                        Text('ينتهي بـ: ***${acc['last4']} • متصل تلقائياً',
                            style: const TextStyle(color: Colors.grey, fontSize: 11)),
                      ],
                    ),
                  ),
                  Text(
                    '${(acc['balance'] as num).toDouble().toStringAsFixed(2)} ج.م',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildRealistic3DCard(Map<String, dynamic> card) {
    final gradientColors = _getBankGradient(card['bank_name']);
    return Container(
      margin: const EdgeInsets.only(left: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: gradientColors[0].withOpacity(0.45),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(card['bank_name'],
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                  Text(_getCardTypeLabel(card['account_type']),
                      style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ],
              ),
              const Icon(Icons.contactless, color: Colors.white70, size: 28),
            ],
          ),
          Row(
            children: [
              Container(
                width: 44,
                height: 32,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFDE047), Color(0xFFCA8A04)]),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card['account_type'] == 'credit_card' ? 'الحد الائتماني المتاح' : 'رصيد الحساب',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                  Text(
                    '${(card['balance'] as num).toDouble().toStringAsFixed(2)} ج.م',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 21),
                  ),
                ],
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '****  ****  ****  ${card['last4']}',
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: Colors.white, letterSpacing: 2, fontSize: 15),
              ),
              const Text('12/28', style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}
