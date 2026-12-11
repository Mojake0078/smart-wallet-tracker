import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';

import 'app_colors.dart';
import 'contact_screen.dart';
import 'crash_log.dart';
import 'bank_card_theme.dart';
import 'manual_tests_screen.dart';
import 'money_format.dart';
import 'transaction_card.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'month_compare.dart';
import 'sms_inbox.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // سجل الأعطال: كل خطأ غير متوقع بيتكتب محلياً (من غير أي بيانات شخصية)
  // عشان يبقى مع المستخدم حاجة يبعتها لو حصلت مشكلة.
  CrashLogger.instance.install();
  runApp(const SmartBankTrackerApp());
}

/// Cash-like funds shown in the home total. Available credit is a borrowing
/// limit, not money held in a bank account or wallet, so it is excluded.
double calculateCashBalance(Iterable<Map<String, dynamic>> accounts) {
  return accounts
      // الحساب المقفول رصيده اتنقل للحساب الجديد، فلو اتحسب تاني الرصيد يتضاعف.
      .where((account) => account['closed_at'] == null)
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

    String type = 'debit';
    if (RegExp(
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
    final cardMatch = RegExp(
      r'(?:\*{2,}|بـ\s*#?\s*|ending\s*(?:with\s*)?|المنتهي(?:ة|ه)?\s*|ينتهي\s*|A/C\s*\*{2,4}|رقم\s*|card\s*(?:X{2,}[- ]?)?|account\s*|01[0125]\*{4})(?:\*+)?(\d{4})(?!\d)',
      caseSensitive: false,
    ).firstMatch(sms) ??
        RegExp(
          r'(?:المنتهي|المنتهية|المنتهى|ينتهي|تنتهي|ending|على|من|إلى|لحسابكم|لحسابك)[^\d]{0,12}(\d{4})(?!\d)',
          caseSensitive: false,
        ).firstMatch(sms);
    final last4 = cardMatch?.group(1);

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
      r'(?:لدى|عند|للشراء من|سداد فاتورة|إلى المستفيد|من التاجر|محفظة|من|إلى|على|at|from|to|by)\s+(?!حسابك|حسابكم|بطاقتك|بطاقتكم|بطاقة|شبكة|رقم)(?=[^\s]*[A-Za-z\u0600-\u06FF])([A-Za-z0-9\u0600-\u06FF\s._-]+?)(?=\s+بتاريخ|\s+عبر|\s+بمبلغ|\s+باستخدام|\s+برقم|\s+رقم|\s+في\s|\s+يوم|\s+الساعة|\s+on|\s+via|\s+for|\s*\(|$)',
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

    final category = _classifyCategory(merchant, sms, type);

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
        // PRAGMA لازم rawQuery: على Android، execute بيرمي
        // «Queries can be performed using SQLiteDatabase query or rawQuery
        // methods only» وده بيمنع فتح قاعدة البيانات على الجهاز خالص.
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
            closed_at TEXT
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
            created_at TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await migrateV1ToV2(db);
        }
        if (oldVersion < 3) {
          // الحساب المقفول بيفضل موجود بمعاملاته، وclosed_at هي اللي بتعلّمه.
          await db.execute('ALTER TABLE accounts ADD COLUMN closed_at TEXT');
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

  /// تعديل رصيد/اسم حساب من غير ما نلمس أرقامه.
  Future<void> updateAccountDetails({
    required int accountId,
    required String bankName,
    required double balance,
  }) async {
    final db = await instance.database;
    await db.update(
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
  }) async {
    final db = await instance.database;
    return db.transaction<int>((txn) async {
      await txn.update(
        'accounts',
        {'closed_at': DateTime.now().toIso8601String()},
        where: 'id = ? AND closed_at IS NULL',
        whereArgs: [accountId],
      );
      return txn.insert('accounts', {
        'bank_name': bankName.trim(),
        'account_type': accountType,
        'last4': EgyptSmsParser.normalizeTo123(last4).trim(),
        'balance': balance,
      });
    });
  }

  /// عدد المعاملات المرتبطة بحساب — بتتعرض في تأكيد الحذف قبل ما المستخدم
  /// يوافق، عشان يعرف حجم اللي بيروح.
  Future<int> countTransactionsForAccount(int accountId) async {
    final db = await instance.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM transactions WHERE account_id = ?',
      [accountId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// بتحذف الحساب وكل معاملاته في معاملة ذرية واحدة: يا الاتنين يتحذفوا، يا
  /// ولا حاجة. وبترجّع عدد المعاملات اللي اتحذفت.
  Future<int> deleteAccountCascade(int accountId) async {
    final db = await instance.database;
    return db.transaction<int>((txn) async {
      final rows = await txn.rawQuery(
        'SELECT COUNT(*) AS c FROM transactions WHERE account_id = ?',
        [accountId],
      );
      final count = (rows.first['c'] as int?) ?? 0;
      await txn.delete('transactions',
          where: 'account_id = ?', whereArgs: [accountId]);
      await txn.delete('accounts', where: 'id = ?', whereArgs: [accountId]);
      return count;
    });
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
      final dedupeKey = '$senderKey|${parsed.normalizedRawSms}|'
          '${eventTime.millisecondsSinceEpoch ~/ 60000}';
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
        final matches = await txn.query('accounts',
            where: 'last4 = ?', whereArgs: [parsed.last4Digits]);
        final senderKey = sender.toLowerCase();
        final bankMatches = matches.where((account) {
          final bank = (account['bank_name'] ?? '').toString().toLowerCase();
          bool hasAlias(String alias) =>
              RegExp('(^|[^a-z])${RegExp.escape(alias)}([^a-z]|\$)')
                  .hasMatch(senderKey);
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
        }).toList();
        if (bankMatches.length == 1) matchedAccount = bankMatches.first;
      } else if (parsed.bankCode.contains('VF-CASH') ||
          parsed.bankCode.contains('VODAFONE')) {
        final wallets = await txn.query('accounts',
            where: '(bank_name LIKE ? OR bank_name LIKE ? OR bank_name LIKE ?) AND account_type = ?',
            whereArgs: ['%فودافون%', '%Vodafone%', '%VF-Cash%', 'wallet'], limit: 2);
        if (wallets.length == 1) matchedAccount = wallets.first;
      }
      // No account suffix means no automatic balance mutation: do not guess.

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
      }, conflictAlgorithm: ConflictAlgorithm.abort);

      // Only the explicit historical inbox-sync path skips balance mutation.
      // A delayed live SMS must still be applied; event age alone cannot tell
      // whether its effect is already reflected in the current balance.
      if (matchedAccount != null && !isHistoricalImport) {
        final accountId = matchedAccount['id'] as int;
        final current = (matchedAccount['balance'] as num).toDouble();
        final isCreditCard = matchedAccount['account_type'] == 'credit_card';
        var updated = current + (parsed.type == 'credit' ? parsed.amount : -parsed.amount);
        if (isCreditCard && parsed.newAvailableCredit != null &&
            parsed.newAvailableCredit! >= 0) {
          updated = parsed.newAvailableCredit!;
        } else if (!isCreditCard && parsed.newBalance != null &&
            parsed.newBalance! >= 0) {
          // Accept the SMS balance only when it closely agrees with the
          // balance derived from this transaction. A broad amount-based
          // tolerance can silently import stale balances from old messages.
          final diff = (parsed.newBalance! - updated).abs();
          if (diff <= 5.0) updated = parsed.newBalance!;
        }
        await txn.update('accounts', {'balance': updated},
            where: 'id = ?', whereArgs: [accountId]);
      }
      return txId > 0;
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
    final txs = await getTransactions();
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
                    : '$senderFromBackup|$normSms|'
                        '${(DateTime.tryParse(receivedAtText)?.millisecondsSinceEpoch ?? 0) ~/ 60000}';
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
    // أداة تطوير بس، وبترمي بدل ما تزرع حسابات تجريبية في نسخة release.
    // kDebugMode ثابت وقت الترجمة، فالفرع ده بيتشال من نسخة release أصلاً.
    if (!kDebugMode) {
      throw StateError('Mandatory 1000-message benchmark is debug-only');
    }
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
      if (event.packageName == null || !_allowedApps.contains(event.packageName)) {
        return;
      }
      final sender = event.title ?? 'Unknown';
      final body = event.content ?? '';
      final isSaved = await DatabaseService.instance.processIncomingSms(sender, body);
      if (isSaved) _onNewTransactionCallback?.call();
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
  // أول تحميل من قاعدة البيانات: قبل ما يخلص، الشاشة كانت بتعرض أصفار
  // لحظة، وده كان بيبين للمستخدم إن رصيده صفر.
  bool isInitialLoading = true;
  String? loadErrorMessage;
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
    await _refreshData();
    if (mounted) setState(() => isInitialLoading = false);
    await _drainNativeSmsInbox();
    await _catchUpInboxOnStartup();
    await _refreshData();
    _monitorConnectivity();
    await NotificationTrackerService.initialize(() async {
      await _refreshData();
    });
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
          DatabaseService.instance.processIncomingSms(
        message.sender,
        message.body,
        receivedAt: DateTime.tryParse(message.receivedAt),
      ),
    );
    if (result.error != null) {
      // Keep the pending batch on disk so it can be retried next launch.
      debugPrint('Native SMS inbox sync failed: ${result.error}');
    } else if (result.stoppedOnAckFailure) {
      debugPrint('SMS inbox batch was not acknowledged; it stays on disk');
    }
    return result.saved;
  }

  /// Imports bank SMS from the system inbox that are not in the database yet.
  ///
  /// Android delivers no SMS_RECEIVED broadcast to a package that was
  /// force-stopped or has never been launched, so the durable queue never sees
  /// those messages. The system inbox still holds them, and the dedupe key
  /// stops a message the queue already imported from being stored twice. It
  /// runs on every launch, so it stays silent and bounded.
  Future<void> _catchUpInboxOnStartup() async {
    try {
      if (await Permission.sms.status != PermissionStatus.granted) return;
      final List<SmsMessage> messages = await SmsQuery().querySms(
        kinds: [SmsQueryKind.inbox],
        count: 200,
      );
      var saved = 0;
      for (final SmsMessage message in messages) {
        final bool wasSaved = await DatabaseService.instance.processIncomingSms(
          message.address ?? '',
          message.body ?? '',
          receivedAt: message.date,
          isHistoricalImport: true,
        );
        if (wasSaved) saved++;
      }
      if (saved > 0) {
        debugPrint('Startup inbox catch-up imported $saved SMS');
      }
    } catch (error) {
      debugPrint('Startup inbox catch-up failed: $error');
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
  void dispose() {
    unawaited(_connectivitySubscription?.cancel());
    _connectivitySubscription = null;
    super.dispose();
  }

  Future<void> _refreshData() async {
    try {
      final loadedAccounts = await DatabaseService.instance.getAccounts();
      final loadedTxs = await DatabaseService.instance.getTransactions();
      if (mounted) {
        setState(() {
          accounts = loadedAccounts;
          transactions = loadedTxs;
          loadErrorMessage = null;
        });
      }
    } catch (e) {
      debugPrint('REFRESH_FAILED >>> $e');
      if (mounted) setState(() => loadErrorMessage = 'تعذر قراءة بياناتك المحفوظة.');
    }
  }

  Future<void> _syncExistingSmsInbox() async {
    setState(() => isSyncing = true);
    // من غير finally، أي استثناء من قراءة صندوق الرسائل (بيحصل على أجهزة
    // معينة) كان بيسيب أيقونة المزامنة بتلف للأبد ومن غير أي رسالة.
    try {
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
        return;
      }

      if (!permission.isGranted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('مزامنة الرسائل محتاجة إذن قراءة الرسائل.')),
          );
        }
        return;
      }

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
    } catch (e) {
      debugPrint('SYNC_FAILED >>> $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('فشلت مزامنة الرسائل. جرّب تاني، ولو المشكلة استمرت اقفل التطبيق وافتحه.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isSyncing = false);
    }
  }

  Future<void> _runMandatory1000MessagesTest() async {
    if (!kDebugMode) return;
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

  /// حفظ النسخة الاحتياطية في ملف يختار المستخدم مكانه (منتقي النظام)، عشان
  /// تفضل معاه بعد إعادة تثبيت التطبيق. مفيش أي صلاحية إضافية: منتقي النظام
  /// (SAF) هو اللي بيمنح الوصول للملف المختار بس.
  Future<void> _exportBackupToFile() async {
    try {
      final String backupJson =
          await DatabaseService.instance.exportBackupJson();
      final DateTime now = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final String fileName =
          'smart-wallet-backup-${now.year}-${two(now.month)}-${two(now.day)}.json';
      final String? savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'احفظ النسخة الاحتياطية',
        fileName: fileName,
        type: FileType.any,
        bytes: Uint8List.fromList(utf8.encode(backupJson)),
      );
      if (savedPath == null) return; // المستخدم قفل النافذة من غير ما يحفظ.
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'اتحفظت النسخة الاحتياطية في «$fileName». احتفظ بالملف في مكان تقدر توصله بعد إعادة التثبيت.')),
      );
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
        withData: true,
      );
      if (result == null || result.files.isEmpty) return; // اتلغى الاختيار.
      final PlatformFile picked = result.files.first;
      String content;
      if (picked.bytes != null) {
        content = utf8.decode(picked.bytes!);
      } else if (picked.path != null) {
        content = await File(picked.path!).readAsString();
      } else {
        throw const FormatException('الملف مش مقروء');
      }
      final int count =
          await DatabaseService.instance.restoreBackupJson(content);
      await _refreshData();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم استرداد $count رسالة وحساب من الملف بنجاح!')),
      );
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
              Text(
                'النسخة الاحتياطية ملف تحفظه في أي مكان تحبه (الملفات، بطاقة الذاكرة، Drive). '
                'لو مسحت التطبيق أو غيّرت الموبايل، تختار الملف ده وتستعيد منه كل حساباتك ورسائلك.',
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
                  icon: const Icon(Icons.save_alt),
                  label: const Text('حفظ نسخة احتياطية في ملف (JSON)'),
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
                  icon: const Icon(Icons.file_open_outlined),
                  label: const Text('استعادة من ملف'),
                ),
              ),
              const SizedBox(height: 18),
              Text('أو الصق كود النسخة الاحتياطية يدوياً:',
                  style: TextStyle(
                      color: AppColors.secondaryText(context), fontSize: 12)),
              const SizedBox(height: 8),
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
                  icon: Icon(Icons.restore, color: AppColors.credit(context)),
                  label: Text('استرداد الرسائل والحسابات الآن (Restore)',
                      style: TextStyle(color: AppColors.credit(context), fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSmsSimulatorModal() {
    // مفيش أي طريق للمحاكي في نسخة release: الزر نفسه kDebugMode، والده حزام
    // تاني لو حد نادى الدالة من مكان تاني.
    if (!kDebugMode) return;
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
    // على الشاشات الضيقة (320dp) الأيقونات بتاكل مساحة العنوان، فبنضغطها
    // بدل ما العنوان يتقص حرفين.
    final bool compactHeader = MediaQuery.sizeOf(context).width < 380;
    final double actionSize = compactHeader ? 32 : 38;
    final double actionIconSize = compactHeader ? 19 : 22;
    double totalBalance = calculateCashBalance(accounts);
    // نفس تعريف كارت مقارنة الشهور: الاسترداد والكاش باك مش دخل، بيقلّلوا
    // المصروف بدل ما يزوّدوا الدخل، عشان الرقمين في نفس الشاشة يتفقوا.
    double totalIncome = transactions
        .where((t) => t['type'] == 'credit' && !isRefundCredit(t))
        .fold(0.0, (sum, t) => sum + (t['amount'] as num).toDouble());
    double totalRefund = transactions
        .where(isRefundCredit)
        .fold(0.0, (sum, t) => sum + (t['amount'] as num).toDouble());
    double totalExpense = math.max(
        0.0,
        transactions
                .where((t) => t['type'] == 'debit')
                .fold(0.0, (sum, t) => sum + (t['amount'] as num).toDouble()) -
            totalRefund);

    CrashLogger.instance
        .setScreen(_currentIndex == 0 ? 'الرئيسية' : 'المحفظة');
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 56,
        titleSpacing: 8,
        // FittedBox.scaleDown كان بيعصر العنوان لحد ما يبقى غير مقروء على 320dp
        // لما الأدوات بتاخد مساحة الهيدر كلها؛ القص بالنقط أوضح بكتير.
        title: Text(
          (_currentIndex == 0 ? 'مرحباً، أحمد' : 'الحسابات والبطاقات البنكية'),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        actions: [
// إعدادات التطبيق: مكان واحد يجمع «اتصل بينا» وأي إعدادات جاية.
PopupMenuButton<String>(
  tooltip: 'إعدادات',
  iconSize: actionIconSize,
  padding: EdgeInsets.zero,
  constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
  onSelected: (String value) {
    if (value == 'contact') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ContactScreen()),
      );
    }
  },
  itemBuilder: (BuildContext context) => const <PopupMenuEntry<String>>[
    PopupMenuItem<String>(value: 'contact', child: Text('اتصل بينا')),
  ],
),
// أداة الاختبار اليدوي لازم توصل من أي موبايل، فمش بتختفي على الشاشات
// الضيقة زي باقي أدوات التطوير.
if (kDebugMode)
IconButton(
  tooltip: 'قائمة الاختبار اليدوي',
  iconSize: actionIconSize,
  padding: EdgeInsets.zero,
  constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
  icon: const Icon(Icons.fact_check_outlined, color: Color(0xFF38BDF8)),
  onPressed: _openManualTests,
),
if (kDebugMode && !compactHeader)
IconButton(
  tooltip: 'اختبار إلزامي لـ 1000 رسالة',
  iconSize: actionIconSize,
  padding: EdgeInsets.zero,
  constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
  icon: isRunning1000Test
      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
      : const Icon(Icons.speed, color: Color(0xFF10B981)),
  onPressed: _runMandatory1000MessagesTest,
),
IconButton(
  tooltip: 'النسخ الاحتياطي واسترداد الرسائل',
  iconSize: actionIconSize,
  padding: EdgeInsets.zero,
  constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
  icon: const Icon(Icons.cloud_sync_outlined, color: Color(0xFF10B981)),
  onPressed: _showBackupRestoreModal,
),
IconButton(
  tooltip: 'تبديل الوضع الليلي والنهاري',
  iconSize: actionIconSize,
  padding: EdgeInsets.zero,
  constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
  icon: Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
  onPressed: widget.onToggleTheme,
),
IconButton(
  tooltip: 'تفعيل قراءة إشعارات التطبيقات',
  iconSize: actionIconSize,
  padding: EdgeInsets.zero,
  constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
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
  iconSize: actionIconSize,
  padding: EdgeInsets.zero,
  constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
  icon: isSyncing
      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
      : const Icon(Icons.sync),
  onPressed: _syncExistingSmsInbox,
),
if (kDebugMode && !compactHeader)
IconButton(
  tooltip: 'مُحاكي الرسائل البنكية (14 تجربة)',
  iconSize: actionIconSize,
  padding: EdgeInsets.zero,
  constraints: BoxConstraints.tightFor(width: actionSize, height: actionSize),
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
      body: isInitialLoading
          ? _buildLoadingState()
          : loadErrorMessage != null && accounts.isEmpty && transactions.isEmpty
              ? _buildErrorState(loadErrorMessage!)
              : _currentIndex == 0
                  ? _buildHomeTab(totalBalance, totalIncome, totalExpense)
                  : _buildWalletTab(),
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
  Widget _sectionTitle(String title) => Text(title,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold));

  Widget _buildHomeTab(double totalBalance, double income, double expense) {
    // المصاريف بتتجمّع للشهر الحالي بس، زي عنوان الكارت، والفئات من تصنيف
    // الرسائل نفسه. لما مفيش مصاريف الشهر ده الحصص تبقى صفر بدل نسب وهمية.
    final shares = categoryShares(transactions);
    final ringPercentages = shares.percentages;
    final hasRingData = shares.hasData;
    final List<int> ringPercents =
        ringPercentages.map((p) => (p * 100).round()).toList();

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
                formatMoney(totalBalance),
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
                              child: Text('إضافة: +${formatMoney(income, decimals: false)}',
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
                              child: Text('خصم: -${formatMoney(expense, decimals: false)}',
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
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        _sectionTitle('تحليل المصاريف الشهرية'),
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
                  _buildLegendItem('طعام وبقالة',
                      hasRingData ? '${ringPercents[0]}%' : '—',
                      const Color(0xFF10B981)),
                  _buildLegendItem('تحويلات إنستاباي',
                      hasRingData ? '${ringPercents[1]}%' : '—',
                      const Color(0xFF3B82F6)),
                  _buildLegendItem('فواتير واتصالات',
                      hasRingData ? '${ringPercents[2]}%' : '—',
                      const Color(0xFFF59E0B)),
                  _buildLegendItem('تسوق وأخرى',
                      hasRingData ? '${ringPercents[3]}%' : '—',
                      const Color(0xFFEF4444)),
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

        _sectionTitle('أحدث المعاملات التلقائية'),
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
            return GestureDetector(
              onTap: () => _showTransactionDetail(tx),
              child: Container(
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
                      color: (isCredit ? AppColors.credit(context) : AppColors.debit(context))
                          .withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isCredit ? Icons.arrow_downward : Icons.arrow_upward,
                      color: isCredit ? AppColors.credit(context) : AppColors.debit(context),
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
                            style: TextStyle(
                                color: AppColors.secondaryText(context), fontSize: 11)),
                      ],
                    ),
                  ),
                  Text(
                    '${isCredit ? '+' : '-'}${formatMoney(tx['amount'] as num, withCurrency: false)}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: isCredit ? AppColors.credit(context) : AppColors.debit(context),
                    ),
                  ),
                ],
              ),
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
          Text(percent,
              style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontWeight: FontWeight.bold,
                  fontSize: 12)),
        ],
      ),
    );
  }

  /// تأكيد حذف حساب: بيقول للمستخدم عدد المعاملات اللي هتتحذف معاه قبل ما يوافق.
  Future<void> _confirmDeleteAccount(Map<String, dynamic> account) async {
    final int accountId = account['id'] as int;
    final int linked =
        await DatabaseService.instance.countTransactionsForAccount(accountId);
    if (!mounted) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حذف الحساب'),
          content: Text(
            'هيتحذف «${account['bank_name']} — ***${account['last4']}» '
            'ومعاه $linked معاملة مرتبطة بيه.\n\n'
            'الحذف نهائي ومش ممكن الرجوع فيه.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final int deleted =
        await DatabaseService.instance.deleteAccountCascade(accountId);
    await _refreshData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('اتحذف الحساب و$deleted معاملة مرتبطة بيه.')),
      );
    }
  }

  /// فتح قائمة الاختبار اليدوي. الحراسة جوه الدالة نفسها، وkDebugMode ثابت
  /// وقت الترجمة، فالكود ده بيتشال من نسخة release بالكامل.
  void _openManualTests() {
    if (!kDebugMode) return;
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

  /// تفاصيل المعاملة: بتفتح بطاقة المعاملة الكاملة (نفس الرسالة الأصلية
  /// والأرقام زي ما البنك بعتها) بدل ما الصف المختصر يخبي حاجة.
  Future<void> _showTransactionDetail(Map<String, dynamic> tx) async {
    Map<String, dynamic>? account;
    for (final a in accounts) {
      if (a['id'] == tx['account_id']) {
        account = a;
        break;
      }
    }
    final DateTime? when = DateTime.tryParse(
        (tx['received_at'] ?? tx['created_at'] ?? '').toString());
    String two(int v) => v.toString().padLeft(2, '0');
    final TransactionCardData data = TransactionCardData(
      bankTheme: _bankThemeForTransaction(tx, account),
      amount: (tx['amount'] as num).toDouble(),
      direction:
          tx['type'] == 'credit' ? TxDirection.income : TxDirection.expense,
      merchant: tx['title']?.toString(),
      dateText:
          when == null ? null : '${two(when.day)}/${two(when.month)}/${when.year}',
      timeText: when == null ? null : '${two(when.hour)}:${two(when.minute)}',
      last4: account?['last4']?.toString(),
      rawText: (tx['raw_sms'] ?? '').toString(),
    );
    final double cardWidth = MediaQuery.sizeOf(context).width - 32;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('تفاصيل المعاملة',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TransactionCard(data: data, width: cardWidth),
            ],
          ),
        ),
      ),
    );
  }

  /// تعديل حساب: لو الأرقام زي ما هي بنعدّل في مكانه، ولو اتغيرت بنقفل القديم
  /// ونفتح واحد جديد — بعد ما نقول للمستخدم بالحرف إيه اللي هيحصل.
  Future<void> _showEditAccountDialog(Map<String, dynamic> account) async {
    final TextEditingController last4Controller =
        TextEditingController(text: account['last4'].toString());
    final TextEditingController balanceController = TextEditingController(
        text: (account['balance'] as num).toDouble().toStringAsFixed(2));

    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تعديل الحساب'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: last4Controller,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: const InputDecoration(
                  labelText: 'آخر 4 أرقام',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: balanceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'الرصيد / الحد المتاح',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (proceed != true) return;

    final int accountId = account['id'] as int;
    final String oldLast4 = account['last4'].toString();
    final String newLast4 =
        EgyptSmsParser.normalizeTo123(last4Controller.text).trim();
    final double balance =
        double.tryParse(balanceController.text.trim()) ?? 0.0;
    if (newLast4.length != 4) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('آخر 4 أرقام لازم تكون 4 أرقام.')),
        );
      }
      return;
    }

    if (newLast4 == oldLast4) {
      await DatabaseService.instance.updateAccountDetails(
        accountId: accountId,
        bankName: account['bank_name'].toString(),
        balance: balance,
      );
      await _refreshData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اتحدث الحساب.')),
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

  Widget _buildWalletTab() {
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
          icon: Icon(Icons.add_card, color: AppColors.credit(context)),
          label: Text('+ إضافة حساب أو بطاقة بنكية',
              style: TextStyle(color: AppColors.credit(context), fontWeight: FontWeight.bold)),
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
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'اضغط مطوّل على البطاقة لحذفها، أو على أيقونة الحذف في قائمة الحسابات.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppColors.secondaryText(context), fontSize: 11),
            ),
          ),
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
          _sectionTitle('الحسابات والمحافظ المرتبطة'),
          const SizedBox(height: 12),
        ],
        // البطاقات معروضة في الكاروسيل فوق، فمينفعش تتكرر هنا؛ القائمة للمحافظ والحسابات بس.
        ...otherAccounts.map((acc) {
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
                  // المبلغ تحت اسم الحساب مش جنبه: على 320dp كان بيزاحم
                  // الاسم والتلميح على نفس السطر فيتقطّعوا.
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(acc['bank_name'],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 2),
                        Text('ينتهي بـ: ***${acc['last4']} • متصل تلقائياً',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: AppColors.secondaryText(context),
                                fontSize: 11)),
                        const SizedBox(height: 4),
                        Text(
                          formatMoney(acc['balance'] as num),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'تعديل الحساب',
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints.tightFor(width: 32, height: 32),
                    icon: Icon(Icons.edit_outlined,
                        size: 20, color: AppColors.secondaryText(context)),
                    onPressed: () => _showEditAccountDialog(acc),
                  ),
                  IconButton(
                    tooltip: 'حذف الحساب',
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

        if (closedAccounts.isNotEmpty) ...[
          const SizedBox(height: 10),
          _sectionTitle('حسابات مقفولة'),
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
                color: Theme.of(context).cardColor,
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
      ],
    );
  }

  Widget _buildRealistic3DCard(Map<String, dynamic> card) {
    final gradientColors = _getBankGradient(card['bank_name']);
    // الضغط المطوّل على البطاقة بيفتح تأكيد الحذف؛ وفيه سطر تلميح تحت
    // الكاروسيل بيقول للمستخدم كده.
    return GestureDetector(
      onLongPress: () => _confirmDeleteAccount(card),
      child: _buildCardSurface(card, gradientColors),
    );
  }

  Widget _buildCardSurface(
      Map<String, dynamic> card, List<Color> gradientColors) {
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
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      card['account_type'] == 'credit_card' ? 'الحد الائتماني المتاح' : 'رصيد الحساب',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        formatMoney(card['balance'] as num),
                        textDirection: TextDirection.ltr,
                        maxLines: 1,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 21),
                      ),
                    ),
                  ],
                ),
              ),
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
                    style: const TextStyle(color: Colors.white, letterSpacing: 2, fontSize: 15),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text('12/28', style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}
