// اتجاه نص الرسالة: أول حرف له اتجاه هو اللي بيحدد الفقرة.
//
// العيب اللي اتشاف في شاشة المراجعة: رسالة إنجليزي جوه شاشة عربي كانت
// بتتعرض RTL، فالنقطة اللي في آخر الجملة تقفز لأول السطر («.No amount was
// charged»). الحل هنا في مكان واحد، وكل الشاشات بتعدّي عليه.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/message_text.dart';

void main() {
  test('an English body is LTR', () {
    expect(
      directionOfText(
        'Your card ending 7812 was declined for a transaction of EGP 1,500.00. No amount was charged.',
      ),
      TextDirection.ltr,
    );
  });

  test('an Arabic body is RTL', () {
    expect(
      directionOfText('تم خصم مبلغ 250.00 جنيه من بطاقتك.'),
      TextDirection.rtl,
    );
  });

  test('a body that starts with Arabic stays RTL even with Latin amounts', () {
    expect(
      directionOfText('EGP 1,000.00 تم سحبها من ماكينة ATM'),
      TextDirection.ltr,
    );
    expect(
      directionOfText('تم سحب EGP 1,000.00 من ماكينة ATM'),
      TextDirection.rtl,
    );
  });

  test('digits and symbols only fall back to the app direction', () {
    expect(directionOfText('1234 **** 6520'), TextDirection.rtl);
    expect(directionOfText(''), TextDirection.rtl);
  });

  testWidgets('an English body renders LTR inside an RTL screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: MessageBodyText('No amount was charged.', selectable: true),
      ),
    );
    final SelectableText text = tester.widget<SelectableText>(
      find.byType(SelectableText),
    );
    expect(text.textDirection, TextDirection.ltr);
  });

  testWidgets('an Arabic body renders RTL inside an RTL screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: MessageBodyText('تم خصم المبلغ'),
      ),
    );
    final Text text = tester.widget<Text>(find.byType(Text));
    expect(text.textDirection, TextDirection.rtl);
  });
}
