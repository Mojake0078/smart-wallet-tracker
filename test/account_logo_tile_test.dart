// بلاطة اللوجو في صف الحساب: العلامة العريضة بتاخد بلاطة بعرض الضعف، والرمز
// بيفضل مربع. الأرقام هنا مقاسة من السجل نفسه، مش مكتوبة بالعين.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_logo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Size> badgeSize(
    WidgetTester tester,
    int number, {
    double size = 34,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: BankLogoBadge(
              number: number,
              monogram: 'XX',
              arabicName: 'بنك',
              size: size,
            ),
          ),
        ),
      ),
    );
    return tester.getSize(find.byKey(const Key('account-logo-square')));
  }

  test('the register says which marks are wide', () {
    expect(bankLogoIsWide(101), isTrue, reason: 'فودافون كاش لوك-أب ٢.٦:١');
    expect(bankLogoIsWide(105), isTrue, reason: 'إنستاباي كلمة عريضة');
    expect(bankLogoIsWide(13), isFalse, reason: 'رمز مربع');
    expect(bankLogoIsWide(null), isFalse);
  });

  testWidgets('a wide mark gets twice the width, a symbol stays square', (
    tester,
  ) async {
    final Size vodafone = await badgeSize(tester, 101);
    expect(vodafone.width, 68);
    expect(vodafone.height, 34);

    final Size instapay = await badgeSize(tester, 105);
    expect(instapay.width, 68);
    expect(instapay.height, 34);

    final Size symbol = await badgeSize(tester, 13);
    expect(symbol.width, 34);
    expect(symbol.height, 34);
  });

  test('the plate follows the theme, and a mark with no white version keeps a light plate', () {
    // 101 (فودافون كاش) بقى الدائرة الحمرا في مربع ١٦٠×١٦٠ بخلفية بيضا من
    // الملف نفسه، مش حبر أبيض على شفاف زي النسخة القديمة. فمفيش darkPlate:
    // البلاطة الافتراضية (غامقة في الغامق، بيضا في الفاتح) هي اللي بتقرا.
    expect(bankLogoPlateColor(101, dark: true), const Color(0xFF16202A));
    expect(bankLogoPlateColor(101, dark: false), const Color(0xFFFFFFFF));
    // 105 (إنستاباي) ملهوش نسخة بيضا: بلاطة فاتحة في الثيمين، والعلامة بلونها.
    expect(bankLogoPlateColor(105, dark: true), const Color(0xFFF7F7F7));
    expect(bankLogoPlateColor(105, dark: false), const Color(0xFFF7F7F7));
  });
}
