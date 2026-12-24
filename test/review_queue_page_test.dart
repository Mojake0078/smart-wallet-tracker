// شاشة «رسايل محتاجة مراجعة» بالويدجت الحقيقي.
//
// اللي بيتحاسب: الرسالة بتظهر بنصها الكامل، المرفوضة ما بتظهرش، «تجاهل»
// بيسجّل السبب، و«سجّل معاملة» بيفتح النموذج مليان من النص وبيرجّع اللي
// المستخدم شايفه — مش اللي المحلّل شايفه.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/review_queue_page.dart';

ReviewMessage _message({
  int id = 1,
  String sender = 'CIB',
  String body = 'رسالة مش مفهومة',
  DateTime? at,
  ReviewStatus status = ReviewStatus.pending,
}) =>
    ReviewMessage(
      id: id,
      messageKey: 'key-$id',
      sender: sender,
      body: body,
      receivedAt: at ?? DateTime(2026, 12, 10, 18, 20),
      status: status,
    );

Future<void> _pump(
  WidgetTester tester, {
  required List<ReviewMessage> messages,
  required Future<void> Function(int id, String reason) dismiss,
  required Future<int> Function(ReviewTransactionDraft draft) create,
  List<Map<String, dynamic>> accounts = const <Map<String, dynamic>>[],
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    home: ReviewQueuePage(
      load: () async => messages,
      dismiss: dismiss,
      createTransaction: create,
      createTransactionOnAccounts: (ReviewTransactionDraft draft) async => 0,
      loadAccounts: () async => accounts,
      matchAccounts: (String sender, String body) async =>
          <Map<String, dynamic>>[],
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('الرسالة بتظهر بالمرسل والوقت ونصها الكامل',
      (WidgetTester tester) async {
    const String body =
        'عزيزنا العميل، تم تحديث شروط الحساب. للاستفسار 19666.';
    await _pump(tester,
        messages: <ReviewMessage>[_message(body: body)],
        dismiss: (int id, String reason) async {},
        create: (ReviewTransactionDraft draft) async => 1);

    expect(find.text('CIB'), findsOneWidget);
    expect(find.text('10/12/2026 · 18:20'), findsOneWidget);
    expect(find.text(body), findsOneWidget);
    expect(find.byKey(const Key('review-create-1')), findsOneWidget);
    expect(find.byKey(const Key('review-dismiss-1')), findsOneWidget);
  });

  testWidgets('الرسالة اللي اتشالت ما بتظهرش، والقايمة الفاضية بتقول كده',
      (WidgetTester tester) async {
    await _pump(tester,
        messages: <ReviewMessage>[
          _message(id: 1, status: ReviewStatus.dismissed),
          _message(id: 2, status: ReviewStatus.created),
        ],
        dismiss: (int id, String reason) async {},
        create: (ReviewTransactionDraft draft) async => 1);

    expect(find.byKey(const Key('review-row-1')), findsNothing);
    expect(find.text('مفيش رسايل محتاجة مراجعة.'), findsOneWidget);
  });

  testWidgets('«تجاهل» بيسأل عن السبب وبيسجّله', (WidgetTester tester) async {
    String? reason;
    int? dismissed;
    await _pump(tester,
        messages: <ReviewMessage>[_message()],
        dismiss: (int id, String value) async {
          dismissed = id;
          reason = value;
        },
        create: (ReviewTransactionDraft draft) async => 1);

    await tester.ensureVisible(find.byKey(const Key('review-dismiss-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-dismiss-1')));
    await tester.pumpAndSettle();
    expect(find.text('ليه بتشيل الرسالة؟'), findsOneWidget);

    await tester.tap(find.text('مش رسالة بنكية'));
    await tester.pumpAndSettle();

    expect(dismissed, 1);
    expect(reason, 'مش رسالة بنكية');
  });

  testWidgets('«سجّل معاملة» بيفتح النموذج مليان من نص الرسالة',
      (WidgetTester tester) async {
    ReviewTransactionDraft? draft;
    await _pump(tester,
        messages: <ReviewMessage>[
          _message(
              body:
                  'Your card ending with 6520 was charged EGP 1,240.50 at CARREFOUR on 10/12/2026.'),
        ],
        dismiss: (int id, String reason) async {},
        create: (ReviewTransactionDraft value) async {
          draft = value;
          return 7;
        },
        accounts: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 3,
            'bank_name': 'CIB',
            'account_type': 'credit_card',
            'last4': '6520',
            'balance': 5000.0,
          },
          <String, dynamic>{
            'id': 4,
            'bank_name': 'NBE',
            'account_type': 'bank',
            'last4': '4512',
            'balance': 9000.0,
          },
        ]);

    await tester.ensureVisible(find.byKey(const Key('review-create-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-create-1')));
    await tester.pumpAndSettle();

    expect(find.text('تسجيل معاملة من الرسالة'), findsOneWidget);
    final TextField amount =
        tester.widget<TextField>(find.byKey(const Key('review-amount')));
    expect(amount.controller!.text, '1,240.50');
    final TextField title =
        tester.widget<TextField>(find.byKey(const Key('review-title')));
    expect(title.controller!.text, 'CARREFOUR');

    await tester.tap(find.byKey(const Key('review-save')));
    await tester.pumpAndSettle();

    expect(draft, isNotNull);
    expect(draft!.reviewId, 1);
    expect(draft!.amount, 1240.50);
    expect(draft!.type, 'debit');
    expect(draft!.accountId, 3, reason: 'الحساب اللي آخره 6520');
    expect(draft!.date, DateTime(2026, 12, 10));
  });

  testWidgets('رسالة استلام: النوع دخل والتصنيف تصنيف دخل',
      (WidgetTester tester) async {
    ReviewTransactionDraft? draft;
    await _pump(tester,
        messages: <ReviewMessage>[
          _message(body: 'تم استلام مبلغ 1,200 جنيه من رقم 01098765432'),
        ],
        dismiss: (int id, String reason) async {},
        create: (ReviewTransactionDraft value) async {
          draft = value;
          return 7;
        });

    await tester.ensureVisible(find.byKey(const Key('review-create-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-create-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.pumpAndSettle();

    expect(draft!.type, 'credit');
    expect(draft!.amount, 1200);
    expect(draft!.accountId, isNull, reason: 'مفيش حساب مطابق');
  });

  testWidgets('مبلغ فاضي: الحفظ بيوقف ويقول السبب',
      (WidgetTester tester) async {
    ReviewTransactionDraft? draft;
    await _pump(tester,
        messages: <ReviewMessage>[
          _message(body: 'رسالة من غير أي مبلغ خالص'),
        ],
        dismiss: (int id, String reason) async {},
        create: (ReviewTransactionDraft value) async {
          draft = value;
          return 7;
        });

    await tester.ensureVisible(find.byKey(const Key('review-create-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-create-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.pumpAndSettle();

    expect(draft, isNull);
    expect(find.text('اكتب مبلغ أكبر من صفر'), findsOneWidget);
  });
}
