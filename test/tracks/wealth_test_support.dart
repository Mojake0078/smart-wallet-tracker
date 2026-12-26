// أدوات مشتركة لاختبارات مسار الثروة.
//
// الانتظار هنا على **الحالة** مش على وقت: بنلف لحد ما الحاجة تظهر (أو ننتهي
// بفشل واضح). الاعتماد على عدد لفات ثابت كان بيخلي الاختبار ينجح لوحده ويفشل
// في تشغيل كامل لما الجهاز يبقى مشغول.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// بيلف لحد ما [finder] يلاقي حاجة، أو لحد [rounds] لفة.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int rounds = 60,
  String? reason,
}) async {
  for (int i = 0; i < rounds; i++) {
    if (finder.evaluate().isNotEmpty) {
      await tester.pumpAndSettle();
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail(reason ?? 'الحاجة اللي بنستناها مظهرتش: $finder');
}

/// بيلف لحد ما [condition] تبقى صح (للقراءة من قاعدة البيانات).
Future<void> pumpUntilTrue(
  WidgetTester tester,
  Future<bool> Function() condition, {
  int rounds = 60,
  String? reason,
}) async {
  for (int i = 0; i < rounds; i++) {
    final bool? ok = await tester.runAsync(condition);
    if (ok == true) {
      await tester.pump();
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail(reason ?? 'الشرط ماتحققش في الوقت المتوقع');
}

/// بيلف لحد ما نص الويدجت اللي تحت [finder] يبقى [expected].
///
/// النص ده هو اللي المستخدم شايفه، فبنستنى القيمة نفسها مش مجرد وجود الويدجت
/// (الويدجت ممكن يكون لسه بالقيمة القديمة وقت إعادة التحميل).
Future<void> pumpUntilText(
  WidgetTester tester,
  Finder finder,
  String expected, {
  int rounds = 60,
  String? reason,
}) async {
  for (int i = 0; i < rounds; i++) {
    final Iterable<Element> found = finder.evaluate();
    if (found.isNotEmpty) {
      final Widget widget = found.first.widget;
      final String? text = widget is Text ? widget.data : null;
      if (text == expected) {
        await tester.pumpAndSettle();
        return;
      }
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail(reason ?? 'النص مبقاش "$expected": $finder');
}
