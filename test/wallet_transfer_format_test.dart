// رسالة تحويل محفظة (فودافون كاش) ورسالة رصيد المحفظة. الرقم اللي في الرسالة
// هو المستلم مش حسابه، فالذيل بيتبني من رقمه هو وبيتعرض، ومابيتطابقش بيه
// حساب. والرصيد اللي المحفظة بتقوله بيتحسب على حسابه هو.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/operation_label.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String _transfer =
    'تم تحويل مبلغ 500 جنيه لرقم 01012345678 بنجاح. مصاريف الخدمة 1 جنيه.';
const String _balance = 'رصيدك الحالي في فودافون كاش هو 1,499 جنيه.';
const String _both =
    'تم تحويل مبلغ 500 جنيه لرقم 01012345678 بنجاح. مصاريف الخدمة 1 جنيه. '
    'رصيدك الحالي في فودافون كاش هو 1,499 جنيه.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('التحويل', () {
    test('المبلغ والطرف التاني والعنوان', () {
      final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
        'VodafoneCash',
        _transfer,
      );
      expect(parsed, isNotNull);
      expect(parsed!.type, 'debit');
      expect(parsed.amount, 500);
      // الرقم محفظة مش تاجر.
      expect(parsed.merchant, 'تحويل إلى محفظة 01012345678');
      expect(parsed.operation, OperationKind.walletTransfer);
      expect(parsed.counterparty, '01012345678');
      // رقم المستلم مش رقم حسابه، فمابيتخزنش كذيل حساب.
      expect(parsed.last4Digits, isNull);
      expect(
        isOperationTitle(parsed.merchant),
        isTrue,
        reason: 'العنوان ده نوع عملية مش اسم تاجر',
      );
    });

    test('رسالة فيها الرصيد بس مابتولّدش معاملة', () {
      expect(app.EgyptSmsParser.parse('VodafoneCash', _balance), isNull);
    });

    test('الرسالة الكاملة: تحويل ورصيد', () {
      final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
        'VodafoneCash',
        _both,
      );
      expect(parsed, isNotNull);
      expect(parsed!.amount, 500);
      expect(parsed.newBalance, 1499);
      expect(parsed.merchant, 'تحويل إلى محفظة 01012345678');
      expect(parsed.counterparty, '01012345678');
    });

    test('ذيل المحفظة أربع أرقام من رقم الطرف التاني', () {
      expect(
        app.walletTailFromRow(<String, dynamic>{'counterparty': '01012345678'}),
        '5678',
      );
      expect(app.walletTailFromRow(<String, dynamic>{}), isNull);
    });
  });

  group('الربط والرصيد', () {
    test(
      'محفظة واحدة: الرسالة بتتربط ورصيد المحفظة بياخد الرقم المكتوب',
      () async {
        final db = app.DatabaseService.instance;
        await db.clearAllForTesting();
        await db.addAccount(
          bankName: 'فودافون كاش',
          accountType: 'wallet',
          last4: '9923',
          initialBalance: 0,
          walletNumber: '01515019923',
        );
        await db.importSms(
          'VodafoneCash',
          _both,
          receivedAt: DateTime(2026, 12, 12, 20, 0),
        );

        final List<Map<String, dynamic>> accounts = await db.getAccounts();
        expect(accounts.length, 1);
        // 1,499 هي رصيد المحفظة بعد التحويل، زي ما الرسالة قالته.
        expect((accounts.single['balance'] as num).toDouble(), 1499);

        final List<Map<String, dynamic>> txs = await db.getTransactions();
        expect(txs.length, 1);
        expect(txs.single['account_id'], accounts.single['id']);
        expect(txs.single['counterparty'], '01012345678');
      },
    );

    test('محفظتين: مفيش ربط ومفيش رصيد بيتحرك', () async {
      final db = app.DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'فودافون كاش',
        accountType: 'wallet',
        last4: '9923',
        initialBalance: 0,
      );
      await db.addAccount(
        bankName: 'فودافون كاش',
        accountType: 'wallet',
        last4: '4411',
        initialBalance: 0,
      );
      await db.importSms(
        'VodafoneCash',
        _both,
        receivedAt: DateTime(2026, 12, 12, 20, 0),
      );

      final List<Map<String, dynamic>> accounts = await db.getAccounts();
      for (final Map<String, dynamic> account in accounts) {
        expect(
          (account['balance'] as num).toDouble(),
          0,
          reason: 'مفيش حساب اتحدد، فمفيش رصيد يتحرك',
        );
      }
      final List<Map<String, dynamic>> txs = await db.getTransactions();
      expect(txs.single['account_id'], isNull);
    });
  });
}
