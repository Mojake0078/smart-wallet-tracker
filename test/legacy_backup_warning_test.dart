// ثغرة البيانات: الصيغة القديمة مش بتحمل حقول التصنيف والمطابقة، والاستعادة
// كانت بتقول «تمت» من غير تحذير. الاختبارات دي بتثبت إن التحذير بيطلع على
// الصيغة اللي فعلًا ناقصة، ومابيطلعش على النسخة الحديثة ولا على صيغة فيها
// الحقول (حتى لو قيمتها null)، وإن السلوك بعد التأكيد زي ما كان.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/legacy_backup_warning.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

String _legacyJson({required bool withFields, int rows = 2}) {
  final List<Map<String, Object?>> txs = <Map<String, Object?>>[
    for (int i = 0; i < rows; i++)
      <String, Object?>{
        'id': i + 1,
        'account_id': 1,
        'title': 'حركة $i',
        'type': 'debit',
        'amount': 100.0 + i,
        'category': 'طعام',
        'raw_sms': 'رسالة $i',
        'source_sender': 'CIB',
        'received_at': '2026-12-01T10:00:00.000',
        'dedupe_key': 'legacy-$i',
        'created_at': '2026-12-01T10:00:00.000',
        'manual_account_choice': 0,
        'sync_balance_excluded': 0,
        if (withFields) 'category_rule': null,
        if (withFields) 'account_tail': null,
        if (withFields) 'counterparty': null,
        if (withFields) 'reference': null,
        if (withFields) 'keyword_word': null,
      },
  ];
  return json.encode(<String, Object?>{
    'app': 'SmartBankTrackerEgypt',
    'version': '1.0.0',
    'exported_at': '2026-12-01T10:00:00.000',
    'accounts': <Map<String, Object?>>[
      <String, Object?>{
        'id': 1,
        'bank_name': 'CIB',
        'account_type': 'bank_account',
        'last4': '1234',
        'balance': 1000.0,
      },
    ],
    'transactions': txs,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('الصيغة القديمة من غير الحقول: التحذير بيطلع بكل الحقول الناقصة', () {
    final LegacyBackupScan scan = scanLegacyBackupJson(_legacyJson(withFields: false));
    expect(scan.needsWarning, isTrue);
    expect(scan.transactionCount, 2);
    expect(scan.missingFields, legacyTransactionFields);
  });

  test('صيغة فيها الحقول (ولو قيمتها null) مابتستاهلش تحذير', () {
    final LegacyBackupScan scan = scanLegacyBackupJson(_legacyJson(withFields: true));
    expect(scan.needsWarning, isFalse);
    expect(scan.missingFields, isEmpty);
  });

  test('النسخة الحديثة (backup_format) مابتتحسبش صيغة قديمة', () {
    final String modern = json.encode(<String, Object?>{
      'backup_format': 'wallet-snapshot',
      'tables': <String, Object?>{},
    });
    expect(scanLegacyBackupJson(modern).needsWarning, isFalse);
  });

  test('ملف مش JSON مابيرميش ومالوش تحذير', () {
    expect(scanLegacyBackupJson('not json').needsWarning, isFalse);
    expect(scanLegacyBackupJson('[]').needsWarning, isFalse);
  });

  testWidgets('الحوار بيسمّي الحقول الناقصة وبيطلب تأكيد', (WidgetTester tester) async {
    final LegacyBackupScan scan = scanLegacyBackupJson(_legacyJson(withFields: false));
    bool? answer;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                answer = await showDialog<bool>(
                  context: context,
                  builder: (BuildContext ctx) => LegacyBackupWarningDialog(scan: scan),
                );
              },
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    expect(find.byKey(LegacyBackupWarningDialog.bodyKey), findsOneWidget);
    expect(find.textContaining('2 حركة'), findsOneWidget);
    for (final String field in legacyTransactionFields) {
      expect(find.text('• $field'), findsOneWidget, reason: 'الحقل $field لازم يبان');
    }

    await tester.tap(find.byKey(LegacyBackupWarningDialog.cancelKey));
    await tester.pumpAndSettle();
    expect(answer, isFalse, reason: 'الإلغاء مش بيكمّل');
  });

  testWidgets('التأكيد بيرجّع true عشان الاستعادة تكمّل زي ما كانت',
      (WidgetTester tester) async {
    final LegacyBackupScan scan = scanLegacyBackupJson(_legacyJson(withFields: false));
    bool? answer;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                answer = await showDialog<bool>(
                  context: context,
                  builder: (BuildContext ctx) => LegacyBackupWarningDialog(scan: scan),
                );
              },
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LegacyBackupWarningDialog.proceedKey));
    await tester.pumpAndSettle();
    expect(answer, isTrue);
  });

  test('لو المستخدم كمّل، الاستعادة نفسها مابتتغيرش', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    final int restored = await db.restoreBackupJson(_legacyJson(withFields: false));
    expect(restored, 2, reason: 'الصيغة القديمة لسه بترجع صفوفها');
    final List<Map<String, dynamic>> txs = await db.getTransactions();
    expect(txs.length, 2);
    // الحقول الناقصة بتترجع فاضية — ده اللي التحذير بيقوله للمستخدم.
    expect(txs.first['category_rule'], isNull);
    expect(txs.first['reference'], isNull);
  });
}
