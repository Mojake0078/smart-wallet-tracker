/// الشاشات نفسها: الضغط على الأزرار بيعمل إيه، والحوارات، والبحث.
///
/// الاختبارات دي بتشتغل بالبيانات المحقونة (مفيش قاعدة بيانات)، وبتتحقق من
/// اللي بيوصل للمستخدم: الملف اللي بيتطلب حفظه، والرسالة اللي بتظهر، والفرق
/// اللي بيتسجّل — مش بس إن الصفحة بتترسم.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/bank_directory_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/data_source.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/export_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/file_save.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/recon.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/recon_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/report_model.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/reports_page.dart';

import '../shot_helper.dart';
import 'data_fixture.dart';

class _MemoryMetaStore implements OraMetaStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> readMeta(String key) async => values[key];

  @override
  Future<void> writeMeta(String key, String value) async => values[key] = value;
}

OraData _data() => OraData(
  transactions: oraFixtureTransactions(),
  accounts: oraFixtureAccounts(),
);

/// سطح أكبر من الافتراضي: الشاشات دي طويلة (كروت فوق بعض)، والأزرار تحت
/// الخط في مقاس 800×600، فالضغط عليها كان بيقع بره الشاشة.
void _sizeSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(880, 1900);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

Widget _app(Widget page) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar'),
  supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  theme: harnessTheme(Brightness.light),
  home: page,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAlexandria();
  });

  group('شاشة التقارير', () {
    testWidgets('زر PDF بيجهّز ملف ويسلّمه للحفظ', (WidgetTester tester) async {
      final List<OraFileRequest> saved = <OraFileRequest>[];
      _sizeSurface(tester);
      await tester.pumpWidget(
        _app(
          OraReportsPage(
            load: () async => _data(),
            now: oraTestNow(),
            buildPdf: (OraPeriodReport report) async =>
                Uint8List.fromList(utf8.encode('%PDF-1.4 fake')),
            saveFile: (OraFileRequest request) async {
              saved.add(request);
              return OraSaveResult.saved;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('5,000.00'), findsOneWidget);
      await tester.tap(find.byKey(const Key('ora-reports-save-pdf')));
      await tester.pumpAndSettle();

      expect(saved.length, 1);
      expect(saved.single.fileName, endsWith('.pdf'));
      expect(saved.single.mimeType, 'application/pdf');
      expect(saved.single.bytes, isNotEmpty);
      expect(find.textContaining('التطبيق مابعتش حاجة'), findsOneWidget);
    });

    testWidgets('زر إكسل بيطلّع ملف xlsx', (WidgetTester tester) async {
      final List<OraFileRequest> saved = <OraFileRequest>[];
      _sizeSurface(tester);
      await tester.pumpWidget(
        _app(
          OraReportsPage(
            load: () async => _data(),
            now: oraTestNow(),
            saveFile: (OraFileRequest request) async {
              saved.add(request);
              return OraSaveResult.saved;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ora-reports-save-xlsx')));
      await tester.pumpAndSettle();

      expect(saved.single.fileName, endsWith('.xlsx'));
      expect(saved.single.bytes.sublist(0, 2), <int>[0x50, 0x4B]);
    });

    testWidgets('فترة فاضية: مفيش ملف، والزر مقفول', (
      WidgetTester tester,
    ) async {
      int saves = 0;
      _sizeSurface(tester);
      await tester.pumpWidget(
        _app(
          OraReportsPage(
            load: () async => const OraData.empty(),
            now: oraTestNow(),
            saveFile: (OraFileRequest request) async {
              saves++;
              return OraSaveResult.saved;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ora-reports-empty')), findsOneWidget);
      final FilledButton pdf = tester.widget<FilledButton>(
        find.byKey(const Key('ora-reports-save-pdf')),
      );
      expect(pdf.onPressed, isNull);
      expect(saves, 0);
    });
  });

  group('شاشة التصدير', () {
    testWidgets('CSV بيتطلب حفظه ومحتواه فيه الحركات', (
      WidgetTester tester,
    ) async {
      final List<OraFileRequest> saved = <OraFileRequest>[];
      _sizeSurface(tester);
      await tester.pumpWidget(
        _app(
          OraExportPage(
            load: () async => _data(),
            now: oraTestNow(),
            saveFile: (OraFileRequest request) async {
              saved.add(request);
              return OraSaveResult.saved;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('9'), findsWidgets);
      await tester.tap(find.byKey(const Key('ora-export-csv')));
      await tester.pumpAndSettle();

      expect(saved.single.fileName, endsWith('.csv'));
      // علامة الترميز بايتات في أول الملف: `utf8.decode` بيشيلها من النص،
      // فبنشوفها في البايتات نفسها.
      expect(saved.single.bytes.sublist(0, 3), <int>[0xEF, 0xBB, 0xBF]);
      final String csv = utf8.decode(saved.single.bytes);
      expect(csv, contains('التاريخ'));
      expect(csv, contains('سوبر ماركت'));
      expect(csv, contains('2026-12-02 10:15'));
    });

    testWidgets('اختيار فترة بيغيّر عدد الصفوف', (WidgetTester tester) async {
      final List<OraFileRequest> saved = <OraFileRequest>[];
      _sizeSurface(tester);
      await tester.pumpWidget(
        _app(
          OraExportPage(
            load: () async => _data(),
            now: oraTestNow(),
            saveFile: (OraFileRequest request) async {
              saved.add(request);
              return OraSaveResult.saved;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('ora-export-scope-lastMonth')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ora-export-csv')));
      await tester.pumpAndSettle();

      final String csv = utf8.decode(saved.single.bytes);
      // نوفمبر فيه حركة واحدة بس في البيانات التجريبية.
      expect(csv.contains('مشتريات نوفمبر'), isTrue);
      expect(csv.contains('سوبر ماركت'), isFalse);
    });
  });

  group('شاشة الجرد', () {
    testWidgets('كتابة رصيد مختلف بتسجّل فرق وبتحكي اللي مش معروف', (
      WidgetTester tester,
    ) async {
      final _MemoryMetaStore meta = _MemoryMetaStore();
      _sizeSurface(tester);
      await tester.pumpWidget(
        _app(
          OraReconPage(
            load: () async => _data(),
            store: OraReconStore(meta),
            now: oraTestNow(),
            useNotifications: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ora-recon-empty')), findsOneWidget);
      await tester.tap(find.byKey(const Key('ora-recon-run-1')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ora-recon-statement')),
        '9,675.50',
      );
      await tester.enterText(
        find.byKey(const Key('ora-recon-note')),
        'رسوم بنك',
      );
      await tester.tap(find.byKey(const Key('ora-recon-confirm')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ora-recon-result')), findsOneWidget);
      expect(find.text('في فرق مسجّل'), findsOneWidget);
      expect(find.textContaining('مش متفسّر'), findsWidgets);
      expect(find.textContaining('مابيعدّلش الرصيد'), findsWidgets);

      final OraReconJournal journal = await OraReconStore(meta).load();
      expect(journal.entries.length, 1);
      expect(journal.entries.single.statementBalance, 9675.50);
      expect(journal.entries.single.appBalance, 9700);
      expect(journal.entries.single.note, 'رسوم بنك');
      expect(journal.entries.single.verdict, OraReconVerdict.difference);
    });

    testWidgets('رقم مش مفهوم بيترفض ومفيش صورة بتتسجل', (
      WidgetTester tester,
    ) async {
      final _MemoryMetaStore meta = _MemoryMetaStore();
      _sizeSurface(tester);
      await tester.pumpWidget(
        _app(
          OraReconPage(
            load: () async => _data(),
            store: OraReconStore(meta),
            now: oraTestNow(),
            useNotifications: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ora-recon-run-1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('ora-recon-statement')),
        'مش رقم',
      );
      await tester.tap(find.byKey(const Key('ora-recon-confirm')));
      await tester.pumpAndSettle();

      expect(find.textContaining('مش مفهوم'), findsOneWidget);
      expect((await OraReconStore(meta).load()).entries, isEmpty);
    });

    testWidgets('تغيير التذكير بيتحفظ', (WidgetTester tester) async {
      final _MemoryMetaStore meta = _MemoryMetaStore();
      _sizeSurface(tester);
      await tester.pumpWidget(
        _app(
          OraReconPage(
            load: () async => _data(),
            store: OraReconStore(meta),
            now: oraTestNow(),
            useNotifications: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ora-recon-cadence-monthly')));
      await tester.pumpAndSettle();
      expect(
        (await OraReconStore(meta).load()).cadence,
        OraReconCadence.monthly,
      );
    });
  });

  group('دليل البنوك', () {
    testWidgets('البحث بيفلتر القايمة', (WidgetTester tester) async {
      _sizeSurface(tester);
      await tester.pumpWidget(_app(const OraBankDirectoryPage()));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('ora-banks-search')),
        'الراجحي',
      );
      await tester.pumpAndSettle();
      expect(find.text('مصرف الراجحي'), findsOneWidget);
      expect(find.text('بنك ظفار'), findsNothing);
    });

    testWidgets('تصفية الدولة بتعرض بنوكها وبس', (WidgetTester tester) async {
      _sizeSurface(tester);
      await tester.pumpWidget(_app(const OraBankDirectoryPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ora-banks-country-KW')));
      await tester.pumpAndSettle();
      expect(find.text('بنك الكويت الوطني'), findsOneWidget);
      expect(find.text('بنك ظفار'), findsNothing);
    });

    testWidgets('بحث مفيش عليه نتيجة بيقول كده', (WidgetTester tester) async {
      _sizeSurface(tester);
      await tester.pumpWidget(_app(const OraBankDirectoryPage()));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('ora-banks-search')), 'زززز');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ora-banks-empty')), findsOneWidget);
    });
  });
}
