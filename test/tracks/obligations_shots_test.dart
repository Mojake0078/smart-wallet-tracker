// لقطات إثبات لشاشات المسار الخمسة، في الوضعين.
//
// مش goldens: بتتكتب في /downloads/ora-obligations عشان تتراجع بالعين، ولو
// المجلد مش متاح بتتكتب في test/failures/ora-obligations. مفيش صورة مرجعية في
// الريبو، فمفيش فشل بسبب اختلاف إصدار Flutter في رندر الخطوط.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/card_due.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/card_due_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/gameya.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/gameya_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/loans.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/loans_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/obligations_home_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/paid_marks.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/paid_marks_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/split_bill.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/split_bill_page.dart';

import '../shot_helper.dart';
import 'obligations_fakes.dart';

Directory _evidenceDir() {
  final Directory local = Directory('/downloads/ora-obligations');
  try {
    local.createSync(recursive: true);
    return local;
  } on FileSystemException {
    return Directory('test/failures/ora-obligations')..createSync(recursive: true);
  }
}

final DateTime _now = DateTime(2026, 12, 17, 12);

FakeRepo _repo() {
  final FakeRepo repo = FakeRepo()
    ..plans = <InstalmentPlan>[
      InstalmentPlan(
        id: 1,
        providerName: 'فاليو',
        providerMark: 'ف',
        monthlyAmount: 1250,
        instalmentCount: 12,
        paidCount: 0,
        startDate: DateTime(2026, 12, 20),
      ),
    ]
    ..subscriptions = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 9,
        'label': 'نتفليكس',
        'amount': 200,
        'billing_day': 25,
        'cadence_days': 30,
        'enabled': 1,
        'next_due_at': DateTime(2026, 12, 25).toIso8601String(),
      },
    ]
    ..marks = <PaidMark>[
      PaidMark(
        kind: ObligationKind.subscription,
        sourceId: 9,
        periodKey: '2026-12',
        amount: 200,
        paidAt: DateTime(2026, 12, 16),
      ),
    ]
    ..cards = <CardTerms>[
      const CardTerms(
        accountId: 1,
        cardName: 'بنك مصر',
        last4: '1234',
        used: 4250,
        creditLimit: 20000,
        dueDay: 20,
        statementDay: 5,
        minimumDue: 850,
      ),
      const CardTerms(
        accountId: 2,
        cardName: 'بنك القاهرة',
        last4: '7788',
        used: 1500,
        creditLimit: 8000,
        dueDay: 18,
        minimumDue: 300,
      ),
    ]
    ..gameyas = <Gameya>[
      Gameya(
        id: 1,
        name: 'جمعية الشغل',
        shareAmount: 500,
        monthlyDay: 5,
        startMonth: DateTime(2026, 10, 1),
        adminName: 'أحمد',
        members: const <GameyaMember>[
          GameyaMember(name: 'أحمد'),
          GameyaMember(name: 'محمود'),
          GameyaMember(name: 'سارة', shares: 2),
        ],
      ),
    ]
    ..loans = <Loan>[
      Loan(
        id: 1,
        person: 'أحمد',
        principal: 1200,
        myShare: 300,
        openedAt: DateTime(2026, 12, 2),
        events: <LoanEvent>[
          LoanEvent(
            id: 1,
            loanId: 1,
            kind: LoanEventKind.repayment,
            amount: 400,
            at: DateTime(2026, 12, 10),
          ),
        ],
      ),
      Loan(
        id: 2,
        person: 'سارة',
        principal: 600,
        myShare: 600,
        openedAt: DateTime(2026, 11, 20),
      ),
    ]
    ..splits = <BillSplit>[
      BillSplit(
        id: 1,
        title: 'عشاء الجمعة',
        total: 450,
        payer: 'أحمد',
        reference: '4821',
        createdAt: DateTime(2026, 12, 15),
        shares: const <SplitShare>[
          SplitShare(person: 'أحمد', amount: 150, paid: true),
          SplitShare(person: 'محمود', amount: 150),
          SplitShare(person: 'أحمد', amount: 150),
        ],
      ),
    ];
  return repo;
}

Future<void> _shoot(
  WidgetTester tester,
  Widget page,
  String name, {
  required bool dark,
}) async {
  final GlobalKey boundaryKey = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    home: RepaintBoundary(key: boundaryKey, child: page),
  ));
  await tester.pumpAndSettle();
  final RenderRepaintBoundary boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final String path = '${_evidenceDir().absolute.path}/$name.png';
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data =
        await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
  });
  expect(File(path).existsSync(), isTrue, reason: 'اللقطة ما اتكتبتش: $path');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadAlexandria);

  setUp(() {
    // مقاس تليفون عادي، عشان اللقطة تبان زي الشاشة مش زي سطح مكتب.
    final TestWidgetsFlutterBinding binding =
        TestWidgetsFlutterBinding.ensureInitialized();
    binding.window.physicalSizeTestValue = const Size(780, 1560);
    binding.window.devicePixelRatioTestValue = 2.0;
  });

  tearDown(() {
    final TestWidgetsFlutterBinding binding =
        TestWidgetsFlutterBinding.ensureInitialized();
    binding.window.clearPhysicalSizeTestValue();
    binding.window.clearDevicePixelRatioTestValue();
  });

  for (final bool dark in <bool>[false, true]) {
    final String mode = dark ? 'dark' : 'light';

    testWidgets('لقطة ٢٧ علّم مدفوع $mode', (WidgetTester tester) async {
      await _shoot(
        tester,
        PaidMarksPage(repository: _repo(), now: _now),
        'ora-27-paid-marks-$mode',
        dark: dark,
      );
    });

    testWidgets('لقطة ٢٨ سداد الكروت $mode', (WidgetTester tester) async {
      await _shoot(
        tester,
        CardDuePage(repository: _repo(), now: _now, scheduler: FakeScheduler()),
        'ora-28-card-due-$mode',
        dark: dark,
      );
    });

    testWidgets('لقطة ٣٠ الجمعية $mode', (WidgetTester tester) async {
      await _shoot(
        tester,
        GameyaPage(repository: _repo(), now: _now),
        'ora-30-gameya-$mode',
        dark: dark,
      );
    });

    testWidgets('لقطة ٣١ السلف $mode', (WidgetTester tester) async {
      await _shoot(
        tester,
        LoansPage(repository: _repo(), now: _now),
        'ora-31-loans-$mode',
        dark: dark,
      );
    });

    testWidgets('لقطة ٣٢ تقسيم فاتورة $mode', (WidgetTester tester) async {
      await _shoot(
        tester,
        SplitBillPage(
          repository: _repo(),
          now: _now,
          launcher: FakeLauncher(),
        ),
        'ora-32-split-$mode',
        dark: dark,
      );
    });

    testWidgets('لقطة صفحة المسار $mode', (WidgetTester tester) async {
      await _shoot(
        tester,
        ObligationsHomePage(repository: _repo(), now: _now),
        'ora-obligations-home-$mode',
        dark: dark,
      );
    });
  }
}
