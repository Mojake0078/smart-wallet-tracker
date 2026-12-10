// Item 14 numbers: 1000 messages in one go, and 200 arriving one at a time.
// Both paths are measured: the app's own (DatabaseService.processIncomingSms in
// lib/main.dart) and the new booking layer (lib/sms_booking.dart) writing to the
// same tables, so the difference is a number and not an opinion.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/sms_booking.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const List<List<String>> _accounts = <List<String>>[
  <String>['NBE', 'debit_card', '4512', '18450'],
  <String>['CIB', 'credit_card', '4456', '48759'],
  <String>['BM', 'credit_card', '3091', '13560'],
  <String>['QNB', 'debit_card', '3321', '11360'],
  <String>['VF-Cash', 'wallet', '0101', '2699'],
  <String>['InstaPay', 'wallet', '0006', '2550'],
  <String>['HSBC', 'credit_card', '7740', '40000'],
  <String>['ADIB', 'bank_account', '9876', '8000'],
];

const List<String> _merchants = <String>[
  'CARREFOUR EGYPT',
  'TALABAT EGYPT',
  'AMAZON.EG',
  'VODAFONE EGYPT',
  'UBER EGYPT',
  'ZARA EGYPT',
  'NOON.COM',
  'IKEA EGYPT',
  'CAREEM',
  'BIM',
];

/// A distinct, realistic message per index: no two share a body, so nothing can
/// be dropped as a duplicate by the database and hide a real loss.
List<List<String>> _messages(int count, {int startAt = 0}) => <List<String>>[
      for (var i = startAt; i < startAt + count; i++)
        <String>[
          _accounts[i % _accounts.length][0],
          'تم خصم مبلغ ${(50 + i * 3.25).toStringAsFixed(2)} جم من بطاقتك '
              '***${_accounts[i % _accounts.length][2]} لدى ${_merchants[i % _merchants.length]} '
              'بتاريخ ${(1 + i % 28).toString().padLeft(2, '0')}/${(1 + i % 12).toString().padLeft(2, '0')}/2026 '
              'الساعة ${(i % 24).toString().padLeft(2, '0')}:${(i % 60).toString().padLeft(2, '0')} '
              'رقم العملية $i.',
        ],
    ];

String _stats(List<int> micros) {
  if (micros.isEmpty) return 'n=0';
  final sorted = List<int>.from(micros)..sort();
  int at(double p) => sorted[(sorted.length * p).floor().clamp(0, sorted.length - 1)];
  final total = sorted.fold<int>(0, (int a, int b) => a + b);
  return 'n=${sorted.length} total=${(total / 1000).toStringAsFixed(0)}ms '
      'avg=${(total / sorted.length / 1000).toStringAsFixed(2)}ms '
      'median=${(at(0.5) / 1000).toStringAsFixed(2)}ms '
      'p95=${(at(0.95) / 1000).toStringAsFixed(2)}ms '
      'max=${(sorted.last / 1000).toStringAsFixed(2)}ms';
}

Future<Map<String, Object?>> _check(Database db) async {
  final rows = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM transactions')) ?? 0;
  final attached = Sqflite.firstIntValue(await db.rawQuery(
        'SELECT COUNT(*) FROM transactions WHERE account_id IS NOT NULL',
      )) ??
      0;
  final sum = (await db.rawQuery('SELECT SUM(amount) AS s FROM transactions')).first['s'] as num?;
  return <String, Object?>{'rows': rows, 'attached': attached, 'sum': sum ?? 0};
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('1000 at once, then 200 one by one', () async {
    final db = app.DatabaseService.instance;
    final database = await db.database;
    await db.clearAllForTesting();
    for (final List<String> a in _accounts) {
      await db.addAccount(
        bankName: a[0],
        accountType: a[1],
        last4: a[2],
        initialBalance: double.parse(a[3]),
      );
    }

    // --- Run A: the app's own path, 1000 messages in one loop.
    final batch = _messages(1000);
    final watch = Stopwatch()..start();
    var saved = 0;
    for (final List<String> m in batch) {
      if (await db.processIncomingSms(m[0], m[1])) saved++;
    }
    final batchMs = watch.elapsedMilliseconds;
    final afterBatch = await _check(database);
    debugPrint('LOAD_1000_HIS saved=$saved/${batch.length} ms=$batchMs '
        'avg=${(batchMs / batch.length).toStringAsFixed(2)}ms '
        'rows=${afterBatch['rows']} attached=${afterBatch['attached']} sum=${afterBatch['sum']}');
    expect(afterBatch['rows'], 1000);

    // --- Run B: 200 messages arriving one at a time, each read back like a
    // screen refresh would, on top of the 1000 already there.
    final sequential = _messages(200, startAt: 1000);
    final perMessage = <int>[];
    final readBack = <int>[];
    for (final List<String> m in sequential) {
      final one = Stopwatch()..start();
      await db.processIncomingSms(m[0], m[1]);
      perMessage.add(one.elapsedMicroseconds);
      final read = Stopwatch()..start();
      await db.getTransactions();
      readBack.add(read.elapsedMicroseconds);
    }
    debugPrint('LOAD_200_SEQ ${_stats(perMessage)}');
    debugPrint('LOAD_200_READBACK ${_stats(readBack)}');
    final afterSequential = await _check(database);
    debugPrint('LOAD_AFTER rows=${afterSequential['rows']} attached=${afterSequential['attached']}');
    expect(afterSequential['rows'], 1200);

    // --- Run C: the same 1200 through the booking layer, one batch, with the
    // accounts matched.
    await db.clearAllForTesting();
    for (final List<String> a in _accounts) {
      await db.addAccount(
        bankName: a[0],
        accountType: a[1],
        last4: a[2],
        initialBalance: double.parse(a[3]),
      );
    }
    // The account id handed to the booking layer is the database id, so a
    // matched wallet lands on a real row instead of a null account.
    final rowsByLast4 = <String, int>{
      for (final Map<String, Object?> row in await db.getAccounts())
        row['last4']! as String: row['id']! as int,
    };
    final wallet = <WalletAccount>[
      for (final List<String> a in _accounts)
        WalletAccount(
          id: '${rowsByLast4[a[2]]}',
          bankCode: a[0].toUpperCase(),
          // The app stores a last4 for wallets too ('0101', '0006'), and the
          // messages carry it, so it is the strongest key here.
          last4: a[2],
          kind: a[1] == 'wallet'
              ? (a[0].toLowerCase().contains('vodafone') ? 'vodafone' : 'instapay')
              : 'card',
        ),
    ];
    final booking = _messages(1000);
    final bookWatch = Stopwatch()..start();
    var booked = 0;
    var needsReview = 0;
    final insert = database.batch();
    for (final List<String> m in booking) {
      final b = SmsBooking.read(m[0], m[1], wallet);
      if (b == null) continue;
      booked++;
      if (b.needsReview) needsReview++;
      insert.insert('transactions', <String, Object?>{
        'account_id': b.account.matched ? int.tryParse(b.account.accountId!) : null,
        'title': b.parsed.merchant,
        'type': b.direction.direction.name,
        'amount': b.parsed.amount,
        'category': b.parsed.category,
        'raw_sms': m[1],
        'created_at': '2026-12-10T18:00:00',
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await insert.commit();
    final bookMs = bookWatch.elapsedMilliseconds;
    final afterBooking = await _check(database);
    debugPrint('LOAD_1200_BOOKING booked=$booked needs_review=$needsReview ms=$bookMs '
        'rows=${afterBooking['rows']} attached=${afterBooking['attached']} sum=${afterBooking['sum']}');
    expect(booked, 1000);
    expect(afterBooking['rows'], 1000);
    expect(afterBooking['attached'], 1000, reason: 'every booked message must land on an account');
    expect(afterBooking['sum'], afterBatch['sum'],
        reason: 'same 1000 messages: the two paths must agree on the total');
  }, timeout: const Timeout(Duration(minutes: 4)));
}
