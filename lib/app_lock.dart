// قفل التطبيق: بصمة على الأجهزة اللي فيها بصمة، ورقم سر الجهاز في كل الأحوال.
//
// القفل ده **مش** باب أمان تشفيري: البيانات على الجهاز زي ما هي، والقفل بيمنع
// حد شايف الشاشة من إنه يقرا الأرقام. عشان كده مفيش رقم سر خاص بالتطبيق
// بيتخزن هنا: أي رقم سر بيتخزن في تطبيق مصاريف يتحوّل لمشكلة «نسيته = ضاعت
// بياناتي»، والبديل الطبيعي هو قفل الجهاز نفسه اللي المستخدم بيفتح بيه
// تليفونه كل يوم. البصمة بتتطلب الأول، ورقم سر/نمط الجهاز هو البديل.
//
// اللي بيتخزن في قاعدة البيانات: مفتاحين في app_meta — مفعّل ولا لأ، وبعد قد
// إيه بيقفل. مفيش أي سر بيتخزن.
//
// القفل بيقفل الواجهة بس: استقبال الرسايل وكتابة المعاملات شغالين زي ما هما،
// والتطبيق المقفول بيفضل بيستورد رسايله. الغلاف في `AppLockGate` بيحط الشاشة
// المحايدة فوق التطبيق من غير ما يهدّ شجرة الويدجت، فالحالة والاستيراد عايشين.
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'app_name.dart';

/// بعد قد إيه التطبيق يقفل لما المستخدم يسيب الشاشة.
enum LockTimeout {
  immediately(0, 'فوراً'),
  oneMinute(1, 'بعد دقيقة'),
  fiveMinutes(5, 'بعد ٥ دقايق');

  const LockTimeout(this.minutes, this.label);

  final int minutes;
  final String label;

  static LockTimeout fromMinutes(int? minutes) {
    for (final LockTimeout value in LockTimeout.values) {
      if (value.minutes == minutes) return value;
    }
    return LockTimeout.immediately;
  }
}

/// إعدادات القفل كما هي محفوظة.
class AppLockSettings {
  const AppLockSettings({
    this.enabled = false,
    this.timeout = LockTimeout.immediately,
  });

  final bool enabled;
  final LockTimeout timeout;

  AppLockSettings copyWith({bool? enabled, LockTimeout? timeout}) =>
      AppLockSettings(
        enabled: enabled ?? this.enabled,
        timeout: timeout ?? this.timeout,
      );
}

/// مخزن مفتاح/قيمة صغير، عشان الملف ده ما يعرفش قاعدة البيانات.
abstract class LockKeyValueStore {
  Future<String?> readMeta(String key);
  Future<void> writeMeta(String key, String value);
}

class AppLockStore {
  AppLockStore(this.store);

  static const String enabledKey = 'app_lock_enabled';
  static const String timeoutKey = 'app_lock_timeout_minutes';

  final LockKeyValueStore store;

  Future<AppLockSettings> read() async {
    final String? enabled = await store.readMeta(enabledKey);
    final String? timeout = await store.readMeta(timeoutKey);
    return AppLockSettings(
      enabled: enabled == '1',
      timeout: LockTimeout.fromMinutes(int.tryParse(timeout ?? '')),
    );
  }

  Future<void> write(AppLockSettings settings) async {
    await store.writeMeta(enabledKey, settings.enabled ? '1' : '0');
    await store.writeMeta(timeoutKey, '${settings.timeout.minutes}');
  }
}

/// اللي الجهاز بيقدر يعمله.
class LockAvailability {
  const LockAvailability({
    required this.deviceCredential,
    required this.biometrics,
  });

  /// فيه قفل على الجهاز أصلاً (رقم سر/نمط/بصمة). من غيره مفيش حاجة نفتح بيها.
  final bool deviceCredential;

  /// بصمة أو وش مسجلين على الجهاز.
  final bool biometrics;

  static const LockAvailability unknown =
      LockAvailability(deviceCredential: false, biometrics: false);
}

/// التحقق نفسه، في واجهة صغيرة عشان الاختبار يشتغل من غير جهاز.
abstract class LockAuthenticator {
  Future<LockAvailability> availability();

  /// true لما المستخدم يفتح بنجاح.
  Future<bool> authenticate({required String reason});
}

/// النسخة الحقيقية: نافذة النظام، بالبصمة الأول ورقم سر الجهاز كبديل.
class LocalAuthAuthenticator implements LockAuthenticator {
  LocalAuthAuthenticator([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<LockAvailability> availability() async {
    try {
      final bool supported = await _auth.isDeviceSupported();
      final bool biometrics = await _auth.canCheckBiometrics;
      return LockAvailability(
        deviceCredential: supported,
        biometrics: biometrics,
      );
    } catch (_) {
      return LockAvailability.unknown;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        // رقم سر/نمط الجهاز بديل للبصمة. biometricOnly: true كان بيقفل
        // التطبيق نهائي على جهاز من غير بصمة.
        biometricOnly: false,
        // local_auth 3 شالت AuthenticationOptions: الخيارات بقت باراميترات،
        // وstickyAuth بقى اسمه persistAcrossBackgrounding.
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}

/// حالة القفل: مقفول/مفتوح، الإعدادات، ونص الخطأ اللي بيتعرض للمستخدم.
class AppLockController extends ChangeNotifier {
  AppLockController({
    required this.store,
    required this.authenticator,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppLockStore store;
  final LockAuthenticator authenticator;
  final DateTime Function() _clock;

  AppLockSettings settings = const AppLockSettings();

  /// بيبدأ مقفول، والقراءة من القاعدة هي اللي بتفتحه لو القفل مش مفعّل.
  /// العكس — يبدأ مفتوح ويقفل بعد القراءة — معناه إن الأرقام بتظهر لحظة
  /// على شاشة القفل، وده بالظبط اللي القفل موجود عشانه.
  bool locked = true;

  /// لسه بنقرا الإعدادات. الشاشة في الوقت ده محايدة، مش أرقام.
  bool initializing = true;

  bool busy = false;

  /// رسالة بتتعرض في صف الإعدادات أو على شاشة القفل (مثلاً الجهاز مافيهوش قفل).
  String? notice;

  /// آخر محاولة فتح فشلت. بتتمسح مع أول محاولة جديدة.
  String? unlockError;

  LockAvailability availability = LockAvailability.unknown;

  DateTime? _backgroundedAt;

  bool get biometricsAvailable => availability.biometrics;

  Future<void> load() async {
    try {
      settings = await store.read();
    } catch (_) {
      // قاعدة مقفولة أو قديمة: منقفلش التطبيق على المستخدم بسبب قراءة فاشلة،
      // لكن بنسيب الشاشة المحايدة شغالة لحد ما القراءة تنجح في فتحة تانية.
      settings = const AppLockSettings();
    }
    availability = await authenticator.availability();
    locked = settings.enabled;
    initializing = false;
    notifyListeners();
  }

  /// بيشغّل القفل. بيرجّع false لما الجهاز مافيهوش قفل أصلاً، وبيحط السبب في
  /// [notice] — مش بيفشل في السكوت.
  Future<bool> enable() async {
    availability = await authenticator.availability();
    if (!availability.deviceCredential) {
      notice = 'مفيش قفل على الجهاز. اعمل رقم سر أو بصمة للجهاز الأول.';
      notifyListeners();
      return false;
    }
    settings = settings.copyWith(enabled: true);
    notice = null;
    await store.write(settings);
    // تشغيل القفل بيسأل البصمة فوراً؟ لأ: المستخدم لسه قدام الشاشة وواقف
    // في الإعدادات، والقفل بيبدأ يشتغل أول ما يبعد عنها.
    locked = false;
    notifyListeners();
    return true;
  }

  Future<void> disable() async {
    settings = settings.copyWith(enabled: false);
    notice = null;
    unlockError = null;
    locked = false;
    await store.write(settings);
    notifyListeners();
  }

  Future<void> setTimeout(LockTimeout timeout) async {
    settings = settings.copyWith(timeout: timeout);
    await store.write(settings);
    notifyListeners();
  }

  /// التطبيق راح في الخلفية (أو الشاشة اتغطت).
  void noteBackgrounded() {
    if (!settings.enabled) return;
    _backgroundedAt = _clock();
  }

  /// رجع للأمام: يقفل لو الوقت المسموح عدّى.
  void noteResumed() {
    if (!settings.enabled) return;
    final DateTime? since = _backgroundedAt;
    _backgroundedAt = null;
    if (since == null) return;
    final Duration away = _clock().difference(since);
    if (away >= Duration(minutes: settings.timeout.minutes)) {
      locked = true;
      notifyListeners();
    }
  }

  /// بيقفل دلوقتي، من غير ما يستنى حاجة.
  void lockNow() {
    if (!settings.enabled) return;
    locked = true;
    notifyListeners();
  }

  Future<bool> unlock() async {
    if (busy) return false;
    busy = true;
    unlockError = null;
    notifyListeners();
    bool ok = false;
    try {
      ok = await authenticator.authenticate(
          reason: 'افتح $kAppName');
    } catch (_) {
      ok = false;
    }
    busy = false;
    if (ok) {
      locked = false;
      unlockError = null;
    } else {
      unlockError = 'ما اتفتحش. جرّب تاني.';
    }
    notifyListeners();
    return ok;
  }
}

/// الغلاف اللي بيحط شاشة القفل فوق التطبيق من غير ما يهدّه.
///
/// التطبيق اللي تحت بيفضل مبني وشغال (فاستيراد الرسايل بيكمل)، بس مش بيتلمس
/// ومش بيتقرا بقارئ الشاشة، ومفيش أرقام منه ظاهرة.
class AppLockGate extends StatefulWidget {
  const AppLockGate({
    super.key,
    required this.controller,
    required this.child,
  });

  final AppLockController controller;
  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_rebuild);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        widget.controller.noteBackgrounded();
      case AppLifecycleState.resumed:
        widget.controller.noteResumed();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLockController controller = widget.controller;
    // التطبيق بيتعمل من أول لحظة حتى لو الشاشة محايدة فوقه: كده استيراد
    // الرسايل بيبدأ مع الفتح، مش بعد ما المستخدم يفتح القفل.
    final bool blocked = controller.locked || controller.initializing;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              key: const Key('lock-gate-ignore'),
              ignoring: blocked,
              child: ExcludeSemantics(
                key: const Key('lock-gate-semantics'),
                excluding: blocked,
                child: widget.child,
              ),
            ),
          ),
          if (controller.initializing)
            const Positioned.fill(child: _NeutralSplash())
          else if (controller.locked)
            Positioned.fill(
              child: LockScreen(controller: controller),
            ),
        ],
      ),
    );
  }
}

/// شاشة محايدة بالكامل: مفيش رصيد ولا مبلغ ولا اسم حساب.
class LockScreen extends StatelessWidget {
  const LockScreen({super.key, required this.controller});

  final AppLockController controller;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color background = dark ? const Color(0xFF0B1315) : Colors.white;
    final Color primary = dark ? const Color(0xFF10B981) : const Color(0xFF065F46);
    final Color secondary =
        dark ? const Color(0xFF9CA3AF) : const Color(0xFF52606D);
    return Material(
      key: const Key('lock-screen'),
      color: background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.lock_outline, size: 56, color: primary),
                const SizedBox(height: 18),
                const Text(kAppName,
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('التطبيق مقفول',
                    style: TextStyle(fontSize: 14, color: secondary)),
                const SizedBox(height: 6),
                Text(
                  controller.biometricsAvailable
                      ? 'افتح بالبصمة، أو برقم سر الجهاز.'
                      : 'مفيش بصمة على الجهاز — الفتح برقم سر الجهاز.',
                  key: const Key('lock-hint'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: secondary),
                ),
                if (controller.unlockError != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    controller.unlockError!,
                    key: const Key('lock-error'),
                    style: TextStyle(fontSize: 12, color: primary),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const Key('lock-unlock'),
                  // لون هوية التطبيق بدل الافتراضي: الشاشة دي أول حاجة
                  // بيشوفها المستخدم، ولازم تبان من التطبيق مش من أي تطبيق.
                  style: FilledButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed:
                      controller.busy ? null : () => controller.unlock(),
                  icon: const Icon(Icons.fingerprint),
                  label: Text(controller.busy ? 'بيتفتح…' : 'افتح التطبيق'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// الشاشة اللي بتظهر لحظة قراءة الإعدادات عند الفتح: محايدة زي شاشة القفل.
class _NeutralSplash extends StatelessWidget {
  const _NeutralSplash();

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      key: const Key('lock-splash'),
      color: dark ? const Color(0xFF0B1315) : Colors.white,
      child: const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}
