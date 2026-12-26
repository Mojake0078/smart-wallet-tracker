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

Widget _page(StatementLoader loader, {int? payday}) => MaterialApp(
  home: StatementPage(
    accountId: 7,
    accountName: 'CIB',
    bankName: 'CIB',
    loader: loader,
    today: DateTime(2026, 12, 18),
    paydayDay: payday,
  ),
);

void main() {
  testWidgets('تحميل: سبينر بأثر statement-loading', (
    WidgetTester tester,
  ) async {
    final Completer<StatementSlice> pending = Completer<StatementSlice>();
    await tester.pumpWidget(
      _page((int id, DateTime from, DateTime to) => pending.future),
    );
    await tester.pump();

    expect(find.byKey(const Key('statement-loading')), findsOneWidget);

    pending.complete(_slice(_twoRows));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('statement-list')), findsOneWidget);
  });

  testWidgets('فراغ: رسالة statement-empty من غير قايمة', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _page(
        (int id, DateTime from, DateTime to) async =>
            _slice(<Map<String, dynamic>>[]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('statement-empty')), findsOneWidget);
    expect(find.byKey(const Key('statement-list')), findsNothing);
    expect(find.text('مفيش حركات في الشهر ده'), findsOneWidget);
  });

  testWidgets('خطأ: رسالة + «حاول تاني» بتنجح في المحاولة التانية', (
    WidgetTester tester,
  ) async {
    int calls = 0;
    await tester.pumpWidget(
      _page((int id, DateTime from, DateTime to) async {
        calls++;
        if (calls == 1) throw StateError('قاعدة البيانات مش متاحة');
        return _slice(_twoRows);
      }),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('statement-error')), findsOneWidget);
    expect(find.byKey(const Key('statement-retry')), findsOneWidget);

    await tester.tap(find.byKey(const Key('statement-retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('statement-error')), findsNothing);
    expect(find.byKey(const Key('statement-list')), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('بيانات: بطاقتين، ومجاميع الشهر صح', (WidgetTester tester) async {
    await tester.pumpWidget(
      _page((int id, DateTime from, DateTime to) async => _slice(_twoRows)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('statement-list')), findsOneWidget);
    expect(find.byType(TransactionCard), findsNWidgets(2));
    // داخل 300، مصروف 62، الصافي 238 (بإشارة + من formatMoney).
    expect(find.text('300.00 ج.م'), findsOneWidget);
    expect(find.text('62.00 ج.م'), findsOneWidget);
    expect(find.textContaining('238.00'), findsOneWidget);
  });

  testWidgets('الشهر بيتغيّر بالأسهم والتحميل بيتنادى بالشهر الجديد', (
    WidgetTester tester,
  ) async {
    final List<DateTime> asked = <DateTime>[];
    await tester.pumpWidget(
      _page((int id, DateTime from, DateTime to) async {
        asked.add(from);
        return _slice(_twoRows);
      }),
    );
    await tester.pumpAndSettle();
    expect(asked.single, DateTime(2026, 12));

    await tester.tap(find.byKey(const Key('statement-prev')));
    await tester.pumpAndSettle();
    expect(asked.last, DateTime(2026, 11));
    expect(find.text('نوفمبر 2026'), findsOneWidget);
  });

  // ---- بداية الفترة: أول الشهر أو يوم المرتب -------------------------------

  test('فترة يوم المرتب ٢٥: من ٢٥ ديسمبر لـ٢٥ يناير (يعني ٢٥ ← ٢٤)', () {
    final ({DateTime from, DateTime to}) r = statementRange(
      DateTime(2026, 12, 18),
      25,
    );
    expect(r.from, DateTime(2026, 12, 25));
    expect(r.to, DateTime(2027, 1, 25));
    expect(statementRangeLabel(r.from, r.to), '25 ديسمبر ← 24 يناير');
  });

  test('أول الشهر: من ١ لـ١ من الشهر اللي بعده', () {
    final ({DateTime from, DateTime to}) r = statementRange(
      DateTime(2026, 12, 18),
      null,
    );
    expect(r.from, DateTime(2026, 12));
    expect(r.to, DateTime(2027, 1));
    final ({DateTime from, DateTime to}) one = statementRange(
      DateTime(2026, 12, 18),
      1,
    );
    expect(one.from, r.from);
    expect(one.to, r.to);
  });

  test('يوم مرتب ٣١ في فبراير بيتقصّ على آخر يوم في الشهر', () {
    final ({DateTime from, DateTime to}) r = statementRange(
      DateTime(2027, 2, 10),
      31,
    );
    expect(r.from, DateTime(2027, 2, 28));
    expect(r.to, DateTime(2027, 3, 31));
    expect(statementRangeLabel(r.from, r.to), '28 فبراير ← 30 مارس');
  });

  testWidgets('مفيش اختيار لما يوم المرتب مش محدد أو ١', (
    WidgetTester tester,
  ) async {
    for (final int? day in <int?>[null, 1]) {
      await tester.pumpWidget(
        _page(
          (int id, DateTime from, DateTime to) async => _slice(_twoRows),
          payday: day,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('statement-period-payday')),
        findsNothing,
        reason: 'payday=$day',
      );
      expect(find.byKey(const Key('statement-period-month')), findsNothing);
      expect(find.byKey(const Key('statement-range-label')), findsNothing);
    }
  });

  testWidgets(
    'الاختيار بيظهر مع يوم مرتب ٢٥، والتبديل بيغيّر الفترة والأرقام',
    (WidgetTester tester) async {
      final List<({DateTime from, DateTime to})> asked =
          <({DateTime from, DateTime to})>[];
      await tester.pumpWidget(
        _page((int id, DateTime from, DateTime to) async {
          asked.add((from: from, to: to));
          // أول الشهر: حركتين. من يوم المرتب: حركة واحدة (الأرقام بتتغيّر).
          return asked.length == 1
              ? _slice(_twoRows)
              : _slice(<Map<String, dynamic>>[_twoRows.first]);
        }, payday: 25),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('statement-period-month')), findsOneWidget);
      expect(find.byKey(const Key('statement-period-payday')), findsOneWidget);
      expect(asked.single.from, DateTime(2026, 12));
      expect(asked.single.to, DateTime(2027, 1));
      expect(find.byType(TransactionCard), findsNWidgets(2));
      expect(find.byKey(const Key('statement-range-label')), findsNothing);

      await tester.tap(find.byKey(const Key('statement-period-payday')));
      await tester.pumpAndSettle();

      expect(asked.last.from, DateTime(2026, 12, 25));
      expect(asked.last.to, DateTime(2027, 1, 25));
      expect(find.byKey(const Key('statement-range-label')), findsOneWidget);
      expect(find.text('25 ديسمبر ← 24 يناير'), findsOneWidget);
      expect(find.byType(TransactionCard), findsNWidgets(1));
    },
  );

  testWidgets('الرجوع لأول الشهر بيرجّع الفترة الميلادية', (
    WidgetTester tester,
  ) async {
    final List<DateTime> froms = <DateTime>[];
    await tester.pumpWidget(
      _page((int id, DateTime from, DateTime to) async {
        froms.add(from);
        return _slice(_twoRows);
      }, payday: 25),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('statement-period-payday')));
    await tester.pumpAndSettle();
    expect(froms.last, DateTime(2026, 12, 25));

    await tester.tap(find.byKey(const Key('statement-period-month')));
    await tester.pumpAndSettle();
    expect(froms.last, DateTime(2026, 12));
    expect(find.byKey(const Key('statement-range-label')), findsNothing);
  });
}
