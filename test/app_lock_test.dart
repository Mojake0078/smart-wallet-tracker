// قفل التطبيق: القرار نفسه، من غير جهاز ولا نافذة بصمة.
//
// اللي بيتحاسب هنا: التطبيق بيبدأ مقفول لما القفل مفعّل (وده اللي بيخلي
// القفل يصمد لو أندرويد قتل التطبيق)، والمهلة اللي اختارها المستخدم بتتحسب
// على الوقت اللي قعد فيه بره التطبيق، والفشل في الفتح بيسيب التطبيق مقفول.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_lock.dart';

class _MemoryStore implements LockKeyValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> readMeta(String key) async => values[key];

  @override
  Future<void> writeMeta(String key, String value) async => values[key] = value;
}

class _FakeAuthenticator implements LockAuthenticator {
  _FakeAuthenticator({
    this.deviceCredential = true,
    this.biometrics = true,
    this.succeeds = true,
  });

  bool deviceCredential;
  bool biometrics;
  bool succeeds;
  int attempts = 0;

  @override
  Future<LockAvailability> availability() async => LockAvailability(
        deviceCredential: deviceCredential,
        biometrics: biometrics,
      );

  @override
  Future<bool> authenticate({required String reason}) async {
    attempts++;
    return succeeds;
  }
}

void main() {
  late _MemoryStore store;
  late AppLockStore lockStore;
  late _FakeAuthenticator auth;
  late DateTime now;

  AppLockController controller() => AppLockController(
        store: lockStore,
        authenticator: auth,
        clock: () => now,
      );

  setUp(() {
    store = _MemoryStore();
    lockStore = AppLockStore(store);
    auth = _FakeAuthenticator();
    now = DateTime(2026, 12, 12, 21, 0);
  });

  test('قفل مشغّل: التطبيق بيفتح مقفول حتى بعد موت العملية', () async {
    await lockStore.write(const AppLockSettings(
        enabled: true, timeout: LockTimeout.fiveMinutes));

    final AppLockController first = controller();
    await first.load();
    expect(first.locked, isTrue);
    expect(first.initializing, isFalse);

    // عملية جديدة: كنترولر جديد بيقرا نفس القاعدة.
    final AppLockController second = controller();
    expect(second.locked, isTrue, reason: 'مقفول قبل ما يقرا حتى');
    await second.load();
    expect(second.locked, isTrue);
    expect(second.settings.timeout, LockTimeout.fiveMinutes);
  });

  test('قفل مش مفعّل: التطبيق بيفتح مفتوح', () async {
    final AppLockController c = controller();
    await c.load();
    expect(c.locked, isFalse);
    expect(c.settings.enabled, isFalse);
  });

  test('جهاز من غير قفل: التشغيل بيرفض وبقول السبب', () async {
    auth.deviceCredential = false;
    final AppLockController c = controller();
    await c.load();

    expect(await c.enable(), isFalse);
    expect(c.settings.enabled, isFalse);
    expect(c.notice, contains('مفيش قفل على الجهاز'));
    expect(store.values[AppLockStore.enabledKey], isNull,
        reason: 'مفيش إعداد اتحفظ لما الجهاز ما يقدرش');
  });

  test('جهاز بقفل: التشغيل بيمشي، والاختيار بيتحفظ', () async {
    final AppLockController c = controller();
    await c.load();
    expect(await c.enable(), isTrue);
    expect(c.settings.enabled, isTrue);
    expect(c.locked, isFalse, reason: 'المستخدم واقف قدام الإعدادات');

    await c.setTimeout(LockTimeout.oneMinute);
    expect(store.values[AppLockStore.timeoutKey], '1');

    // نفس الإعداد في كنترولر جديد.
    final AppLockController fresh = controller();
    await fresh.load();
    expect(fresh.settings.enabled, isTrue);
    expect(fresh.settings.timeout, LockTimeout.oneMinute);
  });

  test('مهلة دقيقة: ٣٠ ثانية بره التطبيق ما بتقفلش، و٦١ ثانية بتقفل', () async {
    final AppLockController c = controller();
    await c.load();
    await c.enable();
    await c.setTimeout(LockTimeout.oneMinute);

    c.noteBackgrounded();
    now = now.add(const Duration(seconds: 30));
    c.noteResumed();
    expect(c.locked, isFalse);

    c.noteBackgrounded();
    now = now.add(const Duration(seconds: 61));
    c.noteResumed();
    expect(c.locked, isTrue);
  });

  test('«فوراً» بتقفل مع أي غياب', () async {
    final AppLockController c = controller();
    await c.load();
    await c.enable();
    await c.setTimeout(LockTimeout.immediately);

    c.noteBackgrounded();
    now = now.add(const Duration(seconds: 1));
    c.noteResumed();
    expect(c.locked, isTrue);
  });

  test('قفل مش مفعّل: الرجوع ما بيقفلش حتى لو غاب كتير', () async {
    final AppLockController c = controller();
    await c.load();
    c.noteBackgrounded();
    now = now.add(const Duration(hours: 3));
    c.noteResumed();
    expect(c.locked, isFalse);
  });

  test('فتح ناجح بيفتح، وفشل بيسيب التطبيق مقفول برسالة', () async {
    final AppLockController c = controller();
    await c.load();
    await c.enable();
    c.lockNow();
    expect(c.locked, isTrue);

    auth.succeeds = false;
    expect(await c.unlock(), isFalse);
    expect(c.locked, isTrue);
    expect(c.unlockError, isNotNull);

    auth.succeeds = true;
    expect(await c.unlock(), isTrue);
    expect(c.locked, isFalse);
    expect(c.unlockError, isNull);
    expect(auth.attempts, 2);
  });

  test('إطفاء القفل بيفتح التطبيق وبيمسح الإعداد', () async {
    final AppLockController c = controller();
    await c.load();
    await c.enable();
    c.lockNow();
    await c.disable();

    expect(c.locked, isFalse);
    expect(c.settings.enabled, isFalse);
    expect(store.values[AppLockStore.enabledKey], '0');

    final AppLockController fresh = controller();
    await fresh.load();
    expect(fresh.locked, isFalse);
  });

  test('قراءة الإعدادات الفاشلة ما بتحبسش المستخدم بره التطبيق', () async {
    final AppLockController c = AppLockController(
      store: AppLockStore(_ThrowingStore()),
      authenticator: auth,
    );
    await c.load();
    expect(c.initializing, isFalse);
    expect(c.locked, isFalse);
  });
}

class _ThrowingStore implements LockKeyValueStore {
  @override
  Future<String?> readMeta(String key) async => throw StateError('db closed');

  @override
  Future<void> writeMeta(String key, String value) async =>
      throw StateError('db closed');
}
