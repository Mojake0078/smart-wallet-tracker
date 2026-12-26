// Item 8: the 500-message realistic set, loaded through the app's own import
// path (DatabaseService.importSms -> EgyptSmsParser -> account match), on an
// empty database, and the outcome counted per message.
//
// Not an assertion suite: it prints and writes the report. The point is what
// breaks, not that something passes.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

/// آخر تقرير طلع من العينة، عشان اختبار الأرقام يقراه من غير ما يعيد الكود.
Map<String, dynamic>? lastReport;

Future<void> runFixture() async {
  final Map<String, dynamic> fixture = json.decode(
    File('test/fixtures/benchmark_500_messages.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final List<dynamic> messages = fixture['messages'] as List<dynamic>;
  final Map<String, dynamic> accounts =
      fixture['accounts'] as Map<String, dynamic>;

  final app.DatabaseService db = await app.DatabaseService.openForTesting();
  try {
    final Map<String, int> ids = <String, int>{};
    final Set<String> made = <String>{};
    for (final MapEntry<String, dynamic> e in accounts.entries) {
      final Map<String, dynamic> a = e.value as Map<String, dynamic>;
      final String bank = a['bank'] as String;
      final String key = '$bank|${a['tail']}';
      if (made.contains(key)) continue;
      made.add(key);
      await db.addAccount(
        bankName: bank,
        accountType: a['type'] as String,
        last4: a['tail'] as String,
        initialBalance: 40000,
        creditLimit: a['type'] == 'credit_card' ? 50000 : null,
      );
    }
    for (final Map<String, dynamic> row in await db.getAccounts()) {
      ids['${row['bank_name']}|${row['last4']}'] = row['id'] as int;
    }

    final List<Map<String, dynamic>> findings = <Map<String, dynamic>>[];
    final List<InboxSms> rejected = <InboxSms>[];
    int saved = 0, dup = 0, rejectedCount = 0;
    int unexpectedReject = 0, linkedBankNoAccount = 0, foreignNoAccount = 0;
    int unlinkedButBankLinked = 0;
    int linkedWithAccount = 0;
    int typeWrong = 0, amountWrong = 0, tailWrong = 0, bookedNonMoney = 0;
    // توزيع الرسايل اللي اتسجلت على شهور تاريخ الرسالة نفسها (`received_at`)،
    // وهو نفس التاريخ اللي مقارنة الشهور في التحليلات بتقراه.
    final Map<String, int> savedByMonth = <String, int>{};
    final Map<String, int> byKind = <String, int>{};
    final Map<String, Map<String, int>> byKindOutcome =
        <String, Map<String, int>>{};

    for (final dynamic raw in messages) {
      final Map<String, dynamic> m = raw as Map<String, dynamic>;
      final String sender = m['sender'] as String;
      final String body = m['body'] as String;
      final Map<String, dynamic> exp = m['expect'] as Map<String, dynamic>;
      final String kind = exp['kind'] as String;
      final DateTime? at = DateTime.tryParse(m['received_at'] as String);
      byKind[kind] = (byKind[kind] ?? 0) + 1;
      byKindOutcome.putIfAbsent(kind, () => <String, int>{});
      void bump(String k) =>
          byKindOutcome[kind]![k] = (byKindOutcome[kind]![k] ?? 0) + 1;

      final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
        sender,
        body,
      );
      final InboxImportOutcome outcome = await db.importSms(
        sender,
        body,
        receivedAt: at,
      );
      m['_outcome'] = outcome.name;
      final Map<String, dynamic> finding = <String, dynamic>{
        'id': m['id'],
        'sender': sender,
        'kind': kind,
        'body': body,
        'outcome': outcome.name,
      };
      if (outcome == InboxImportOutcome.saved) {
        saved++;
        bump('saved');
        final String monthKey = at == null
            ? 'unknown'
            : '${at.year}-${at.month.toString().padLeft(2, '0')}';
        savedByMonth[monthKey] = (savedByMonth[monthKey] ?? 0) + 1;
      } else if (outcome == InboxImportOutcome.duplicate) {
        dup++;
        bump('duplicate');
      } else {
        rejectedCount++;
        bump('rejected');
        rejected.add(
          InboxSms(
            sender: sender,
            body: body,
            receivedAt: m['received_at'] as String,
            parts: 1,
            source: 'benchmark',
          ),
        );
        if (exp['parse'] == true) {
          unexpectedReject++;
          finding['defect'] = 'rejected a money message';
        }
      }
      if (parsed != null) {
        finding['parsed'] = <String, dynamic>{
          'type': parsed.type,
          'amount': parsed.amount,
          'last4': parsed.last4Digits,
          'merchant': parsed.merchant,
        };
        if (exp['type'] != null && parsed.type != exp['type']) {
          typeWrong++;
          finding['defect'] =
              '${finding['defect'] ?? ''} type ${parsed.type} != ${exp['type']}';
        }
        final num? want = exp['amount'] as num?;
        if (want != null && (parsed.amount - want.toDouble()).abs() > 0.01) {
          amountWrong++;
          finding['defect'] =
              '${finding['defect'] ?? ''} amount ${parsed.amount} != $want';
        }
        final String? wantTail = exp['tail'] as String?;
        if (wantTail != null && parsed.last4Digits != wantTail) {
          tailWrong++;
          finding['defect'] =
              '${finding['defect'] ?? ''} tail ${parsed.last4Digits} != $wantTail';
        }
      }
      if (outcome == InboxImportOutcome.saved && exp['parse'] == false) {
        bookedNonMoney++;
        finding['defect'] =
            '${finding['defect'] ?? ''} booked a message that is not a transaction';
      }
      if (outcome == InboxImportOutcome.saved) {
        final List<Map<String, dynamic>> rows = await db.getTransactions();
        final Map<String, dynamic> row = rows.first;
        finding['account_id'] = row['account_id'];
        finding['stored_type'] = row['type'];
        finding['stored_amount'] = row['amount'];
        finding['title'] = row['title'];
        finding['category'] = row['category'];
        if (row['account_id'] == null) {
          if (exp['account_key'] != null) {
            linkedBankNoAccount++;
            finding['defect'] =
                '${finding['defect'] ?? ''} no account though the bank is linked';
            bump('no_account_linked_bank');
          } else if (bankEntryFor(sender) != null &&
              ids.keys.any(
                (String k) =>
                    bankEntryFor(k.split('|').first)?.number ==
                    bankEntryFor(sender)?.number,
              )) {
            unlinkedButBankLinked++;
            finding['defect'] =
                '${finding['defect'] ?? ''} unlinked although that bank is on the app';
            bump('unlinked_bank_linked');
          } else {
            foreignNoAccount++;
            bump('no_account_foreign_bank');
          }
        } else {
          linkedWithAccount++;
          bump('linked');
          final String? wantKey = exp['account_key'] as String?;
          if (wantKey != null && ids[wantKey] != row['account_id']) {
            finding['defect'] =
                '${finding['defect'] ?? ''} landed on the wrong account';
          }
        }
      }
      if (finding.containsKey('defect')) findings.add(finding);
    }

    // What the accounts look like afterwards, against the money the fixture
    // actually moved. Credit cards are skipped: their balance follows the
    // available-limit clause, not a running sum.
    final Map<String, double> expectedDelta = <String, double>{};
    for (final dynamic raw in messages) {
      final Map<String, dynamic> m = raw as Map<String, dynamic>;
      final Map<String, dynamic> exp = m['expect'] as Map<String, dynamic>;
      final String? key = exp['account_key'] as String?;
      if (key == null || exp['parse'] != true || exp['type'] == null) continue;
      final num a = exp['amount'] as num;
      final double d = exp['type'] == 'credit' ? a.toDouble() : -a.toDouble();
      expectedDelta[key] = (expectedDelta[key] ?? 0) + d;
    }
    final List<Map<String, dynamic>> balanceReport = <Map<String, dynamic>>[];
    for (final Map<String, dynamic> row in await db.getAccounts()) {
      if (row['account_type'] == 'credit_card') continue;
      final String key = '${row['bank_name']}|${row['last4']}';
      final double want = 40000 + (expectedDelta[key] ?? 0);
      final double got = (row['balance'] as num).toDouble();
      balanceReport.add(<String, dynamic>{
        'account': key,
        'expected': double.parse(want.toStringAsFixed(2)),
        'stored': double.parse(got.toStringAsFixed(2)),
        'off_by': double.parse((got - want).toStringAsFixed(2)),
      });
    }
    final Map<String, int> reviewByKind = <String, int>{};
    for (final dynamic raw in messages) {
      final Map<String, dynamic> m = raw as Map<String, dynamic>;
      if (m['_outcome'] == 'rejected') {
        final String k =
            (m['expect'] as Map<String, dynamic>)['kind'] as String;
        reviewByKind[k] = (reviewByKind[k] ?? 0) + 1;
      }
    }
    final int queuedForReview = await db.quarantineRejectedMessages(rejected);
    final int pendingReview = await db.pendingReviewCount();
    final List<Map<String, dynamic>> all = await db.getTransactions();
    final List<Map<String, dynamic>> samples = <Map<String, dynamic>>[];
    final Set<String> seenKinds = <String>{};
    for (final Map<String, dynamic> row in all) {
      final String k = '${row['type']}|${row['title']}';
      if (seenKinds.contains(k)) continue;
      seenKinds.add(k);
      samples.add(<String, dynamic>{
        'type': row['type'],
        'amount': row['amount'],
        'title': row['title'],
        'category': row['category'],
        'raw': (row['raw_sms'] as String).length > 90
            ? (row['raw_sms'] as String).substring(0, 90)
            : row['raw_sms'],
      });
      if (samples.length >= 40) break;
    }
    final Map<String, dynamic> report = <String, dynamic>{
      'total': messages.length,
      'saved': saved,
      'duplicates': dup,
      'rejected': rejectedCount,
      'unexpected_reject_money_message': unexpectedReject,
      'stored_rows': all.length,
      'linked_to_account': linkedWithAccount,
      'no_account_bank_is_linked': linkedBankNoAccount,
      'no_account_bank_not_linked': foreignNoAccount,
      'unlinked_although_bank_linked': unlinkedButBankLinked,
      'type_wrong': typeWrong,
      'amount_wrong': amountWrong,
      'tail_wrong': tailWrong,
      'booked_non_transaction': bookedNonMoney,
      'balances': balanceReport,
      'review_queue_composition': reviewByKind,
      'review_queue_added': queuedForReview,
      'review_queue_pending': pendingReview,
      'saved_by_month': savedByMonth,
      'by_kind': byKind,
      'by_kind_outcome': byKindOutcome,
      'samples': samples,
      'findings': findings,
    };
    // صفوف قايمة المراجعة نفسها، مش عدد محسوب: بنشوف الرسايل اللي دخلت
    // فعلاً عشان النص المكتوب يبقى قابل للفحص.
    final rawDb = await db.database;
    // Raw SQLite assertions, no tolerance or floating-point reconstruction.
    expect(
      (await rawDb.rawQuery(
        'SELECT COUNT(*) AS rows, SUM(amount) AS piastres FROM transactions',
      )).single,
      {'rows': 457, 'piastres': 81432971},
    );
    expect(
      (await rawDb.rawQuery(
        'SELECT COUNT(*) AS rows, SUM(balance) AS piastres FROM accounts',
      )).single,
      {'rows': 7, 'piastres': 14926878},
    );
    expect(
      (await rawDb.query(
        'accounts',
        columns: ['balance'],
        orderBy: 'id',
      )).map((row) => row['balance']).toList(),
      [6395986, 2130402, 910418, -241618, 2974248, -1215237, 3972679],
    );

    final List<Map<String, Object?>> queueRows = await rawDb.rawQuery(
      "SELECT message_key, sender, substr(body, 1, 70) AS body "
      "FROM sms_review_queue WHERE status = 'pending' ORDER BY id",
    );
    final Map<String, String> kindByBody = <String, String>{
      for (final dynamic raw in messages)
        (raw as Map<String, dynamic>)['body'] as String:
            (raw['expect'] as Map<String, dynamic>)['kind'] as String,
    };
    report['review_queue_rows'] = <Map<String, Object?>>[
      for (final Map<String, Object?> row in queueRows)
        <String, Object?>{
          'message_key': row['message_key'],
          'sender': row['sender'],
          'kind': kindByBody[row['body']] ?? '?',
          'body': row['body'],
        },
    ];
    final List<Map<String, Object?>> ignoredRows = await db.database.then(
      (Database raw) => raw.rawQuery(
        "SELECT message_key, sender, status, substr(body, 1, 70) AS body "
        "FROM sms_review_queue WHERE status = 'ignored' ORDER BY id",
      ),
    );
    report['review_queue_ignored_rows'] = <Map<String, Object?>>[
      for (final Map<String, Object?> row in ignoredRows)
        <String, Object?>{
          'message_key': row['message_key'],
          'sender': row['sender'],
          'status': row['status'],
          'kind': kindByBody[row['body']] ?? '?',
          'body': row['body'],
        },
    ];
    report['review_queue_ignored_marketing'] = <Map<String, Object?>>[
      for (final Map<String, Object?> row in ignoredRows)
        if ('${row['body']}'.toLowerCase().contains('cashback')) row,
    ].length;
    lastReport = report;
    Directory('build').createSync(recursive: true);
    File('build/bench500_report.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert(report));
    final List<Map<String, Object?>> balances = await db.getAccounts();
    // ignore: avoid_print
    print(
      'BALANCES ${json.encode(<String, dynamic>{for (final Map<String, Object?> a in balances) '${a['bank_name']}|${a['last4']}': (a['balance'] as num).toDouble()})}',
    );
    // ignore: avoid_print
    print('QUEUE ${json.encode(report['review_queue_rows'])}');
    // ignore: avoid_print
    print(
      'BENCH500 ${json.encode(<String, dynamic>{'total': report['total'], 'saved': saved, 'rejected': rejectedCount, 'unexpected_reject_money_message': unexpectedReject, 'linked_to_account': linkedWithAccount, 'no_account_bank_is_linked': linkedBankNoAccount, 'no_account_bank_not_linked': foreignNoAccount, 'unlinked_although_bank_linked': unlinkedButBankLinked, 'type_wrong': typeWrong, 'amount_wrong': amountWrong, 'tail_wrong': tailWrong, 'booked_non_transaction': bookedNonMoney, 'review_queue_pending': pendingReview, 'saved_by_month': savedByMonth, 'by_kind_outcome': byKindOutcome})}',
    );
  } finally {
    await db.closeForTesting();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('500 realistic messages through the real import path', () async {
    await runFixture();
    expect(lastReport, isNotNull);
  }, timeout: const Timeout(Duration(minutes: 10)));

  // الأرقام اللي سجل التغييرات بيقولها لازم تطلع من العينة نفسها في أي رن.
  // لو الكود اتغيّر والأرقام اتحركت، الاختبار ده بيوقع — والنص بيتصلّح
  // بعدها، مش العكس.
  test('the numbers the changelog quotes come out of the fixture', () async {
    await runFixture();
    final Map<String, dynamic> report = lastReport!;

    expect(report['total'], 500, reason: 'العينة ٥٠٠ رسالة');
    expect(report['saved'], 442, reason: '٤٤٢ اتسجلت');
    expect(report['rejected'], 58, reason: '٥٨ اترمت');
    // القاعدة الجديدة (الإعلان مش معاملة): الإعلانات اللي كانت بتوصل قايمة
    // المراجعة بقت بتتحفظ «متجاهلة»، فالمستني للمراجعة بقى صفر. الأرقام
    // المنشورة (٤٤٢ اتسجلت / ٥٨ اترمت) ماتغيّرتش — اللي اتحرك هو مكان
    // الإعلانات، مش عددها.
    expect(
      report['review_queue_pending'],
      0,
      reason: 'ولا إعلان بيستني مراجعة',
    );
    expect(
      report['review_queue_ignored_marketing'],
      3,
      reason: '٣ إعلانات كاش باك اتحفظوا «متجاهلين» مش مستنيين',
    );
    expect(report['review_queue_composition'], <String, int>{
      'otp': 34,
      'declined': 12,
      'marketing': 9,
      'balance_only': 3,
    }, reason: '٣٤ كود تحقق، ١٢ مرفوضة، ٩ إعلانات، ٣ رصيد');

    // جدول الشهور: بيتحفظ هنا كمرجع للسلوك الحالي، ومش مستخدم في نص
    // المستخدم لسه.
    // الإعلانات التلاتة محفوظة في القاعدة بحالة «متجاهلة»: نسخة موجودة، ومش
    // شغل مستني على المستخدم. ولسه مش إشعارات رصيد.
    final List<Map<String, Object?>> ignored =
        (report['review_queue_ignored_rows'] as List<dynamic>)
            .cast<Map<String, Object?>>();
    expect(
      ignored.length,
      report['rejected'],
      reason: 'كل رسالة اترمت ليها نسخة «متجاهلة»: ٥٨',
    );
    final List<Map<String, Object?>> cashback = <Map<String, Object?>>[
      for (final Map<String, Object?> row in ignored)
        if ('${row['body']}'.toLowerCase().contains('cashback')) row,
    ];
    expect(cashback.length, 3, reason: '٣ إعلانات كاش باك بينهم');
    for (final Map<String, Object?> row in cashback) {
      expect(
        '${row['body']}'.toLowerCase(),
        contains('cashback'),
        reason: 'التلاتة إعلانات كاش باك',
      );
      expect(
        '${row['body']}',
        isNot(contains('رصيد')),
        reason: 'ولا واحد منهم إشعار رصيد',
      );
    }

    final Map<String, int> months =
        (report['saved_by_month'] as Map<String, dynamic>).map(
          (String k, dynamic v) => MapEntry<String, int>(k, v as int),
        );
    expect(months, <String, int>{
      '2026-07': 46,
      '2026-08': 104,
      '2026-09': 72,
      '2026-10': 94,
      '2026-11': 94,
      '2026-12': 32,
    }, reason: 'توزيع الـ٤٤٢ رسالة اللي اتسجلت على شهور تاريخ الرسالة');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
