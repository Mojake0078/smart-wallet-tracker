// إعداد التأكيد قبل الحفظ السريع: افتراضيًا مفعّل، والمستخدم بيقفله بنفسه،
// والإعداد اللي بيتكتب هو نفسه اللي الجانب الأندرويدي بيقراه.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_bridge.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_settings_row.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_store.dart';

class _FakeBridge implements SurfaceBridge {
  _FakeBridge({this.pinOpens = true});

  bool pinOpens;
  int refreshes = 0;
  int pins = 0;

  @override
  Future<void> refreshWidgets() async => refreshes++;

  @override
  Future<bool> requestPinWidget() async {
    pins++;
    return pinOpens;
  }
}

void main() {
  late Directory dir;
  late SurfaceFiles files;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ora_settings_');
    files = SurfaceFiles(dir);
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  group('الإعداد', () {
    test('التأكيد مفعّل قبل أي إعداد محفوظ', () async {
      expect((await files.readSettings()).confirmBeforeSave, isTrue);
    });

    test('اللي بيتكتب بيتقرا زي ما هو', () async {
      await files.writeSettings(
        const SurfaceSettings(confirmBeforeSave: false),
      );
      expect((await files.readSettings()).confirmBeforeSave, isFalse);
      await files.writeSettings(const SurfaceSettings(confirmBeforeSave: true));
      expect((await files.readSettings()).confirmBeforeSave, isTrue);
    });

    test('ملف مكسور بيرجع التأكيد مفعّل بدل ما يسيبه من غير سؤال', () async {
      await dir.create(recursive: true);
      await files.settingsFile.writeAsString('{"confirm_before_save": fal');
      expect((await files.readSettings()).confirmBeforeSave, isTrue);
    });
  });

  group('الصف في الإعدادات', () {
    /// بتبني الصفوف وتستنى قراءة الملف من القرص قبل ما تحكم على الشاشة.
    Future<_FakeBridge> pumpRows(
      WidgetTester tester, {
      bool pinOpens = true,
    }) async {
      final _FakeBridge bridge = _FakeBridge(pinOpens: pinOpens);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: <Widget>[
                OraSurfaceSettingsRows(files: files, bridge: bridge),
              ],
            ),
          ),
        ),
      );
      await settleDiskWork(tester);
      return bridge;
    }

    testWidgets('بيعرض الصفين بالعربي من غير أي اسم داخلي', (
      WidgetTester tester,
    ) async {
      await pumpRows(tester);

      expect(find.text('تأكيد البصمة قبل الحفظ السريع'), findsOneWidget);
      expect(find.text('أضف ودجت محفظتي للشاشة الرئيسية'), findsOneWidget);

      final Iterable<String> visible = tester
          .widgetList<Text>(find.byType(Text))
          .map((Text t) => t.data ?? '')
          .where((String s) => s.isNotEmpty);
      expect(visible, isNotEmpty);
      for (final String text in visible) {
        expect(RegExp('[A-Za-z]').hasMatch(text), isFalse, reason: text);
        expect(RegExp('[٠-٩۰-۹]').hasMatch(text), isFalse, reason: text);
      }
    });

    testWidgets('قفل التأكيد بيتحفظ في ملف الإعداد', (
      WidgetTester tester,
    ) async {
      final _FakeBridge bridge = await pumpRows(tester);
      expect(await confirmOnDisk(tester, files), isTrue);

      await tester.tap(find.byKey(const Key('ora-surface-confirm-switch')));
      await settleDiskWork(tester);

      expect(await confirmOnDisk(tester, files), isFalse);
      expect(find.text('الحفظ من الودجت بيمشي من غير سؤال'), findsOneWidget);
      // الإعداد اتغيّر، فالودجت بياخد العلم الجديد حالاً.
      //
      // الكتابة على القرص والنداء على الودجت حقيقيين (برّه زون الـfake
      // async)، و`settleDiskWork` وقت ثابت (~٦٠ مللي). تحت حمل الـCI
      // الكتابة بتاخد أكتر من كده: في الرن 50507890740 وصل هنا و
      // `refreshes` لسه صفر، ونفس الكوميت عدّى في الرن 50504794330.
      // فبنستنى الشرط بحد أقصى بدل ما نفترض إن الوقت الثابت كفاية.
      await waitForDisk(
        tester,
        () => bridge.refreshes > 0,
        what: 'the widget refresh after saving the setting',
      );
    });

    testWidgets('سطر الإضافة بيطلب تثبيت الودجت، ولو مش متاح بيقول السبب', (
      WidgetTester tester,
    ) async {
      final _FakeBridge bridge = await pumpRows(tester, pinOpens: false);

      await tester.tap(find.byKey(const Key('ora-surface-pin')));
      await settleDiskWork(tester);
      await waitForDisk(
        tester,
        () => bridge.pins > 0,
        what: 'the pin request after saving the setting',
      );

      expect(bridge.pins, 1);
      final Text notice = tester.widget<Text>(
        find.byKey(const Key('ora-surface-notice')),
      );
      expect(notice.data, contains('الشاشة الرئيسية'));
      expect(RegExp('[A-Za-z]').hasMatch(notice.data!), isFalse);
    });
  });
}

/// قراءة الملف من القرص جوه اختبار ويدجت لازم تعدي على `runAsync`:
/// برّاه حلقة الأحداث بتاعة الاختبار مابتوصّلش إشعارات القرص الحقيقية.
Future<bool> confirmOnDisk(WidgetTester tester, SurfaceFiles files) async {
  final SurfaceSettings settings = (await tester.runAsync(
    () => files.readSettings(),
  ))!;
  return settings.confirmBeforeSave;
}

/// بتسيب حلقة الأحداث تشتغل شوية (قراءة/كتابة ملف حقيقية) وبعدين بتبني.
///
/// `pumpAndSettle` لوحده مابيستناش شغل القرص: لو مفيش إطار متجدول بيرجع
/// على طول، والصفحة بتفضل في حالة التحميل. وبنبضّ عدد إطارات ثابت بدل
/// `pumpAndSettle` عشان ما نستناش حركة مابتنتهيش.
/// بيستنى شرط بيعتمد على شغل قرص حقيقي، بحد أقصى، بدل وقت ثابت.
///
/// نفس فكرة `settleDiskWork` بس بتخرج أول ما الشرط يتحقق، فاختبار مش بيفشل
/// لأن الجهاز كان مشغول.
Future<void> waitForDisk(
  WidgetTester tester,
  bool Function() condition, {
  required String what,
  Duration timeout = const Duration(seconds: 5),
}) async {
  final Stopwatch watch = Stopwatch()..start();
  while (watch.elapsed < timeout) {
    if (condition()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail('timed out after ${timeout.inSeconds}s waiting for $what');
}

Future<void> settleDiskWork(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}
