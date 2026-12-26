// بند ٦١ — قفل التطبيق.
//
// اللي بيتأكد: التطبيق بيفتح مقفول لما القفل مفعّل — شاشة القفل بتغطي الشاشة
// كلها، والمحتوى اللي تحتها متقفل على اللمس (IgnorePointer) ومخفي عن قارئ
// الشاشة (ExcludeSemantics) — والفتح الناجح بيرجّع المحتوى للمس وللقارئ،
// والفتح الفاشل بيسيبه مقفول وبيقول السبب.
//
// ليه مش `find.text('أرقام الحساب') == findsNothing`: المحتوى فعلاً بيتعمل
// تحت شاشة القفل (عشان استيراد الرسايل يبدأ مع الفتح)، وشاشة القفل مادة
// معتمة (Material بلون كامل) فوقه بـPositioned.fill، فاللي بيتشال هو اللمس
// والقارئ والمشاهدة، مش بناء الشجرة. الاختبار بيثبت التلاتة دول.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_lock.dart';

import '../shot_helper.dart';

class _MemoryStore implements LockKeyValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> readMeta(String key) async => values[key];

  @override
  Future<void> writeMeta(String key, String value) async => values[key] = value;
}

class _Auth implements LockAuthenticator {
  _Auth({required this.succeeds});

  bool succeeds;
  int attempts = 0;

  @override
  Future<LockAvailability> availability() async =>
      const LockAvailability(deviceCredential: true, biometrics: true);

  @override
  Future<bool> authenticate({required String reason}) async {
    attempts++;
    return succeeds;
  }
}

bool _ignoring(WidgetTester tester) => tester
    .widget<IgnorePointer>(find.byKey(const Key('lock-gate-ignore')))
    .ignoring;

bool _excludingSemantics(WidgetTester tester) => tester
    .widget<ExcludeSemantics>(find.byKey(const Key('lock-gate-semantics')))
    .excluding;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('مفعّل: بيبدأ مقفول، ويفتح بالبصمة، والفشل بيسيبه مقفول', (
    WidgetTester tester,
  ) async {
    final _MemoryStore store = _MemoryStore();
    await AppLockStore(store).write(
      const AppLockSettings(enabled: true, timeout: LockTimeout.immediately),
    );

    final _Auth auth = _Auth(succeeds: true);
    final AppLockController controller = AppLockController(
      store: AppLockStore(store),
      authenticator: auth,
      clock: () => DateTime(2026, 12, 17, 12),
    );
    await controller.load();
    expect(controller.locked, isTrue, reason: 'القفل مفعّل، فالبداية مقفولة');

    await tester.pumpWidget(
      MaterialApp(
        theme: harnessTheme(Brightness.dark),
        home: AppLockGate(
          controller: controller,
          child: const Scaffold(body: Text('أرقام الحساب')),
        ),
      ),
    );
    await tester.pump();

    // مقفول: شاشة القفل موجودة، والمحتوى مش بيتلمس ومش بيتقري.
    expect(find.byKey(const Key('lock-screen')), findsOneWidget);
    expect(_ignoring(tester), isTrue, reason: 'المحتوى تحت القفل مايتلمسش');
    expect(
      _excludingSemantics(tester),
      isTrue,
      reason: 'قارئ الشاشة مايقراش أرقام الحساب والقفل مقفول',
    );
    // شاشة القفل بتغطي نفس مساحة المحتوى (مادة معتمة فوقه).
    expect(
      tester.getRect(find.byKey(const Key('lock-screen'))),
      tester.getRect(find.byType(AppLockGate)),
      reason: 'القفل بيغطي الشاشة كلها، مش جزء منها',
    );

    await tester.tap(find.byKey(const Key('lock-unlock')));
    await tester.pumpAndSettle();
    expect(auth.attempts, 1);
    expect(controller.locked, isFalse);
    expect(find.byKey(const Key('lock-screen')), findsNothing);
    expect(_ignoring(tester), isFalse, reason: 'المحتوى رجع يتلمس');
    expect(_excludingSemantics(tester), isFalse, reason: 'المحتوى رجع يتقري');
    expect(
      find.text('أرقام الحساب'),
      findsOneWidget,
      reason: 'الفتح الناجح بيوري المحتوى',
    );

    // محاولة فاشلة على كونترولر تاني بنفس الإعدادات.
    final AppLockController failing = AppLockController(
      store: AppLockStore(store),
      authenticator: _Auth(succeeds: false),
      clock: () => DateTime(2026, 12, 17, 12),
    );
    await failing.load();
    await tester.pumpWidget(
      MaterialApp(
        theme: harnessTheme(Brightness.dark),
        home: AppLockGate(
          // مفتاح مختلف عشان الشجرة تتبني من جديد: الغلاف بيشترك في مستمع
          // الكونترولر مرة واحدة في initState، والكونترولر في التطبيق واحد
          // وعمره ما بيتغيّر، فالحالة دي بتخص الاختبار بس.
          key: const ValueKey<String>('failing-gate'),
          controller: failing,
          child: const Scaffold(body: Text('أرقام الحساب')),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('lock-unlock')));
    await tester.pumpAndSettle();
    expect(failing.locked, isTrue, reason: 'الفشل بيسيب التطبيق مقفول');
    expect(_ignoring(tester), isTrue, reason: 'المحتوى فضل مقفول على اللمس');
    expect(
      find.byKey(const Key('lock-error')),
      findsOneWidget,
      reason: 'الشاشة بتقول إن الفتح فشل',
    );
  });

  testWidgets('مقفول: القفل مطفّي، فالمحتوى بيظهر من غير فتح', (
    WidgetTester tester,
  ) async {
    final _MemoryStore store = _MemoryStore();
    final AppLockController controller = AppLockController(
      store: AppLockStore(store),
      authenticator: _Auth(succeeds: true),
      clock: () => DateTime(2026, 12, 17, 12),
    );
    await controller.load();
    expect(controller.locked, isFalse);

    await tester.pumpWidget(
      MaterialApp(
        theme: harnessTheme(Brightness.dark),
        home: AppLockGate(
          controller: controller,
          child: const Scaffold(body: Text('أرقام الحساب')),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('أرقام الحساب'), findsOneWidget);
    expect(find.byKey(const Key('lock-screen')), findsNothing);
    expect(_ignoring(tester), isFalse);
  });
}
