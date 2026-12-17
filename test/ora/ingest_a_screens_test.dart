// شاشات المسار: بتترسم وتتجرّب من غير قاعدة ولا شبكة، وبتطلّع لقطة لكل شاشة.
//
// اللقطات بتتكتب في docs/ora-ingest-a، والاختبار بيفشل لو اللقطة ما اتكتبتش —
// عشان «فيه صورة» تبقى حاجة بتتأكد، مش وعد.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/ora/ingest_a/add_entry_screen.dart';
import 'package:smart_bank_tracker_egypt/ora/ingest_a/hub_screen.dart';
import 'package:smart_bank_tracker_egypt/ora/ingest_a/import_screen.dart';
import 'package:smart_bank_tracker_egypt/ora/ingest_a/ledger_writer.dart';
import 'package:smart_bank_tracker_egypt/ora/ingest_a/offline_queue.dart';
import 'package:smart_bank_tracker_egypt/ora/ingest_a/queue_screen.dart';

import '../shot_helper.dart';

/// طابور في الذاكرة: الاختبار مش بيقيس الملفات، فمش محتاج IO حقيقي جوه
/// الساعة الوهمية بتاعة flutter_test.
class _MemoryQueue implements OfflineEntryQueue {
  _MemoryQueue({this.clock = const Duration(days: 0)});

  final Duration clock;
  final List<QueuedEntry> entries = <QueuedEntry>[];
  int _sequence = 0;

  DateTime get _now => DateTime(2026, 12, 17, 15).add(clock);

  @override
  Future<QueuedEntry> add(Map<String, Object?> draft) async {
    final QueuedEntry entry = QueuedEntry(
      id: 'q${_sequence++}',
      capturedAt: _now,
      draft: Map<String, Object?>.from(draft),
    );
    entries.add(entry);
    return entry;
  }

  @override
  Future<List<QueuedEntry>> all() async => List<QueuedEntry>.of(entries);

  @override
  Future<List<QueuedEntry>> pending() async {
    final DateTime now = _now;
    return entries
        .where((QueuedEntry entry) => entry.expiresAt.isAfter(now))
        .toList();
  }

  @override
  Future<void> remove(String id) async {
    entries.removeWhere((QueuedEntry entry) => entry.id == id);
  }

  @override
  Future<QueuePurge> purgeExpired() async => const QueuePurge();
}

class _FakeLedger implements OraLedger {
  final List<LedgerEntry> written = <LedgerEntry>[];
  LedgerResult? result;

  @override
  Future<LedgerResult> write(LedgerEntry entry) async {
    written.add(entry);
    return result ?? LedgerResult(transactionId: written.length);
  }
}

const String kCibCardMessage =
    'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.';

const String kStatementCsv = 'التاريخ,المبلغ,الوصف\n'
    '2026-12-01,-250.00,CARREFOUR EGYPT\n'
    '02/12/2026,-80.00,قهوة\n'
    '03/12/2026,-120.00,بنزين\n'
    '05/12/2026,12000,مرتب شهر ديسمبر\n'
    '07/12/2026,مش مبلغ,سطر مش مفهوم\n';

/// الزمن الحقيقي مطلوب هنا: الشاشات بتقرا وتكتب ملفات (الطابور)، وقراءة
/// الملفات مش بتحصل في الساعة الوهمية بتاعة الاختبار.
Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (int i = 0; i < frames; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 40));
    drainPlatformExceptions(tester);
  }
}

void _sizeToDevice(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

/// نفس الهارنس، بس بحدّ رسم معروف عشان اللقطة تتقري من الشجرة نفسها.
final GlobalKey _shotKey = GlobalKey();

Widget _shotHarness(Widget child) => RepaintBoundary(
      key: _shotKey,
      child: _harness(child),
    );

Widget _harness(Widget child) => MaterialApp(
      theme: harnessTheme(Brightness.light),
      home: child,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAlexandria();
    // أيقونات مادة (زي سهم القايمة المنسدلة) وأيقونات النظام: من كاش فلاتر،
    // زي باقي هارنسات اللقطات في المشروع.
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    for (final MapEntry<String, String> font in <String, String>{
      'MaterialIcons':
          '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      'Roboto': '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    }.entries) {
      final File file = File(font.value);
      if (!file.existsSync()) continue;
      final FontLoader loader = FontLoader(font.key)
        ..addFont(Future<ByteData>.value(ByteData.view(
            Uint8List.fromList(file.readAsBytesSync()).buffer)));
      await loader.load();
    }
    for (final String name in <String>[
      'dev.fluttercommunity.plus/connectivity',
      'dev.fluttercommunity.plus/connectivity_status',
      'dev.fluttercommunity.plus/connectivity_plus',
      'flutter.baseflow.com/permissions/methods',
      'miguelruivo.flutter.plugins.filepicker',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (MethodCall call) async => null);
    }
  });

  group('شاشة إضافة حركة', () {
    testWidgets('الآلة الحاسبة بتحسب في الخانة قبل الحفظ', (WidgetTester tester) async {
      _sizeToDevice(tester);
      final Directory dir = Directory.systemTemp.createTempSync('ora_add_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final _MemoryQueue queue = _MemoryQueue();
      await tester.pumpWidget(_harness(OraAddEntryScreen(
        ledger: _FakeLedger(),
        queue: queue,
        now: () => DateTime(2026, 12, 17, 15),
        isOnline: () async => true,
        loadAccounts: () async => <Map<String, dynamic>>[],
      )));
      await _settle(tester);

      await tester.enterText(find.byKey(const Key('ora-add-amount')), '120+35');
      await _settle(tester, frames: 2);
      expect(find.text('= 155.00 ج.م'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ora-add-apply')));
      await _settle(tester, frames: 2);
      final TextField field = tester
          .widget<TextField>(find.byKey(const Key('ora-add-amount')));
      expect(field.controller!.text, '155');
    });

    testWidgets('الحفظ بيسجل الناتج ويسيب الطابور فاضي',
        (WidgetTester tester) async {
      _sizeToDevice(tester);
      final Directory dir = Directory.systemTemp.createTempSync('ora_add_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final _MemoryQueue queue = _MemoryQueue();
      final _FakeLedger ledger = _FakeLedger();
      await tester.pumpWidget(_harness(Scaffold(
        body: Builder(
          builder: (BuildContext context) => Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (BuildContext _) => OraAddEntryScreen(
                    ledger: ledger,
                    queue: queue,
                    now: () => DateTime(2026, 12, 17, 15),
                    isOnline: () async => true,
                    loadAccounts: () async => <Map<String, dynamic>>[],
                  ),
                ),
              ),
              child: const Text('افتح'),
            ),
          ),
        ),
      )));
      await tester.tap(find.text('افتح'));
      await _settle(tester, frames: 8);

      await tester.enterText(find.byKey(const Key('ora-add-amount')), '120+35');
      await tester.enterText(
          find.byKey(const Key('ora-add-title')), 'CARREFOUR');
      await _settle(tester, frames: 2);
      await tester.tap(find.byKey(const Key('ora-add-save')));
      await _settle(tester, frames: 8);

      expect(ledger.written.single.amount, 155);
      expect(ledger.written.single.title, 'CARREFOUR');
      expect(await queue.pending(), isEmpty);
      expect(find.text('افتح'), findsOneWidget);
    });

    testWidgets('لصق رسالة بيقراها ويملا الخانة', (WidgetTester tester) async {
      _sizeToDevice(tester);
      final Directory dir = Directory.systemTemp.createTempSync('ora_add_');
      addTearDown(() => dir.deleteSync(recursive: true));
      await tester.pumpWidget(_harness(OraAddEntryScreen(
        ledger: _FakeLedger(),
        queue: _MemoryQueue(),
        now: () => DateTime(2026, 12, 17, 15),
        isOnline: () async => true,
        loadAccounts: () async => <Map<String, dynamic>>[],
      )));
      await _settle(tester);

      await tester.tap(find.byKey(const Key('ora-add-paste')));
      await _settle(tester, frames: 8);
      await tester.enterText(
          find.byKey(const Key('ora-paste-input')), kCibCardMessage);
      await tester.tap(find.byKey(const Key('ora-paste-read')));
      await _settle(tester, frames: 4);

      expect(find.text('اللي فهمناه'), findsOneWidget);
      expect(find.text('1,240.50 ج.م'), findsOneWidget);
      expect(find.text('CARREFOUR EGYPT'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ora-paste-use')));
      await _settle(tester, frames: 8);

      final TextField amount = tester
          .widget<TextField>(find.byKey(const Key('ora-add-amount')));
      expect(amount.controller!.text, '1240.50');
      final TextField title =
          tester.widget<TextField>(find.byKey(const Key('ora-add-title')));
      expect(title.controller!.text, 'CARREFOUR EGYPT');
    });

    testWidgets('رسالة مش مفهومة بتقول السبب مش رقم', (WidgetTester tester) async {
      _sizeToDevice(tester);
      final Directory dir = Directory.systemTemp.createTempSync('ora_add_');
      addTearDown(() => dir.deleteSync(recursive: true));
      await tester.pumpWidget(_harness(OraAddEntryScreen(
        ledger: _FakeLedger(),
        queue: _MemoryQueue(),
        now: () => DateTime(2026, 12, 17, 15),
        isOnline: () async => true,
        loadAccounts: () async => <Map<String, dynamic>>[],
      )));
      await _settle(tester);

      await tester.tap(find.byKey(const Key('ora-add-paste')));
      await _settle(tester, frames: 8);
      await tester.enterText(find.byKey(const Key('ora-paste-input')),
          'رمز التحقق الخاص بك هو 482913. لا تشارك الرمز مع أي شخص.');
      await tester.tap(find.byKey(const Key('ora-paste-read')));
      await _settle(tester, frames: 4);

      expect(find.textContaining('المحلّل مقدرش يقرا حركة'), findsOneWidget);
      expect(find.byKey(const Key('ora-paste-use')), findsNothing);
    });
  });

  group('شاشة استيراد كشف حساب', () {
    testWidgets('بتعرض معاينة وبتسجل اللي اتقرا', (WidgetTester tester) async {
      _sizeToDevice(tester);
      final Directory dir = Directory.systemTemp.createTempSync('ora_csv_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final _FakeLedger ledger = _FakeLedger();
      await tester.pumpWidget(_harness(OraStatementImportScreen(
        pickFile: () async =>
            const OraPickedFile(name: 'statement.csv', text: kStatementCsv),
        ledger: ledger,
        queue: _MemoryQueue(),
        now: () => DateTime(2026, 12, 17, 15),
      )));
      await _settle(tester);

      await tester.tap(find.byKey(const Key('ora-import-pick')));
      await _settle(tester, frames: 8);

      expect(find.text('4 سطور'), findsOneWidget);
      expect(find.text('سطر واحد'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('ora-import-save')),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await _settle(tester, frames: 3);
      expect(find.textContaining('مفيش مبلغ مفهوم'), findsOneWidget);
      await tester.tap(find.byKey(const Key('ora-import-save')));
      await _settle(tester, frames: 12);

      expect(ledger.written.length, 4);
      expect(find.textContaining('اتسجل 4'), findsOneWidget);
      expect(ledger.written.first.categoryId, isNotEmpty);
    });

    testWidgets('PDF والصورة ليهم سبب مكتوب', (WidgetTester tester) async {
      _sizeToDevice(tester);
      await tester.pumpWidget(_harness(OraStatementImportScreen(
        pickFile: () async => null,
        queue: _MemoryQueue(),
      )));
      await _settle(tester);
      expect(find.text('PDF'), findsOneWidget);
      expect(find.text('صورة الكشف'), findsOneWidget);
      expect(find.textContaining('مكتبة تقرا نصوص الملفات'), findsOneWidget);
      expect(find.textContaining('قارئ نصوص على الجهاز'), findsOneWidget);
    });
  });

  group('شاشة الإدخالات المنتظرة', () {
    testWidgets('بتوري اللي في الطابور وبتزامنه', (WidgetTester tester) async {
      _sizeToDevice(tester);
      final Directory dir = Directory.systemTemp.createTempSync('ora_queue_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final DateTime clock = DateTime(2026, 12, 17, 15);
      final _MemoryQueue queue = _MemoryQueue();
      await queue.add(LedgerEntry(
        title: 'CARREFOUR',
        type: 'debit',
        amount: 250,
        categoryId: 'food',
        date: DateTime(2026, 12, 17, 12),
        sourceLabel: 'paste',
        dedupeKey: 'k1',
      ).toJson());
      final _FakeLedger ledger = _FakeLedger();

      await tester.pumpWidget(_harness(OraQueueScreen(
        queue: queue,
        ledger: ledger,
        now: () => clock,
      )));
      await _settle(tester, frames: 8);

      expect(find.text('CARREFOUR'), findsOneWidget);
      expect(find.textContaining('باقي 7 أيام'), findsOneWidget);
      expect(find.textContaining('من رسالة بنك'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ora-queue-sync')));
      await _settle(tester, frames: 12);

      expect(ledger.written.length, 1);
      expect(find.textContaining('اتسجل 1'), findsOneWidget);
      expect(await queue.pending(), isEmpty);
    });
  });

  group('شاشة استقبال المدخلات', () {
    testWidgets('فيها التلات مداخل', (WidgetTester tester) async {
      _sizeToDevice(tester);
      await tester.pumpWidget(_harness(const OraIngestHubScreen()));
      await _settle(tester);
      expect(find.text('إضافة حركة'), findsOneWidget);
      expect(find.text('استيراد كشف حساب'), findsOneWidget);
      expect(find.text('الإدخالات المنتظرة'), findsOneWidget);
    });
  });

  group('لقطات الشاشات', () {
    setUp(() {
      Directory('docs/ora-ingest-a').createSync(recursive: true);
    });

    Future<void> shoot(WidgetTester tester, String name) async {
      // المقاس بيتظبط قبل الرسم، والرسم بياخد دورة كاملة قبل القراية.
      await tester.pump();
      final RenderRepaintBoundary boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(_shotKey),
      );
      expect(boundary.debugNeedsPaint, isFalse,
          reason: 'الشجرة محتاجة رسم تاني قبل لقطة $name');
      final ui.Image image =
          (await tester.runAsync(() => boundary.toImage(pixelRatio: 2.625)))!;
      final ByteData? bytes = await tester.runAsync<ByteData?>(
          () => image.toByteData(format: ui.ImageByteFormat.png));
      final File written = File('docs/ora-ingest-a/$name.png');
      written.writeAsBytesSync(bytes!.buffer.asUint8List());
      expect(written.existsSync(), isTrue, reason: 'اللقطة $name ما اتكتبتش');
      expect(written.lengthSync(), greaterThan(10000),
          reason: 'اللقطة $name فاضية أو مش مرسومة');
    }

    testWidgets('لقطة ١: استقبال المدخلات', (WidgetTester tester) async {
      _sizeToDevice(tester);
      await tester.pumpWidget(_shotHarness(const OraIngestHubScreen()));
      await _settle(tester);
      await shoot(tester, '01-hub');
    });

    testWidgets('لقطة ٢: خانة المبلغ بالآلة الحاسبة', (WidgetTester tester) async {
      _sizeToDevice(tester);
      await tester.pumpWidget(_shotHarness(OraAddEntryScreen(
        ledger: _FakeLedger(),
        queue: _MemoryQueue(),
        now: () => DateTime(2026, 12, 17, 15),
        isOnline: () async => true,
        loadAccounts: () async => <Map<String, dynamic>>[],
      )));
      await _settle(tester);
      await tester.enterText(find.byKey(const Key('ora-add-amount')), '120+35');
      await tester.enterText(find.byKey(const Key('ora-add-title')), 'CARREFOUR');
      await _settle(tester, frames: 3);
      await shoot(tester, '02-add-calculator');
    });

    testWidgets('لقطة ٣: قراية رسالة ملصوقة', (WidgetTester tester) async {
      _sizeToDevice(tester);
      await tester.pumpWidget(_shotHarness(OraAddEntryScreen(
        ledger: _FakeLedger(),
        queue: _MemoryQueue(),
        now: () => DateTime(2026, 12, 17, 15),
        isOnline: () async => true,
        loadAccounts: () async => <Map<String, dynamic>>[],
      )));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('ora-add-paste')));
      await _settle(tester, frames: 8);
      await tester.enterText(
          find.byKey(const Key('ora-paste-input')), kCibCardMessage);
      await tester.tap(find.byKey(const Key('ora-paste-read')));
      await _settle(tester, frames: 6);
      await shoot(tester, '03-paste-reading');
    });

    testWidgets('لقطة ٤: معاينة كشف الحساب', (WidgetTester tester) async {
      _sizeToDevice(tester);
      await tester.pumpWidget(_shotHarness(OraStatementImportScreen(
        pickFile: () async =>
            const OraPickedFile(name: 'statement.csv', text: kStatementCsv),
        ledger: _FakeLedger(),
        queue: _MemoryQueue(),
        now: () => DateTime(2026, 12, 17, 15),
      )));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('ora-import-pick')));
      await _settle(tester, frames: 8);
      await shoot(tester, '04-import-preview');
    });

    testWidgets('لقطة ٥: الإدخالات المنتظرة', (WidgetTester tester) async {
      _sizeToDevice(tester);
      final Directory dir = Directory.systemTemp.createTempSync('ora_shot_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final DateTime clock = DateTime(2026, 12, 17, 15);
      final _MemoryQueue queue = _MemoryQueue();
      await queue.add(LedgerEntry(
        title: 'CARREFOUR',
        type: 'debit',
        amount: 250,
        categoryId: 'food',
        date: DateTime(2026, 12, 17, 12),
        sourceLabel: 'paste',
        dedupeKey: 'k1',
      ).toJson());
      await queue.add(LedgerEntry(
        title: 'مرتب شهر ديسمبر',
        type: 'credit',
        amount: 12000,
        categoryId: 'income',
        date: DateTime(2026, 12, 17, 12),
        sourceLabel: 'csv',
        dedupeKey: 'k2',
      ).toJson());
      await tester.pumpWidget(_shotHarness(OraQueueScreen(
        queue: queue,
        ledger: _FakeLedger(),
        now: () => clock,
      )));
      await _settle(tester, frames: 8);
      await shoot(tester, '05-queue');
    });

    testWidgets('لقطة ٦: خانة التاريخ بتعرض عربي وبتاخد أرقام',
        (WidgetTester tester) async {
      _sizeToDevice(tester);
      await tester.pumpWidget(_shotHarness(OraAddEntryScreen(
        ledger: _FakeLedger(),
        queue: _MemoryQueue(),
        now: () => DateTime(2026, 12, 17, 15),
        isOnline: () async => true,
        loadAccounts: () async => <Map<String, dynamic>>[],
      )));
      await _settle(tester);
      // المنتقي بيكتب التاريخ بصيغة القراية.
      expect(find.text('17 ديسمبر 2026'), findsOneWidget);
      await shoot(tester, '06-add-date-filled');

      // بيكتب أرقامه بنفسه: سنة/شهر/يوم بتتقري، واللي كتبه بيفضل زي ما هو.
      await tester.enterText(
          find.byKey(const Key('ora-add-date-field')), '2026-12-05');
      await _settle(tester, frames: 3);
      await shoot(tester, '07-add-date-typed');

      // ملتبس: بنقول مش واضح بدل ما نقلب الترتيب.
      await tester.enterText(
          find.byKey(const Key('ora-add-date-field')), '12/13/2026');
      await _settle(tester, frames: 3);
      expect(find.textContaining('مش واضح'), findsOneWidget);
      await shoot(tester, '08-add-date-ambiguous');
    });
  });
}
