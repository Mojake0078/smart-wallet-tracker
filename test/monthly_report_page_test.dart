// شاشة التقرير الشهري: الأرقام بتظهر، واللغة بتتغيّر، والمشاركة بتاخد الملف
// أو النص الصح — من غير شيت مشاركة حقيقي.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:smart_bank_tracker_egypt/monthly_report_page.dart';

Map<String, dynamic> tx({
  required String type,
  required double amount,
  required String title,
  required DateTime when,
}) => <String, dynamic>{
  'type': type,
  'amount': amount,
  'title': title,
  'category': 'أخرى',
  'received_at': when.toIso8601String(),
};

void main() {
  final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
    tx(
      type: 'credit',
      amount: 12000,
      title: 'مرتب',
      when: DateTime(2026, 12, 1, 9),
    ),
    tx(
      type: 'debit',
      amount: 1240.5,
      title: 'CARREFOUR',
      when: DateTime(2026, 12, 2, 18),
    ),
    tx(
      type: 'debit',
      amount: 800,
      title: 'AMAZON',
      when: DateTime(2026, 12, 3, 21),
    ),
  ];

  Future<void> pumpPage(
    WidgetTester tester, {
    required List<List<XFile>> sharedFiles,
    required List<String> sharedSubjects,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MonthlyReportPage(
          load: () async => rows,
          now: DateTime(2026, 12, 10),
          share: (List<XFile> files, String subject) async {
            sharedFiles.add(files);
            sharedSubjects.add(subject);
          },
          // بايتات PNG معروفة: الاختبار بيتحقق من الملف والمشاركة، والتصوير
          // الحقيقي متغطي في لقطة الشاشة (نفس الكارت).
          capturePng: (GlobalKey key) async => Uint8List.fromList(<int>[
            137,
            80,
            78,
            71,
            13,
            10,
            26,
            10,
            1,
            2,
            3,
            4,
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('الأرقام وأكبر المصارف بيظهروا', (WidgetTester tester) async {
    await pumpPage(
      tester,
      sharedFiles: <List<XFile>>[],
      sharedSubjects: <String>[],
    );
    expect(find.text('ديسمبر 2026'), findsOneWidget);
    expect(find.text('12,000.00 ج.م'), findsOneWidget);
    expect(find.text('2,040.50 ج.م'), findsOneWidget);
    expect(find.text('CARREFOUR'), findsOneWidget);
    expect(find.text('AMAZON'), findsOneWidget);
    expect(find.byKey(const Key('report-count')), findsOneWidget);
  });

  testWidgets('التبديل لإنجليزي بيغيّر الأرقام والعملة', (
    WidgetTester tester,
  ) async {
    await pumpPage(
      tester,
      sharedFiles: <List<XFile>>[],
      sharedSubjects: <String>[],
    );
    await tester.tap(find.byKey(const Key('report-language-en')));
    await tester.pumpAndSettle();
    expect(find.text('EGP 12,000.00'), findsOneWidget);
    expect(find.textContaining('December 2026'), findsOneWidget);
    expect(find.text('Income'), findsOneWidget);
    // الزرارين بيتكلموا لغة الكارت، مش عربي وسط إنجليزي.
    expect(find.text('Share as image'), findsOneWidget);
    expect(find.text('Share as text'), findsOneWidget);
    expect(find.text('شارك كصورة'), findsNothing);
  });

  testWidgets('مشاركة النص بتبعت نص الشهر', (WidgetTester tester) async {
    final List<List<XFile>> files = <List<XFile>>[];
    final List<String> subjects = <String>[];
    await pumpPage(tester, sharedFiles: files, sharedSubjects: subjects);
    await tester.tap(find.byKey(const Key('report-share-text')));
    await tester.pumpAndSettle();
    expect(subjects.single, contains('تقرير ديسمبر 2026'));
    expect(subjects.single, contains('الدخل: 12,000.00 ج.م'));
    expect(files.single, isEmpty, reason: 'النص بيتشارك من غير ملف');
  });

  // الصورة: لو التصوير رجع فاضي، الزرار بيبعت النص بدله بدل ما يعمل حاجة من
  // غير ما المستخدم يعرف. تصوير الكارت نفسه متغطي بلقطة الشاشة (نفس الويدجت).
  testWidgets('لما التصوير يفشل بيتبعت النص بدله', (WidgetTester tester) async {
    final List<List<XFile>> files = <List<XFile>>[];
    final List<String> subjects = <String>[];
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MonthlyReportPage(
          load: () async => rows,
          now: DateTime(2026, 12, 10),
          share: (List<XFile> f, String s) async {
            files.add(f);
            subjects.add(s);
          },
          capturePng: (GlobalKey key) async => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-share-image')));
    await tester.pumpAndSettle();
    expect(files.single, isEmpty);
    expect(subjects.single, contains('تقرير ديسمبر 2026'));
  });
}
