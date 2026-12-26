// اسم المستخدم: التحية، والتخزين، وسؤال أول فتح، والتعديل من الإعدادات.
//
// التلاتة اللي بيطلبهم القرار: اسم فاضي، اسم محفوظ، ومسح الاسم. أول واحدة
// وضابط التحية بيتختبروا من غير واجهة، والتلاتة مع بعض من جوه التطبيق نفسه
// (نفس الشجرة اللي بتتبني على الجهاز، مش نسخة منها).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_lock.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/user_name.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';
import 'shot_helper.dart';

/// مخزن في الذاكرة: بيختبر التخزين من غير قاعدة ولا واجهة.
class _MemoryStore implements LockKeyValueStore {
  final Map<String, String> rows = <String, String>{};

  @override
  Future<String?> readMeta(String key) async => rows[key];

  @override
  Future<void> writeMeta(String key, String value) async => rows[key] = value;
}

/// نفس القنوات اللي لقطات الشاشة بتحاكيها: التطبيق بيسأل المنصة عنها في
/// الفتح، ومن غيرها الفتح بيرمي استثناء مش تابع للخاصية.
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

Future<void> _settle(WidgetTester tester, {int frames = 8}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

Future<void> _pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(const app.SmartBankTrackerApp());
  await _settle(tester, frames: 6);
  await pumpRealTime(tester, rounds: 8);
  await _settle(tester, frames: 6);
}

/// عنوان الشريط العلوي: هو التحية اللي المستخدم بيشوفها.
String _appBarTitle(WidgetTester tester) {
  final Finder titles = find.descendant(
    of: find.byType(AppBar),
    matching: find.byType(Text),
  );
  return tester.widget<Text>(titles.first).data ?? '';
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(BottomNavigationBar),
      matching: find.text(label),
    ),
  );
  await _settle(tester, frames: 6);
  await pumpRealTime(tester, rounds: 3);
}

/// بيرجّع الحالة لأول تثبيت: مفيش اسم، والسؤال مفتوح.
///
/// بيتنادى من جوه `tester.runAsync`: قاعدة البيانات بتشتغل بوقت حقيقي، والجسم
/// بتاع `testWidgets` عايش في وقت وهمي — نداء قاعدة من برّه runAsync بيعلّق
/// الاختبار ومش بيرجع.
Future<void> _resetUserNameState() async {
  await clearUserName(app.DatabaseService.instance);
  await app.DatabaseService.instance.writeMeta(kUserNameAskedKey, '');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  group('التحية', () {
    test('اسم فاضي: التحية لوحدها', () {
      expect(homeGreeting(null), 'مرحباً');
      expect(homeGreeting(''), 'مرحباً');
      expect(homeGreeting('   '), 'مرحباً');
    });

    test('اسم محفوظ: التحية والاسم', () {
      expect(homeGreeting('أحمد'), 'مرحباً، أحمد');
      // مسافات زيادة بتتشال، والاسم الإنجليزي بيتعرض زي ما هو.
      expect(homeGreeting('  أحمد  '), 'مرحباً، أحمد');
      expect(homeGreeting('Ahmed'), 'مرحباً، Ahmed');
      expect(homeGreeting('Ahmed Ali'), 'مرحباً، Ahmed Ali');
    });
  });

  group('التخزين', () {
    test('مفيش اسم مخزّن: القراءة فاضية والتحية لوحدها', () async {
      final _MemoryStore store = _MemoryStore();
      expect(await readUserName(store), '');
      expect(homeGreeting(await readUserName(store)), 'مرحباً');
    });

    test('الاسم بيتكتب وبيتقرا تاني', () async {
      final _MemoryStore store = _MemoryStore();
      await writeUserName(store, ' أحمد ');
      expect(await readUserName(store), 'أحمد');
      expect(store.rows[kUserNameKey], 'أحمد');
    });

    test('مسح الاسم بيرجّع التحية لأصلها', () async {
      final _MemoryStore store = _MemoryStore();
      await writeUserName(store, 'أحمد');
      await clearUserName(store);
      expect(await readUserName(store), '');
      expect(homeGreeting(await readUserName(store)), 'مرحباً');
    });

    test('حفظ خانة فاضية بيمسح الاسم المخزّن', () async {
      final _MemoryStore store = _MemoryStore();
      await writeUserName(store, 'أحمد');
      await writeUserName(store, '   ');
      expect(await readUserName(store), '');
    });

    test('الاسم بيفضل بعد ما القاعدة تتقفل وتتفتح', () async {
      // ده اللي بيخلي الاسم يعيش بعد إغلاق التطبيق، وبعد ترقية من نسخة
      // مثبّتة: نفس جدول app_meta، مفيش جدول ولا عمود جديد.
      await writeUserName(app.DatabaseService.instance, 'أحمد');
      await app.DatabaseService.closeSingletonForTesting();
      expect(await readUserName(app.DatabaseService.instance), 'أحمد');
    });

    test('علامة السؤال: بتتقرا فاضية وبعدها متسجّلة', () async {
      final _MemoryStore store = _MemoryStore();
      expect(await userNameAsked(store), isFalse);
      await markUserNameAsked(store);
      expect(await userNameAsked(store), isTrue);
    });
  });

  group('التطبيق', () {
    setUpAll(() async {
      await loadAlexandria();
      for (final String name in _mockedChannels) {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              MethodChannel(name),
              (MethodCall call) async => null,
            );
      }
    });

    testWidgets('أول فتح: السؤال بيظهر، والتخطي بيسيب التحية من غير اسم', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.runAsync(_resetUserNameState);

      await _pumpApp(tester);

      expect(find.byKey(const Key('user-name-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('user-name-skip')));
      await _settle(tester, frames: 8);
      await pumpRealTime(tester, rounds: 3);

      expect(find.byKey(const Key('user-name-dialog')), findsNothing);
      expect(_appBarTitle(tester), 'مرحباً');
      // التخطي قرار بيتحفظ: مفيش سؤال تاني في الفتحة الجاية.
      expect(
        await tester.runAsync(
          () => app.DatabaseService.instance.readMeta(kUserNameAskedKey),
        ),
        '1',
      );
      expect(
        await tester.runAsync(() => readUserName(app.DatabaseService.instance)),
        '',
      );
    });

    testWidgets(
      'الاسم بيتحفظ من الحوار، بيتعرض في التحية، وبيتمسح من الإعدادات',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.625;
        addTearDown(tester.view.reset);
        // العلامة متسجّلة: الفتح ده مش أول فتح، فمفيش حوار فوق الشاشة.
        await tester.runAsync(() async {
          await _resetUserNameState();
          await markUserNameAsked(app.DatabaseService.instance);
        });

        await _pumpApp(tester);
        expect(find.byKey(const Key('user-name-dialog')), findsNothing);
        expect(_appBarTitle(tester), 'مرحباً');

        // الاسم من الإعدادات.
        await _openTab(tester, 'الإعدادات');
        await tester.tap(find.byKey(const Key('settings-user-name')));
        await _settle(tester, frames: 8);
        expect(find.byKey(const Key('user-name-dialog')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('user-name-field')),
          'أحمد',
        );
        await _settle(tester, frames: 4);
        await tester.tap(find.byKey(const Key('user-name-save')));
        await _settle(tester, frames: 8);
        await pumpRealTime(tester, rounds: 3);

        expect(
          await tester.runAsync(
            () => readUserName(app.DatabaseService.instance),
          ),
          'أحمد',
        );
        // الصف في الإعدادات بيعرض الاسم الجديد.
        expect(
          find.descendant(
            of: find.byKey(const Key('settings-user-name')),
            matching: find.text('أحمد'),
          ),
          findsOneWidget,
        );

        await _openTab(tester, 'الرئيسية');
        expect(_appBarTitle(tester), 'مرحباً، أحمد');

        // ومسحه بيرجّع التحية لوحدها.
        await _openTab(tester, 'الإعدادات');
        await tester.tap(find.byKey(const Key('settings-user-name')));
        await _settle(tester, frames: 8);
        expect(find.byKey(const Key('user-name-clear')), findsOneWidget);
        await tester.tap(find.byKey(const Key('user-name-clear')));
        await _settle(tester, frames: 8);
        await pumpRealTime(tester, rounds: 3);

        expect(
          await tester.runAsync(
            () => readUserName(app.DatabaseService.instance),
          ),
          '',
        );
        await _openTab(tester, 'الرئيسية');
        expect(_appBarTitle(tester), 'مرحباً');
      },
    );
  });
}
