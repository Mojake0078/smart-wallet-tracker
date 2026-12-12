// تلات حالات للوجو ومفيش رابعة: لوجو، أو مونوجرام، أو أول حرف عربي.
// المطلوب: مفيش مربع أبيض فاضي ولا فراغ في أي حالة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';
import 'package:smart_bank_tracker_egypt/bank_logo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpBadge(WidgetTester tester, BankEntry bank) {
    return tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: BankLogoBadge(
            number: bank.number,
            monogram: bank.monogram,
            arabicName: bank.nameAr,
            size: 36,
          ),
        ),
      ),
    ));
  }

  testWidgets('a bank with no logo file renders the monogram, never an image',
      (tester) async {
    // البنك رقم 9 (MIDBANK) مفيش له ملف لوجو في السجل، ومتحفظ عليه كده.
    expect(kBankLogos.containsKey(9), isFalse);
    // ورقم 2 بقى له لوجو رسمي، فمينفعش يبقى هو مثال «مفيش لوجو» تاني.
    expect(kBankLogos.containsKey(2), isTrue);
    final BankEntry bank = kEgyptBanks.firstWhere((BankEntry b) => b.number == 9);

    await pumpBadge(tester, bank);
    expect(find.text(bank.monogram), findsOneWidget);
    expect(find.byType(Image), findsNothing,
        reason: 'مفيش محاولة تحميل صورة أصلاً');
    expect(find.byKey(const Key('account-logo-square')), findsOneWidget);
  });

  testWidgets('a bank with a logo file keeps the same tile size while loading',
      (tester) async {
    expect(kBankLogos.containsKey(1), isTrue);
    final BankEntry bank = kEgyptBanks.firstWhere((BankEntry b) => b.number == 1);

    await pumpBadge(tester, bank);
    final Size size =
        tester.getSize(find.byKey(const Key('account-logo-square')));
    expect(size.height, 36);
    // لحد ما الصورة تتحمّل، المونوجرام بياخد نفس المربع بالظبط.
    expect(find.text('BM'), findsOneWidget);
  });
}
