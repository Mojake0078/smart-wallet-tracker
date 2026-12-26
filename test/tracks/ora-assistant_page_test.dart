// اختبار شاشة المساعد: الشرائح، والدوس عليها، والسؤال المكتوب، والرفض.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/tracks/assistant/assistant_engine.dart';
import 'package:smart_bank_tracker_egypt/tracks/assistant/assistant_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/assistant/assistant_questions.dart';

import 'assistant_fixture.dart';

/// عدد شرائح الاقتراحات اللي تحت الجواب.
final Finder _nearestChips = find.byWidgetPredicate((Widget widget) {
  final Key? key = widget.key;
  return key is ValueKey<String> &&
      key.value.startsWith('ora-assistant-nearest-');
});

void main() {
  Widget harness({
    AssistantData? data,
    Brightness brightness = Brightness.light,
  }) {
    return MaterialApp(
      theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
      locale: const Locale('ar'),
      home: AssistantPage(loadData: () async => data ?? fixture(), now: kNow),
    );
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    AssistantData? data,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness(data: data, brightness: brightness));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('الشرائح فوق الشات فيها كل الأسئلة اللي بيفهمها', (
    WidgetTester tester,
  ) async {
    await pumpPage(tester);
    expect(find.text('الأسئلة اللي بفهمها'), findsOneWidget);
    for (final AssistantQuestion question in kAssistantQuestions) {
      expect(
        find.byKey(Key('ora-assistant-chip-${question.id.name}')),
        findsOneWidget,
        reason: question.chip,
      );
    }
    // مفيش جواب قبل ما يسأل.
    expect(find.byKey(const Key('ora-assistant-answer')), findsNothing);
  });

  testWidgets('دوس على شريحة بيجيب الرقم من بياناته', (
    WidgetTester tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(
      find.byKey(const Key('ora-assistant-chip-spentThisMonth')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(formatMoney(1180.5)), findsOneWidget);
    expect(find.textContaining('من 01/12/2026'), findsOneWidget);
  });

  testWidgets('سؤال مكتوب بالإيد بيوصل لنفس الجواب', (
    WidgetTester tester,
  ) async {
    await pumpPage(tester);
    await tester.enterText(
      find.byKey(const Key('ora-assistant-input')),
      'صرفت كام النهاردة؟',
    );
    await tester.tap(find.byKey(const Key('ora-assistant-send')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(formatMoney(180.5)), findsOneWidget);
  });

  testWidgets('سؤال بره القايمة: رفض مع اقتراحين، ومن غير رقم', (
    WidgetTester tester,
  ) async {
    await pumpPage(tester);
    await tester.enterText(
      find.byKey(const Key('ora-assistant-input')),
      'مين رئيس مصر',
    );
    await tester.tap(find.byKey(const Key('ora-assistant-send')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('مش بفهم السؤال ده'), findsOneWidget);
    expect(_nearestChips, findsNWidgets(2));
    expect(find.byType(MoneyText), findsNothing);
  });

  testWidgets('شريحة التاجر بتعرض تجاره، والاختيار بيحسب', (
    WidgetTester tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(
      find.byKey(const Key('ora-assistant-chip-spentAtMerchant')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('محتاج اسم تاجر'), findsOneWidget);
    final Finder merchant = find.byKey(const Key('ora-assistant-merchant-نون'));
    expect(merchant, findsOneWidget);

    await tester.ensureVisible(merchant);
    await tester.pump();
    await tester.tap(merchant);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(formatMoney(200)), findsOneWidget);
    expect(find.textContaining('آخر 90 يوم'), findsWidgets);
  });

  testWidgets('بيانات فاضية: بيقول مفيش حركات، ومابيعرضش صفر', (
    WidgetTester tester,
  ) async {
    await pumpPage(tester, data: emptyFixture());
    await tester.tap(find.byKey(const Key('ora-assistant-chip-spentToday')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('مفيش حركات مسجلة'), findsOneWidget);
    expect(find.byType(MoneyText), findsNothing);
  });

  testWidgets('الوضع الليلي بيرسم نفس الأسئلة', (WidgetTester tester) async {
    await pumpPage(tester, brightness: Brightness.dark);
    await tester.tap(find.byKey(const Key('ora-assistant-chip-leftToSpend')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(formatMoney(879.5)), findsOneWidget);
    expect(find.textContaining('1,800.00'), findsOneWidget);
  });
}
