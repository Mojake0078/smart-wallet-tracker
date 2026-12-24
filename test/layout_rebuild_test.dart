// إعادة بناء التخطيط زي الصور المعتمدة: مكونات البطل وبطاقات الأرقام
// وشاشة المراجعة بحقولها وأزرارها، في الثيمات الثلاثة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/design_tokens.dart';
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/review_queue_page.dart';

void main() {
  for (final ThemeData theme in <ThemeData>[
    AppTheme.light(),
    AppTheme.dark(),
    AppTheme.navy(),
  ]) {
    testWidgets('هيرو وبطاقتا دخل ومصروف بيترسموا (${theme.brightness})',
        (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListView(children: const <Widget>[
              DesignHeroShell(child: Text('تقدر تصرف النهاردة')),
              Row(children: <Widget>[
                Expanded(
                    child: DesignStatCard(
                        label: 'دخل الشهر',
                        value: '+100',
                        icon: Icons.trending_up,
                        color: Colors.green)),
                Expanded(
                    child: DesignStatCard(
                        label: 'مصروف الشهر',
                        value: '-50',
                        icon: Icons.trending_down,
                        color: Colors.red)),
              ]),
              DesignLineChart(values: <double>[1, 3, 2, 5], color: Colors.green),
            ]),
          ),
        ),
      ));
      expect(find.text('تقدر تصرف النهاردة'), findsOneWidget);
      expect(find.text('دخل الشهر'), findsOneWidget);
      expect(find.text('مصروف الشهر'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('مراجعة الرسائل: سبب وحقول وأزرار تأكيد وتعديل وتجاهل',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      home: ReviewQueuePage(
        load: () async => <ReviewMessage>[
          ReviewMessage(
            id: 1,
            messageKey: 'k1',
            sender: 'CIB',
            body: 'تم خصم 1,250 ج.م من حسابك المنتهي بـ 4521',
            receivedAt: DateTime(2026, 12, 10, 18, 20),
            status: ReviewStatus.pending,
          ),
        ],
        dismiss: (int id, String reason) async {},
        createTransaction: (ReviewTransactionDraft draft) async => 1,
        createTransactionOnAccounts: (ReviewTransactionDraft draft) async => 0,
        loadAccounts: () async => <Map<String, dynamic>>[],
        matchAccounts: (String sender, String body) async =>
            <Map<String, dynamic>>[],
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('مراجعة الرسائل'), findsOneWidget);
    expect(find.text('نص الرسالة'), findsOneWidget);
    expect(find.text('المبلغ'), findsOneWidget);
    expect(find.text('الحساب'), findsOneWidget);
    expect(find.text('تأكيد وحفظ'), findsOneWidget);
    expect(find.text('تعديل'), findsOneWidget);
    expect(find.text('تجاهل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
