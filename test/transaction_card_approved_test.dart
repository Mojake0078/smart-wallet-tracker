// كارت المعاملة بالقرارات اللي صاحب المشروع وافق عليها: لوجو البنك بصورته، الرسالة
// الأصلية بأربع سطور بالكتير، واسم الرقم اللي تحت «الحد الائتماني المتاح» على
// كارت ائتمان — «الرصيد المتاح» على حساب جاري أو محفظة، لأن نفس الرقم هناك
// رصيد فعلاً.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_card_theme.dart';
import 'package:smart_bank_tracker_egypt/message_text.dart';
import 'package:smart_bank_tracker_egypt/transaction_card.dart';

const String _rawCib =
    'CIB: Your Credit Card ending 6520 was used for EGP 1,240.50 at CARREFOUR '
    'on 10-DEC-2026 18:20. Available credit limit is EGP 47,519.00.';

TransactionCardData _data({bool credit = true, int? bankNumber = 10}) =>
    TransactionCardData(
      bankTheme: cardThemeFor('cib'),
      amount: 1240.50,
      direction: TxDirection.expense,
      merchant: 'CARREFOUR',
      dateText: '10 ديسمبر 2026',
      timeText: '18:20',
      last4: '6520',
      availableLimit: 47519.00,
      rawText: _rawCib,
      bankNumber: bankNumber,
      isCreditCard: credit,
    );

Widget _host(TransactionCardData data) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 380,
            child: TransactionCard(data: data, width: 380),
          ),
        ),
      ),
    );

void main() {
  testWidgets('كارت ائتمان: الاسم «الحد الائتماني المتاح»', (tester) async {
    await tester.pumpWidget(_host(_data()));
    expect(find.text('الحد الائتماني المتاح'), findsOneWidget);
    expect(find.text('الرصيد المتاح'), findsNothing);
  });

  testWidgets('حساب جاري أو محفظة: الاسم يفضل «الرصيد المتاح»',
      (tester) async {
    await tester.pumpWidget(_host(_data(credit: false)));
    expect(find.text('الرصيد المتاح'), findsOneWidget);
    expect(find.text('الحد الائتماني المتاح'), findsNothing);
  });

  testWidgets('الرسالة الأصلية بأربع سطور بالكتير وبنقط', (tester) async {
    await tester.pumpWidget(_host(_data()));
    final MessageBodyText body = tester
        .widget<MessageBodyText>(find.byKey(const Key('tx-raw')));
    expect(body.maxLines, 4);
    expect(body.overflow, TextOverflow.ellipsis);
  });

  testWidgets('البنك المعروف بيعرض لوجوه بدل الحروف', (tester) async {
    await tester.pumpWidget(_host(_data()));
    expect(find.byKey(const Key('logo-plate-10')), findsOneWidget);
  });

  testWidgets('بنك مش في السجل بيرجع للحروف ومش بيسيب خانة فاضية',
      (tester) async {
    await tester.pumpWidget(_host(_data(bankNumber: null)));
    expect(find.byKey(const Key('logo-plate-10')), findsNothing);
    expect(find.text('CIB'), findsOneWidget);
  });
}
