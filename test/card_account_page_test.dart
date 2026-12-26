// شاشة البطاقة كحساب: التلاتة اللي بيكتبهم صاحب المشروع بنفسه، واللي بيتعرض لما
// تكون خانة فاضية — «لسه مش متسجل»، مش صفر ومش رقم مخترع.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/card_account_page.dart';

CardAccountData _recorded() => const CardAccountData(
  bankName: 'البنك التجاري الدولي - CIB',
  last4: '6520',
  productName: 'Titanium',
  available: 47700,
  creditLimit: 60000,
  statementDay: 25,
  dueDay: 5,
);

CardAccountData _unrecorded() => const CardAccountData(
  bankName: 'البنك التجاري الدولي - CIB',
  last4: '6520',
  available: 47700,
);

Widget _wrap(
  CardAccountData data,
  Future<void> Function({double? creditLimit, int? statementDay, int? dueDay})
  onSave,
) => MaterialApp(
  home: CardAccountPage(data: data, onSaveSettings: onSave),
);

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data ?? '';

/// شاشة بحجم تليفون حقيقي: الشاشة أطول من مقاس الاختبار الافتراضي، والصفوف
/// اللي تحت (النسبة واليومين) مابيتشيّدوش أصلاً على ٨٠٠×٦٠٠.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('المتاح والحد والمستخدم والنسبة بيتعرضوا من الأرقام المسجلة', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _wrap(_recorded(), ({creditLimit, statementDay, dueDay}) async {}),
    );
    await tester.pumpAndSettle();

    expect(_text(tester, 'card-account-available'), contains('47,700'));
    // علامة العملة مرة واحدة: formatMoney بتحطها، فالشاشة مش بتحطها تاني.
    for (final String key in <String>[
      'card-account-available',
      'card-account-limit',
      'card-account-used',
      'card-account-available-figure',
    ]) {
      expect(
        RegExp('ج\\.م').allMatches(_text(tester, key)).length,
        1,
        reason: 'علامة العملة مكررة في $key',
      );
    }
    expect(_text(tester, 'card-account-limit'), contains('60,000'));
    expect(_text(tester, 'card-account-used'), contains('12,300'));
    // ١٢٬٣٠٠ من ٦٠٬٠٠٠ = ٢٠٫٥٪، و round() في Dart بتبعد عن الصفر عند
    // النص، فالشاشة بتكتب ٢١٪. التقريب مقصود: النسبة بتتعرض لأقرب رقم صحيح،
    // مش بتتقطع.
    expect(find.text('استخدمت 21% من الحد'), findsOneWidget);
    expect(find.text('يوم الكشف 25 • يوم السداد 5'), findsOneWidget);
  });

  testWidgets('من غير حد مسجل: «لسه مش متسجل» ومفيش نسبة ولا مستخدم', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _wrap(_unrecorded(), ({creditLimit, statementDay, dueDay}) async {}),
    );
    await tester.pumpAndSettle();

    expect(_text(tester, 'card-account-limit'), 'لسه مش متسجل');
    expect(_text(tester, 'card-account-used'), 'لسه مش متسجل');
    expect(find.byKey(const Key('card-account-limit-missing')), findsOneWidget);
    // الشاشة لازم تقول منين جت الـ47,700، وإلا الجزء اللي فوق بيبان
    // بيناقض اللي تحت.
    expect(
      tester
          .widget<Text>(find.byKey(const Key('card-account-limit-missing')))
          .data,
      contains('رسايل البنك'),
    );
    expect(_text(tester, 'card-account-available-figure'), contains('47,700'));
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byKey(const Key('card-account-no-purchases')), findsOneWidget);
  });

  testWidgets('المحرر بيحفظ التلاتة زي ما اتكتبوا', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    double? savedLimit;
    int? savedStatement;
    int? savedDue;
    await tester.pumpWidget(
      _wrap(_unrecorded(), ({creditLimit, statementDay, dueDay}) async {
        savedLimit = creditLimit;
        savedStatement = statementDay;
        savedDue = dueDay;
      }),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('card-account-edit-limit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('card-edit-limit')), '60000');
    await tester.enterText(find.byKey(const Key('card-edit-statement')), '25');
    await tester.enterText(find.byKey(const Key('card-edit-due')), '5');
    await tester.tap(find.byKey(const Key('card-edit-save')));
    await tester.pumpAndSettle();

    expect(savedLimit, 60000);
    expect(savedStatement, 25);
    expect(savedDue, 5);
  });

  testWidgets('الخانة الفاضية بتتحفظ null مش صفر', (WidgetTester tester) async {
    _phone(tester);
    double? savedLimit = -1;
    int? savedStatement = -1;
    int? savedDue = -1;
    await tester.pumpWidget(
      _wrap(_recorded(), ({creditLimit, statementDay, dueDay}) async {
        savedLimit = creditLimit;
        savedStatement = statementDay;
        savedDue = dueDay;
      }),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('card-account-edit-days')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('card-edit-limit')), '');
    await tester.enterText(find.byKey(const Key('card-edit-statement')), '');
    await tester.enterText(find.byKey(const Key('card-edit-due')), '');
    await tester.tap(find.byKey(const Key('card-edit-save')));
    await tester.pumpAndSettle();

    expect(savedLimit, isNull);
    expect(savedStatement, isNull);
    expect(savedDue, isNull);
  });

  testWidgets('يوم خارج ١–٣١ مابيتحفظش', (WidgetTester tester) async {
    _phone(tester);
    bool called = false;
    await tester.pumpWidget(
      _wrap(_recorded(), ({creditLimit, statementDay, dueDay}) async {
        called = true;
      }),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('card-account-edit-days')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('card-edit-due')), '40');
    await tester.tap(find.byKey(const Key('card-edit-save')));
    await tester.pumpAndSettle();

    expect(called, isFalse);
    expect(find.byKey(const Key('card-edit-error')), findsOneWidget);
  });
}
