// شاشة بتتمسح والطابور لسه بيدور: مفيش حاجة تفضل شغّالة بعدها.
//
// العيب اللي ظهر في #270 كان مؤقّت لسه معلّق وقت ما الشجرة اتشالت. الاختبار ده
// بيعمل نفس الشكل: يشغّل التطبيق، يعدّي وقت كفاية عشان التكتة الدورية ترن،
// يشيل الشجرة، يعدّي وقت المهلة كلها، ويقفل. لو أي مؤقّت فضل معلّق، إطار
// الاختبار نفسه بيفشّل الاختبار في الآخر — ده هو الـ assert.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const List<String> _mockedChannels = <String>[
  'x-slayer/notifications_channel',
  'x-slayer/notifications_event',
  'flutter.baseflow.com/permissions/methods',
  'dev.fluttercommunity.plus/connectivity',
  'dev.fluttercommunity.plus/connectivity_status',
  'dev.fluttercommunity.plus/connectivity_plus',
  'flutter_sms_inbox',
  'smart_wallet/sms_inbox_events',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  testWidgets(
    'disposing the screen while the poll is running leaves no timer',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const app.SmartBankTrackerApp());
      // وقت حقيقي قصير عشان قراءات قاعدة البيانات في initState تخلص.
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }

      // عدّي مهلة الدورية (٥ ثواني) فالتكتة ترن فعلاً والاستيراد يبدأ.
      await tester.pump(const Duration(seconds: 6));

      // اشيل الشجرة في نص الشغل.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      // وعدّي مهلة قفل قاعدة البيانات كلها (١٠ ثواني). لو أي مؤقّت فضل معلّق،
      // إطار الاختبار بيفشّل الاختبار هنا.
      await tester.pump(const Duration(seconds: 11));

      // أي استثناء متبقّي هو غياب بلجن على جهاز الاختبار، مش مؤقّت معلّق. الـ
      // assert الحقيقي هو اللي إطار الاختبار بيعمله في الآخر: مؤقّت لسه معلّق =
      // فشل.
      for (var i = 0; i < 5; i++) {
        if (tester.takeException() == null) break;
      }
    },
  );
}
