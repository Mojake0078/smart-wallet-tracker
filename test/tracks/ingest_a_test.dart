// اختبارات المسار: لصق رسالة (بند ٤)، استيراد كشف (بند ٥)، طابور أوفلاين
// (بند ١١)، والآلة الحاسبة (بند ٥٩).
//
// القاعدة اللي بيتأكدوا منها: مفيش رقم بيتعرض من غير ما التطبيق يعرف مصدره —
// وكل سطر ما اتقراش بيطلع بسبب عربي مكتوب، مش صفر.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' show DatabaseService;
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/amount_calculator.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/ledger_writer.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/offline_queue.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/pasted_message.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/statement_csv.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';

/// دفتر مزيّف: بيسجّل اللي اتبعتله ويرجّع نتيجة على المزاج.
class _FakeLedger implements OraLedger {
  final List<LedgerEntry> written = <LedgerEntry>[];
  LedgerResult? result;
  bool throws = false;

  @override
  Future<LedgerResult> write(LedgerEntry entry) async {
    if (throws) throw StateError('القاعدة وقعت');
    written.add(entry);
    return result ?? LedgerResult(transactionId: written.length);
  }
}

const String kCibCardMessage =
    'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.';

const String kSalaryMessage =
    'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 09:15 (تحويل راتب). رصيدك الحالي هو 33,450.00 جم.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  group('بند ٥٩: آلة حاسبة في خانة المبلغ', () {
    test('جمع بالأرقام العربية', () {
      final AmountExpression result = readAmountExpression('١٢٠+٣٥');
      expect(result.ok, isTrue);
      expect(result.value, 155);
      expect(result.isExpression, isTrue);
    });

    test('جمع بالأرقام اللاتينية', () {
      expect(readAmountExpression('120+35').value, 155);
    });

    test('ضرب', () {
      expect(readAmountExpression('1200*0.14').value, 168);
    });

    test('طرح وقسمة وأقواس', () {
      expect(readAmountExpression('(500-80)/2').value, 210);
      expect(readAmountExpression('100-25-25').value, 50);
    });

    test('فاصلة الآلاف بتتشال قبل الحساب', () {
      expect(readAmountExpression('1,240.50-240.50').value, 1000);
    });

    test('علامة الضرب العربية بتتقري', () {
      expect(readAmountExpression('٢٥٠ × ٢').value, 500);
    });

    test('الرقم العادي مش تعبير', () {
      final AmountExpression result = readAmountExpression('250');
      expect(result.value, 250);
      expect(result.isExpression, isFalse);
    });

    test('تعبير ناقص بيقول السبب', () {
      final AmountExpression result = readAmountExpression('120+');
      expect(result.ok, isFalse);
      expect(result.reason, kAmountIncompleteReason);
    });

    test('القسمة على صفر بتقول السبب', () {
      expect(readAmountExpression('10/0').reason, kAmountDivideByZeroReason);
    });

    test('حرف مش رقم ولا علامة بيقول السبب', () {
      final AmountExpression result = readAmountExpression('120+abc');
      expect(result.ok, isFalse);
      expect(result.reason, contains('abc'));
    });

    test('قوس مفتوح من غير قفل', () {
      expect(readAmountExpression('(120').reason, kAmountOpenParenReason);
    });

    test('قوس مقفول من غير فتح', () {
      expect(readAmountExpression('120)').reason, kAmountCloseParenReason);
    });

    test('خانة فاضية بتقول اكتب المبلغ', () {
      expect(readAmountExpression('   ').reason, kAmountEmptyReason);
    });

    test('الناتج بيتكتب تاني في الخانة من غير أصفار زيادة', () {
      expect(plainAmountText(155), '155');
      expect(plainAmountText(1240.5), '1240.50');
    });
  });

  group('بند ٤: لصق رسالة بنك وتحويلها لمعاملة', () {
    test('رسالة كارت إنجليزي: مبلغ ونوع وجهة وآخر أربع', () {
      final PastedReading reading = readPastedBankMessage(kCibCardMessage);
      expect(reading.ok, isTrue);
      expect(reading.amount, 1240.50);
      expect(reading.type, 'debit');
      expect(reading.title, 'CARREFOUR EGYPT');
      expect(reading.categoryId, 'food');
      expect(reading.accountTail, '6520');
      expect(reading.balance, 48759.50);
      expect(reading.rawText, kCibCardMessage);
    });

    test('رسالة راتب عربية: دخل مش مصروف', () {
      final PastedReading reading = readPastedBankMessage(kSalaryMessage);
      expect(reading.ok, isTrue);
      expect(reading.type, 'credit');
      expect(reading.categoryId, 'income');
      expect(reading.accountTail, '4512');
    });

    test('رسالة تحقق مالهاش حركة وليها سبب مكتوب', () {
      final PastedReading reading = readPastedBankMessage(
        'رمز التحقق الخاص بك هو 482913. لا تشارك الرمز مع أي شخص.',
      );
      expect(reading.ok, isFalse);
      expect(reading.reason, kPastedNoMovementReason);
    });

    test('عملية مرفوضة مالهاش حركة وليها سبب مكتوب', () {
      final PastedReading reading = readPastedBankMessage(
        'تم رفض عملية شراء بمبلغ 300.00 جم على بطاقتك ***1234 لدى NOON.',
      );
      expect(reading.ok, isFalse);
      expect(reading.reason, kPastedNoMovementReason);
    });

    test('رسالة من غير رقم حساب بتقول كده بدل ما تخمّن', () {
      final PastedReading reading = readPastedBankMessage(
        'عزيزنا العميل، تم سداد فاتورة الكهرباء بمبلغ 320.50 جم من حسابك المنتهي بـ 8821.',
      );
      expect(reading.ok, isTrue);
      expect(reading.accountTail, isNull);
      expect(
        reading.notes.any((String note) => note.contains('مفيهاش رقم حساب')),
        isTrue,
      );
    });

    test('نص فاضي بيقول الصق الرسالة', () {
      expect(readPastedBankMessage('   ').reason, 'الصق نص الرسالة الأول');
    });

    test('الرسالة بتفضل محفوظة مع القراية', () {
      final PastedReading reading = readPastedBankMessage(kSalaryMessage);
      expect(reading.rawText, kSalaryMessage);
    });
  });

  group('بند ٥: استيراد كشف حساب', () {
    test('عناوين عربية وأرقام بإشارة', () {
      const String csv =
          'التاريخ,المبلغ,الوصف\n'
          '2026-12-01,-250.00,CARREFOUR EGYPT\n'
          '05/12/2026,1200,راتب شهر ديسمبر\n';
      final StatementReading reading = readStatementCsv(csv);
      expect(reading.lines.length, 2);
      expect(reading.readyCount, 2);
      expect(reading.lines.first.date, DateTime(2026, 12, 1));
      expect(reading.lines.first.amount, 250);
      expect(reading.lines.first.type, 'debit');
      expect(reading.lines.last.type, 'credit');
      expect(reading.readyTotal, 1450);
    });

    test('أرقام عربية في التاريخ والمبلغ', () {
      const String csv =
          'التاريخ;المبلغ;الوصف\n'
          '٠٥/١٢/٢٠٢٦;١٢٠٠٫٥٠;سوبر ماركت\n';
      final StatementReading reading = readStatementCsv(csv);
      expect(reading.readyCount, 1);
      expect(reading.lines.single.date, DateTime(2026, 12, 5));
      expect(reading.lines.single.amount, 1200.50);
    });

    test('عمودين مدين ودائن', () {
      const String csv =
          'Date,Debit,Credit,Description\n'
          '2026-12-02,300,,TALABAT\n'
          '2026-12-03,,5000,مرتب\n';
      final StatementReading reading = readStatementCsv(csv);
      expect(reading.readyCount, 2);
      expect(reading.lines.first.type, 'debit');
      expect(reading.lines.first.amount, 300);
      expect(reading.lines.last.type, 'credit');
      expect(reading.lines.last.amount, 5000);
    });

    test('ملف من غير عناوين', () {
      const String csv = '2026-12-04,-80.00,قهوة\n2026-12-05,-120.00,بنزين\n';
      final StatementReading reading = readStatementCsv(csv);
      expect(reading.readyCount, 2);
      expect(reading.lines.first.description, 'قهوة');
      expect(
        reading.notes.any((String note) => note.contains('مفيش سطر عناوين')),
        isTrue,
      );
    });

    test('سطر مش مفهوم بيطلع بسبب مكتوب مش صفر', () {
      const String csv =
          'التاريخ,المبلغ,الوصف\n'
          'مش تاريخ,250,حاجة\n'
          '2026-12-06,مش مبلغ,حاجة تانية\n'
          '2026-12-07,0,صفر\n';
      final StatementReading reading = readStatementCsv(csv);
      expect(reading.readyCount, 0);
      expect(reading.skippedCount, 3);
      expect(reading.lines[0].issue, kStatementNoDateReason);
      expect(reading.lines[1].issue, kStatementNoAmountReason);
      expect(reading.lines[2].issue, kStatementZeroAmountReason);
      expect(reading.lines[0].lineNumber, 2);
    });

    test('وصف فيه فاصلة بين علامات اقتباس', () {
      const String csv =
          'التاريخ,المبلغ,الوصف\n'
          '2026-12-08,-60.00,"CARREFOUR, MAADI"\n';
      final StatementReading reading = readStatementCsv(csv);
      expect(reading.lines.single.description, 'CARREFOUR, MAADI');
    });

    test('مبلغ بفاصلة آلاف من غير اقتباس', () {
      const String csv = 'التاريخ,المبلغ,الوصف\n2026-12-09,-1,240.50,إيجار\n';
      final StatementReading reading = readStatementCsv(csv);
      expect(reading.readyCount, 1);
      expect(reading.lines.single.amount, 1240.50);
    });

    test('اختيار «كل الأرقام مصاريف» بيقلب الاتجاه', () {
      const String csv = 'التاريخ,المبلغ,الوصف\n2026-12-10,250,CARREFOUR\n';
      final StatementReading auto = readStatementCsv(csv);
      expect(auto.lines.single.type, 'credit');
      final StatementReading expenses = readStatementCsv(
        csv,
        direction: 'debit',
      );
      expect(expenses.lines.single.type, 'debit');
    });

    test('ملف فاضي بيقول السبب', () {
      expect(readStatementCsv('').fileReason, kStatementEmptyReason);
    });
  });

  group('بند ١١: طابور أوفلاين بينمسح بعد ٧ أيام', () {
    late Directory dir;
    late DateTime clock;

    OfflineEntryQueue queue() =>
        OfflineEntryQueue(directory: () async => dir, now: () => clock);

    Map<String, Object?> draft(String title) => LedgerEntry(
      title: title,
      type: 'debit',
      amount: 250,
      categoryId: 'food',
      date: DateTime(2026, 12, 12, 12),
      dedupeKey: 'k-$title',
    ).toJson();

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('ora_ingest_a_');
      clock = DateTime(2026, 12, 17, 15);
    });

    tearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('الإدخال بيتحفظ على القرص وبيظهر في الطابور', () async {
      final OfflineEntryQueue q = queue();
      await q.add(draft('CARREFOUR'));
      expect((await q.pending()).length, 1);
      final File file = File('${dir.path}/${OfflineEntryQueue.fileName}');
      expect(file.existsSync(), isTrue);
      final Map<String, Object?> json =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      expect((json['entries'] as List<Object?>).length, 1);
    });

    test('بعد ٦ أيام لسه موجود وباقي يوم', () async {
      final OfflineEntryQueue q = queue();
      await q.add(draft('CARREFOUR'));
      clock = clock.add(const Duration(days: 6));
      final List<QueuedEntry> pending = await q.pending();
      expect(pending.length, 1);
      expect(pending.single.remainingDays(clock), 1);
    });

    test('بعد ٧ أيام بيتشال وبيترجع في قايمة اللي اتشال', () async {
      final OfflineEntryQueue q = queue();
      await q.add(draft('CARREFOUR'));
      clock = clock.add(const Duration(days: 7));
      final QueuePurge purge = await q.purgeExpired();
      expect(purge.removed.length, 1);
      expect(purge.kept, 0);
      expect(await q.pending(), isEmpty);
    });

    test('اللي اتزامن بيتشال من الطابور', () async {
      final OfflineEntryQueue q = queue();
      final QueuedEntry entry = await q.add(draft('CARREFOUR'));
      await q.remove(entry.id);
      expect(await q.pending(), isEmpty);
    });

    test('المزامنة بتسجل اللي في الطابور وتشيله', () async {
      final OfflineEntryQueue q = queue();
      await q.add(draft('CARREFOUR'));
      final _FakeLedger ledger = _FakeLedger();
      final QueueSyncReport report = await syncQueuedEntries(
        queue: q,
        ledger: ledger,
      );
      expect(report.saved, 1);
      expect(ledger.written.single.title, 'CARREFOUR');
      expect(await q.pending(), isEmpty);
    });

    test('لو التسجيل وقع الإدخال بيفضل في الطابور', () async {
      final OfflineEntryQueue q = queue();
      await q.add(draft('CARREFOUR'));
      final _FakeLedger ledger = _FakeLedger()..throws = true;
      final QueueSyncReport report = await syncQueuedEntries(
        queue: q,
        ledger: ledger,
      );
      expect(report.failed, 1);
      expect((await q.pending()).length, 1);
    });

    test('الحركة المتسجلة قبل كده بتتشال من الطابور كتكرار', () async {
      final OfflineEntryQueue q = queue();
      await q.add(draft('CARREFOUR'));
      final _FakeLedger ledger = _FakeLedger()
        ..result = const LedgerResult(
          duplicate: true,
          reason: kDuplicateMovementReason,
        );
      final QueueSyncReport report = await syncQueuedEntries(
        queue: q,
        ledger: ledger,
      );
      expect(report.duplicates, 1);
      expect(await q.pending(), isEmpty);
    });

    test('ملف الطابور لو اتخرب الشاشة ما تقعش', () async {
      File('${dir.path}/${OfflineEntryQueue.fileName}')
          .writeAsStringSync('{ ده مش JSON');
      expect(await queue().pending(), isEmpty);
    });
  });

  group('تسجيل الحركة في دفتر التطبيق', () {
    setUp(() async {
      await DatabaseService.instance.clearAllForTesting();
    });

    test('الحركة بتتكتب والرصيد بيتحرك معاها', () async {
      await DatabaseService.instance.addAccount(
        bankName: 'CIB',
        accountType: 'bank_current',
        last4: '4456',
        initialBalance: 1000,
      );
      final List<Map<String, dynamic>> accounts = await DatabaseService.instance
          .getAccounts();
      final int accountId = accounts.single['id'] as int;

      final LedgerResult result = await const DatabaseLedger().write(
        LedgerEntry(
          title: 'CARREFOUR',
          type: 'debit',
          amount: 250,
          categoryId: 'food',
          date: DateTime(2026, 12, 12, 12, 30),
          accountId: accountId,
          rawText: 'رسالة',
          sourceLabel: 'paste',
          dedupeKey: 'ora-ingest-a|test|1',
        ),
      );
      expect(result.saved, isTrue);

      final List<Map<String, dynamic>> rows = await DatabaseService.instance
          .getTransactions();
      expect(rows.length, 1);
      expect(rows.single['title'], 'CARREFOUR');
      expect(rows.single['category'], 'food');
      expect(rows.single['type'], 'debit');
      expect(rows.single['account_id'], accountId);

      final Map<String, dynamic> account =
          (await DatabaseService.instance.getAccounts()).single;
      expect((account['balance'] as num).toDouble(), 750);
    });

    test('نفس الحركة ما بتتسجلش مرتين', () async {
      final LedgerEntry entry = LedgerEntry(
        title: 'CARREFOUR',
        type: 'debit',
        amount: 250,
        categoryId: 'food',
        date: DateTime(2026, 12, 12, 12),
        dedupeKey: 'ora-ingest-a|test|dup',
      );
      final LedgerResult first = await const DatabaseLedger().write(entry);
      final LedgerResult second = await const DatabaseLedger().write(entry);
      expect(first.saved, isTrue);
      expect(second.duplicate, isTrue);
      expect((await DatabaseService.instance.getTransactions()).length, 1);
    });
  });
}
