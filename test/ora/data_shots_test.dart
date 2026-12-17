/// لقطات شاشات مسار البيانات: صفحة المسار، والتقارير، والتصدير، والجرد،
/// والدليل، وصف الإعدادات.
///
/// الصور بتتحفظ في `test/failures/ora-data/` — المجلد ده مش متكومّت
/// (`.gitignore` بيستثني `test/failures/`)، والصور بتتاخد كدليل على إن الشاشة
/// بتترسم ببيانات حقيقية. المراجع الرسمية (goldens) بتتولّد على CI زي ما
/// `test/shots/README.md` بيقول، فالمسار ده مابيضيفش مرجع محلي.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/ora/data/ora_bank_directory_page.dart';
import 'package:smart_bank_tracker_egypt/ora/data/ora_data_hub_page.dart';
import 'package:smart_bank_tracker_egypt/ora/data/ora_data_source.dart';
import 'package:smart_bank_tracker_egypt/ora/data/ora_export_page.dart';
import 'package:smart_bank_tracker_egypt/ora/data/ora_file_save.dart';
import 'package:smart_bank_tracker_egypt/ora/data/ora_recon.dart';
import 'package:smart_bank_tracker_egypt/ora/data/ora_recon_page.dart';
import 'package:smart_bank_tracker_egypt/ora/data/ora_reports_page.dart';

import '../shot_helper.dart';
import 'data_fixture.dart';

class _MemoryMetaStore implements OraMetaStore {
  _MemoryMetaStore([String? seed]) {
    if (seed != null) values[kOraReconMetaKey] = seed;
  }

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

Future<void> _shot(WidgetTester tester, String name) async {
  final bool previous = autoUpdateGoldenFiles;
  autoUpdateGoldenFiles = true;
  try {
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../failures/ora-data/$name.png'),
    );
  } finally {
    autoUpdateGoldenFiles = previous;
  }
}

Future<void> _pump(WidgetTester tester, Widget page, {bool dark = false}) async {
  tester.view.physicalSize = const Size(880, 1800);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: harnessTheme(dark ? Brightness.dark : Brightness.light),
    home: page,
  ));
  await tester.pump(const Duration(milliseconds: 50));
  // لوجوهات البنوك صور أصول: بتحتاج وقت حقيقي عشان تتفك وتترسم، وpump لوحده
  // بيرسم البلاطة فاضية.
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAlexandria();
  });

  testWidgets('لقطة: صفحة التقارير والبيانات', (WidgetTester tester) async {
    await _pump(tester, const OraDataHubPage());
    await _shot(tester, 'hub-light');
  });

  testWidgets('لقطة: تقرير فترة بالأرقام', (WidgetTester tester) async {
    await _pump(
      tester,
      OraReportsPage(
        load: () async => _data(),
        saveFile: (OraFileRequest request) async => OraSaveResult.saved,
        now: oraTestNow(),
      ),
    );
    expect(find.byKey(const Key('ora-reports-save-pdf')), findsOneWidget);
    expect(find.text('مفيش حركات في الفترة دي'), findsNothing);
    await _shot(tester, 'reports-light');
  });

  testWidgets('لقطة: تقرير في الثيم الغامق', (WidgetTester tester) async {
    await _pump(
      tester,
      OraReportsPage(
        load: () async => _data(),
        saveFile: (OraFileRequest request) async => OraSaveResult.saved,
        now: oraTestNow(),
      ),
      dark: true,
    );
    await _shot(tester, 'reports-dark');
  });

  testWidgets('لقطة: تصدير البيانات', (WidgetTester tester) async {
    await _pump(
      tester,
      OraExportPage(
        load: () async => _data(),
        saveFile: (OraFileRequest request) async => OraSaveResult.saved,
        now: oraTestNow(),
      ),
    );
    await _shot(tester, 'export-light');
  });

  testWidgets('لقطة: جرد الحساب مع سجل', (WidgetTester tester) async {
    final OraReconEntry entry = buildOraReconEntry(
      account: oraFixtureAccounts().first,
      transactions: oraFixtureTransactions(),
      at: DateTime(2026, 12, 9, 9),
      statementBalance: 9675.50,
      note: 'رسوم بنك',
    );
    final _MemoryMetaStore meta = _MemoryMetaStore(
      OraReconJournal(entries: <OraReconEntry>[entry]).toJson(),
    );
    await _pump(
      tester,
      OraReconPage(
        load: () async => _data(),
        store: OraReconStore(meta),
        now: oraTestNow(),
        useNotifications: false,
      ),
    );
    expect(find.byKey(const Key('ora-recon-due')), findsOneWidget);
    expect(find.byKey(const Key('ora-recon-empty')), findsNothing);
    await _shot(tester, 'recon-light');
  });

  testWidgets('لقطة: دليل البنوك', (WidgetTester tester) async {
    await _pump(tester, const OraBankDirectoryPage());
    expect(find.byKey(const Key('ora-banks-stats')), findsOneWidget);
    await _shot(tester, 'banks-light');
  });

  testWidgets('لقطة: صف الإعدادات', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(880, 400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: harnessTheme(Brightness.light),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Builder(
            builder: (BuildContext context) => ListView(
              children: <Widget>[oraDataSettingsRow(context)],
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(find.byKey(const Key('settings-ora-data')), findsOneWidget);
    await _shot(tester, 'settings-row-light');
    expect(Directory('test/failures').existsSync(), isTrue);
  });
}
