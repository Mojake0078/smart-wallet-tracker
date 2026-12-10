import 'dart:io';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import 'sms_booking.dart';
import 'sms_date.dart';
import 'sms_inbox.dart';
import 'sms_reader_v2.dart';

class WalletIngest {
  static const _channel = MethodChannel('smart_wallet/sms_inbox');
  static final _bankAliases = <String, String>{
    'NBE': 'NBE',
    'البنك الأهلي المصري - NBE': 'NBE',
    'NBE الأهلي': 'NBE',
    'CIB': 'CIB',
    'البنك التجاري الدولي - CIB': 'CIB',
    'BM': 'BM',
    'بنك مصر - Banque Misr': 'BM',
    'بنك مصر': 'BM',
    'QNB': 'QNB',
    'بنك قطر الوطني - QNB': 'QNB',
    'VF-Cash': 'VF-CASH',
    'فودافون كاش - VF-Cash': 'VF-CASH',
    'فودافون كاش': 'VF-CASH',
    'InstaPay': 'INSTAPAY',
    'إنستاباي - InstaPay': 'INSTAPAY',
  };

  static String? bankCodeFor(String name) => _bankAliases[name.trim()];

  static Future<void> createReceiptTable(Database db) => db.execute('''
    CREATE TABLE sms_receipts (
      id TEXT PRIMARY KEY NOT NULL,
      status TEXT NOT NULL,
      reason TEXT
    )
  ''');

  // Never clear the native file after reading: another SMS could arrive during
  // this import. The receipt and balance move commit together in SQLite.
  static Future<int> drain(Database db) async {
    if (!Platform.isAndroid) return 0;
    final path = await _channel.invokeMethod<String>('inboxPath');
    if (path == null) return 0;
    final file = File(path);
    if (!await file.exists()) return 0;
    final snapshot = await file.readAsString();
    final lastComplete = snapshot.lastIndexOf('\n');
    if (lastComplete < 0) return 0;
    var booked = 0;
    for (final sms in parseInbox(snapshot.substring(0, lastComplete + 1))) {
      if (await book(db, sms)) booked++;
    }
    return booked;
  }

  static Future<bool> book(Database db, InboxSms sms) async {
    final body = sms.body.trim();
    if (body.isEmpty) return false;
    return db.transaction((txn) async {
      Future<bool> finish(String status, [String? reason]) async {
        await txn.insert(
            'sms_receipts', {'id': sms.id, 'status': status, 'reason': reason});
        return status == 'booked';
      }

      if ((await txn.query('sms_receipts',
              columns: ['id'], where: 'id = ?', whereArgs: [sms.id], limit: 1))
          .isNotEmpty) return false;
      final accounts = await txn.query('accounts');
      final candidates = accounts.map((row) {
        final code = bankCodeFor(row['bank_name'] as String) ?? '';
        return WalletAccount(
            id: row['id'].toString(),
            bankCode: code,
            last4: row['last4'] as String,
            kind: code == 'VF-CASH'
                ? 'vodafone'
                : (code == 'INSTAPAY' ? 'instapay' : 'bank'));
      }).toList();
      if (body.length > SmsReaderV2.maxBody) {
        return finish('review', 'نص الرسالة يتجاوز حد التحليل');
      }
      final currencyText = SmsReaderV2.normalize(body);
      if (!RegExp(r'\bEGP\b|جنيه|جم|ج\.م', caseSensitive: false)
              .hasMatch(currencyText) ||
          RegExp(r'\b(USD|EUR|SAR|AED|GBP|KWD|QAR|BHD|OMR|JOD)\b|دولار|يورو|ريال|درهم',
                  caseSensitive: false)
              .hasMatch(currencyText)) {
        return finish('review', 'العملة غير مؤكدة بالجنيه المصري');
      }
      final sender = bankCodeFor(sms.sender) ?? sms.sender;
      final booking = SmsBooking.read(sender, body, candidates);
      if (booking == null) return finish('unparsed');
      if (!booking.ready ||
          booking.direction.conflicted ||
          booking.readerDisagrees ||
          booking.account.method == MatchMethod.singleAccount) {
        return finish(
            'review',
            [...booking.reviewReasons, 'راجع البنك واتجاه العملية قبل تسجيلها']
                .join(' / '));
      }
      final accountId = int.parse(booking.account.accountId!);
      final account = accounts.singleWhere((row) => row['id'] == accountId);
      final amount = booking.parsed.amount;
      if (!amount.isFinite || amount <= 0)
        return finish('review', 'المبلغ غير صالح');
      final type = booking.direction.direction.name;
      final received =
          DateTime.tryParse(sms.receivedAt)?.toLocal() ?? DateTime.now();
      final parsedDate = SmsDate.extract(body);
      // Do not treat the day-only date in the SMS as the transaction's time.
      final date = parsedDate == null
          ? received
          : DateTime(parsedDate.year, parsedDate.month, parsedDate.day,
              received.hour, received.minute, received.second);
      final duplicate = (await txn.query('transactions',
                  columns: ['id'],
                  where: 'raw_sms = ?',
                  whereArgs: [body],
                  limit: 1))
              .isNotEmpty ||
          (await txn.query('transactions',
                  columns: ['id'],
                  where: 'raw_sms = ?',
                  whereArgs: [SmsReaderV2.normalize(body)],
                  limit: 1))
              .isNotEmpty;
      if (duplicate) return finish('review', 'نفس نص عملية موجودة بالفعل');
      await txn.insert('transactions', {
        'account_id': accountId,
        'title': booking.parsed.merchant,
        'type': type,
        'amount': amount,
        'category': booking.parsed.category,
        'raw_sms': body,
        'created_at': date.toIso8601String(),
      });
      final balance = (account['balance'] as num).toDouble();
      final updated = await txn.update('accounts',
          {'balance': balance + (type == 'credit' ? amount : -amount)},
          where: 'id = ?', whereArgs: [accountId]);
      if (updated != 1) throw StateError('Account update was not applied');
      return finish('booked');
    });
  }
}
