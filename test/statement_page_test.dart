// كشف الحساب: الحالات الأربعة اللي بند 121 و38 محتاجينها موثّقة.
//
// التحميل والفراغ والخطأ مع إعادة المحاولة والبيانات — كل واحدة ليها أثر
// (key) في الشجرة، فالاختبار بيثبت إن الحالة موجودة، مش إن الشاشة بتترسم بس.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/statement_page.dart';
import 'package:smart_bank_tracker_egypt/transaction_card.dart';

StatementSlice _slice(List<Map<String, dynamic>> rows) =>
    StatementSlice(rows: rows, total: rows.length);

final List<Map<String, dynamic>> _twoRows = <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 1,
    'type': 'credit',
    'amount': 300.0,
    'title': 'مرتب',
    'received_at': '2026-12-01T10:00:00',
  },
  <String, dynamic>{
    'id': 2,
    'type': 'debit',
    'amount': 62.0,
    'title': 'UBER EGYPT',
    'received_at': '2026-12-02T18:20:00',
  },
];

Widget _page(StatementLoader loader) => MaterialApp(
      home: StatementPage(
        accountId: 7,
        accountName: 'CIB',
        bankName: 'CIB',
        loader: loader,
        today: DateTime(2026, 12, 18),
      ),
    );

void main() {
  testWidgets('تحميل: سبينر بأثر statement-loading', (WidgetTester tester) async {
    final Completer<StatementSlice> pending = Completer<StatementSlice>();
    await tester.pumpWidget(_page((int id, DateTime month) => pending.future));
    await tester.pump();

    expect(find.byKey(const Key('statement-loading')), findsOneWidget);

    pending.complete(_slice(_twoRows));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('statement-list')), findsOneWidget);
  });

  testWidgets('فراغ: رسالة statement-empty من غير قايمة',
      (WidgetTester tester) async {
    await tester.pumpWidget(_page(
        (int id, DateTime month) async => _slice(<Map<String, dynamic>>[])));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('statement-empty')), findsOneWidget);
    expect(find.byKey(const Key('statement-list')), findsNothing);
    expect(find.text('مفيش حركات في الشهر ده'), findsOneWidget);
  });

  testWidgets('خطأ: رسالة + «حاول تاني» بتنجح في المحاولة التانية',
      (WidgetTester tester) async {
    int calls = 0;
    await tester.pumpWidget(_page((int id, DateTime month) async {
      calls++;
      if (calls == 1) throw StateError('قاعدة البيانات مش متاحة');
      return _slice(_twoRows);
    }));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('statement-error')), findsOneWidget);
    expect(find.byKey(const Key('statement-retry')), findsOneWidget);

    await tester.tap(find.byKey(const Key('statement-retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('statement-error')), findsNothing);
    expect(find.byKey(const Key('statement-list')), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('بيانات: بطاقتين، ومجاميع الشهر صح',
      (WidgetTester tester) async {
    await tester.pumpWidget(
        _page((int id, DateTime month) async => _slice(_twoRows)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('statement-list')), findsOneWidget);
    expect(find.byType(TransactionCard), findsNWidgets(2));
    // داخل 300، مصروف 62، الصافي 238 (بإشارة + من formatMoney).
    expect(find.text('300.00 ج.م'), findsOneWidget);
    expect(find.text('62.00 ج.م'), findsOneWidget);
    expect(find.textContaining('238.00'), findsOneWidget);
  });

  testWidgets('الشهر بيتغيّر بالأسهم والتحميل بيتنادى بالشهر الجديد',
      (WidgetTester tester) async {
    final List<DateTime> asked = <DateTime>[];
    await tester.pumpWidget(_page((int id, DateTime month) async {
      asked.add(month);
      return _slice(_twoRows);
    }));
    await tester.pumpAndSettle();
    expect(asked.single, DateTime(2026, 12));

    await tester.tap(find.byKey(const Key('statement-prev')));
    await tester.pumpAndSettle();
    expect(asked.last, DateTime(2026, 11));
    expect(find.text('نوفمبر 2026'), findsOneWidget);
  });
}
