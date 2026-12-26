import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:workmanager/workmanager.dart';

import 'account_types.dart';
import 'account_variants.dart';
import 'account_sync.dart';
import 'account_sync_dialog.dart';
import 'account_delete_dialog.dart';
import 'analytics_breakdown.dart';
import 'analytics_tools.dart';
import 'app_colors.dart';
import 'app_icons.dart';
import 'app_lock.dart';
import 'auto_backup.dart';
import 'auto_backup_scheduler.dart';
import 'auto_backup_worker.dart';
import 'backup_storage.dart';
import 'full_wallet_backup.dart';
import 'app_info.dart';
import 'bank_directory.dart';
import 'bank_logo.dart';
import 'bank_picker.dart';
import 'build_flags.dart';
import 'card_chip.dart';
import 'categories.dart';
import 'arabic_plural.dart';
import 'design_tokens.dart';
import 'contact_screen.dart';
import 'crash_log_screen.dart';
import 'crash_log.dart';
import 'inbox_backlog.dart';
import 'message_text.dart';
import 'inbox_poll.dart';
import 'last4.dart';
import 'balance_path_page.dart';
import 'bank_card_theme.dart';
import 'manual_tests_screen.dart';
import 'merchant_rules.dart';
import 'merchant_rules_page.dart';
import 'money_format.dart';
import 'text_direction.dart';
import 'money_truth.dart';
import 'payday_dialog.dart';
import 'spend_today_card.dart';
import 'statement_page.dart';
import 'monthly_report_page.dart';
import 'operation_label.dart';
import 'tracks/surface/surface_sync.dart';
import 'tracks/budgets/budget_home_page.dart';
import 'tracks/budgets/budget_rules.dart' as budget_rules;
import 'raw_messages_export.dart';
import 'income_reminders.dart';
import 'instalments.dart';
import 'instalments_page.dart';
import 'transaction_card.dart';

import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'analytics_range.dart';
import 'app_theme.dart';
import 'month_compare.dart';
import 'period_selector.dart';
import 'spending.dart';
import 'subscriptions.dart';
import 'subscriptions_page.dart';
import 'renewal_notifications.dart';
import 'renewal_reminders.dart';
import 'keywords.dart';
import 'keywords_page.dart';
import 'keywords_store.dart';
import 'review_queue_page.dart';
import 'settings_page.dart';
import 'card_account_page.dart';
import 'sms_benchmark_fixtures.dart';
import 'sms_permission.dart';
import 'simulated_transactions_page.dart';
import 'simulator_cleanup.dart';
import 'sms_inbox.dart';
import 'transactions_page.dart';
import 'unlinked_transactions_page.dart';
import 'user_name.dart';
import 'whats_new.dart';
import 'app_name.dart';
import 'sms_parser.dart';
export 'sms_parser.dart';
import 'dashboard_chips.dart';
export 'dashboard_chips.dart';
import 'database_service.dart';
export 'database_service.dart';
import 'notification_tracker_service.dart';
export 'notification_tracker_service.dart';
import 'category_ring_painter.dart';
export 'category_ring_painter.dart';
import 'inbox_lifecycle.dart';
import 'legacy_backup_warning.dart';
export 'inbox_lifecycle.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // سجل الأعطال: كل خطأ غير متوقع بيتكتب محلياً (من غير أي بيانات شخصية)
  // عشان يبقى مع المستخدم حاجة يبعتها لو حصلت مشكلة.
  CrashLogger.instance.install();
  // النسخة اللي الشاشة بتعرضها بتتقرا من الحزمة قبل أول رسم، عشان الرقم
  // اللي المستخدم بيشوفه هو نفسه اللي في المانيفست.
  await loadAppVersion();
  // سجل التغييرات بيتقرا من CHANGELOG.md قبل أول رسم، عشان شاشة «الجديد»
  // وسجل التغييرات يبقوا نفس النص بالظبط.
  await loadAppChangelog();
  // مجدول النسخة التلقائية: لازم يتهيّأ قبل أي تسجيل، والفشل هنا مايوقفش
  // التطبيق — النسخة اليدوية شغالة في كل الأحوال.
  // workmanager 0.10 بقى فيه تنفيذ لينكس بيشغّل عمليات حقيقية؛ التطبيق
  // أندرويد بس، فبنهيّئ المجدول على الموبايل بس.
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      await Workmanager().initialize(autoBackupCallbackDispatcher);
    } catch (error) {
      debugPrint('AUTO_BACKUP_SCHEDULER_INIT_FAILED >>> $error');
    }
  }
  runApp(const SmartBankTrackerApp());
}

class SmartBankTrackerApp extends StatefulWidget {
  const SmartBankTrackerApp({
    super.key,
    this.lockController,
    this.initialDarkMode = true,
  });

  /// اختبار الويدجت بيمرّر كنترولر بمخزن وهمي عشان يشوف حالة القفل من غير
  /// نافذة بصمة حقيقية. التطبيق نفسه بيبني واحد من قاعدة البيانات.
  final AppLockController? lockController;

  /// الثيم اللي التطبيق بيفتح بيه. الافتراضي غامق زي ما هو؛ الاختبار بيمرّره
  /// عشان ياخد لقطات الثيمين من غير ما يدوس على زرار التبديل — والحوار
  /// اللي بيطلع عند أول فتح بيغطّي الزرار ده.
  final bool initialDarkMode;

  @override
  State<SmartBankTrackerApp> createState() => _SmartBankTrackerAppState();
}

class _SmartBankTrackerAppState extends State<SmartBankTrackerApp> {
  late bool isDarkMode = widget.initialDarkMode;

  /// حالة القفل عايشة على مستوى التطبيق كله: الشاشة اللي فوق كل الصفحات،
  /// والغلاف اللي بيقرا الإعدادات من القاعدة مرة واحدة عند الفتح.
  late final AppLockController lock =
      widget.lockController ??
      AppLockController(
        store: AppLockStore(DatabaseService.instance),
        authenticator: LocalAuthAuthenticator(),
      );

  @override
  void initState() {
    super.initState();
    // القراءة غير متزامنة، والشاشة محايدة لحد ما تخلص (initializing)، فالرصيد
    // ما بيظهرش لحظة قبل القفل.
    unawaited(lock.load());
    // سطح الشاشة الرئيسية: بيفرّغ إدخالات الودجت وبينشر أرقام الشهر. مابيوقفش
    // فتح التطبيق ولا بيظهر رسالة لو فشل.
    OraSurfaceSync.instance.start(
      database: () => DatabaseService.instance.database,
    );
  }

  @override
  void dispose() {
    lock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // الثيم الكحلي ثيم تالت: بيتقري من القيمة اللي الإعدادات بتكتبها، ومش
    // بيلمس الغامق ولا الفاتح — ولما يتقفل، التطبيق بيرجع للاتنين زي ما هما.
    // بنسمع للاتنين: الكحلي والفاتح البارد بيغيّروا الثيم، وأي واحد فيهم
    // بيتغيّر لازم يعيد الرسم. (الـValueListenableBuilder على الكحلي لوحده
    // كان بيخلي تبديل البارد مش بيوصل للشاشة لما الكحلي أصلاً false.)
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[kNavySkin, kCoolSkin]),
      builder: (BuildContext context, Widget? _) {
        // الثيم الفاتح البارد (2.1.0) بيغيّر نفس الحاجة اللي الكحلي بيغيّرها
        // — الخلفية والهوية — فبينهم بديل: تشغيل واحد بيطفي التاني من
        // الإعدادات، والقراءة هنا من القيمتين.
        final bool navy = kNavySkin.value;
        final bool cool = kCoolSkin.value;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: kAppName,
          // من غير كده نصوص النظام جوه التطبيق (قائمة النسخ واللصق، وتسميات
          // قارئ الشاشة) بتظهر بالإنجليزي رغم إن الواجهة كلها عربي.
          locale: const Locale('ar'),
          supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
          theme: cool ? AppTheme.cool() : AppTheme.light(),
          darkTheme: navy ? AppTheme.navy() : AppTheme.dark(),
          // القفل فوق الـNavigator: كل صفحة بتتفتح من جوه التطبيق بتتغطى بشاشة
          // القفل، والتطبيق اللي تحتها بيفضل عايش فاستيراد الرسايل ما بيتوقفش.
          builder: (BuildContext context, Widget? child) => AppLockGate(
            controller: lock,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: DashboardScreen(
              isDarkMode: isDarkMode,
              onToggleTheme: () => setState(() => isDarkMode = !isDarkMode),
              navySkin: navy,
              onToggleNavySkin: _toggleNavySkin,
              coolSkin: cool,
              onToggleCoolSkin: _toggleCoolSkin,
              lock: lock,
            ),
          ),
        );
      },
    );
  }

  /// تبديل الثيم الكحلي: بيتحفظ في القاعدة عشان يفضل بعد إعادة الفتح.
  ///
  /// الكحلي غامق، فتشغيله بيودّي الوضع الليلي معاه لو كان فاتح — من غير
  /// كده السويتش بيقول شغال والشاشة فاتحة.
  Future<void> _toggleNavySkin() async {
    final bool next = !kNavySkin.value;
    kNavySkin.value = next;
    setState(() {
      if (next) {
        isDarkMode = true;
        // الكحلي والفاتح البارد بدائل لبعضهم، مش طبقات.
        kCoolSkin.value = false;
      }
    });
    await DatabaseService.instance.writeMeta(
      kNavySkinMetaKey,
      next ? '1' : '0',
    );
    if (next) {
      await DatabaseService.instance.writeMeta(kCoolSkinMetaKey, '0');
    }
  }

  /// تبديل الثيم الفاتح البارد (2.1.0): بيتحفظ في القاعدة زي الكحلي.
  ///
  /// البارد فاتح، فتشغيله بيطفي الوضع الليلي والكحلي معاه — الثيمات الأربعة
  /// بدائل لبعضها في اللون، مش طبقات فوق بعض.
  Future<void> _toggleCoolSkin() async {
    final bool next = !kCoolSkin.value;
    kCoolSkin.value = next;
    setState(() {
      if (next) {
        isDarkMode = false;
        kNavySkin.value = false;
      }
    });
    await DatabaseService.instance.writeMeta(
      kCoolSkinMetaKey,
      next ? '1' : '0',
    );
    if (next) {
      await DatabaseService.instance.writeMeta(kNavySkinMetaKey, '0');
    }
  }
}

class DashboardScreen extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  /// الثيم الكحلي شغال، وتبديله من الإعدادات.
  final bool navySkin;
  final Future<void> Function() onToggleNavySkin;

  /// الثيم الفاتح البارد شغال، وتبديله من الإعدادات (2.1.0).
  final bool coolSkin;
  final Future<void> Function() onToggleCoolSkin;
  final AppLockController lock;

  const DashboardScreen({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.navySkin = false,
    required this.onToggleNavySkin,
    this.coolSkin = false,
    required this.onToggleCoolSkin,
    required this.lock,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

/// Subscribes to the receiver's queue events, calling [onMessage] for each one.
///
/// The native side emits as soon as a message is queued, so the app imports and
/// refreshes while it is open instead of waiting for a restart. Stream errors
/// are logged and do not stop the subscription.

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  StreamSubscription<dynamic>? _inboxEventsSubscription;

  /// Imports anything the receiver queued, then refreshes the list.
  ///
  /// Nothing starts if the screen is already gone: an import that outlives the
  /// widget keeps a database read open, and sqflite holds a ten second lock
  /// timer while it waits.
  Future<void> _importQueuedSms() async {
    if (!mounted) return;
    final int imported = await _drainNativeSmsInbox();
    // مفيش رسالة جديدة؟ مفيش داعي نبني الشاشة من جديد. التحديث الكامل كل ٥
    // ثواني كان بيرجّع قايمة المعاملات لأول صفحة، وبيزنق قاعدة البيانات على
    // حساب قراءة التحليلات اللي المستخدم واقف عليها، وبيسب قراءة شغّالة
    // وقت ما الشجرة بتتمسح.
    if (imported > 0 && mounted) await _refreshData();
  }

  /// One tick every five seconds, and never a second one on top of a run that
  /// has not finished yet.
  ///
  /// The event channel covers the normal case; this is the fallback for a
  /// missed or unavailable event, and it is why a queued record still appears
  /// without the user touching anything. Five seconds keeps a bank message
  /// feeling immediate without reading the queue file more than twelve times a
  /// minute. The poller itself refuses to stack ticks, which is what used to
  /// happen whenever the database was busy: every tick queued another read
  /// behind the lock, each one holding a timeout timer of its own.
  late final InboxPoller _inboxPoller = InboxPoller(
    const Duration(seconds: 5),
    _importQueuedSms,
  );

  void _startInboxPolling() {
    _inboxPoller.start();
  }

  void _stopInboxPolling() {
    _inboxPoller.stop();
  }

  int _currentIndex = 0;
  int _cardIndex = 0;
  List<Map<String, dynamic>> accounts = [];
  // الصفحة اللي على الشاشة. القايمة ما بتحمّلش الجدول كله: التصفية
  // والترتيب والحد في القاعدة.
  List<Map<String, dynamic>> transactions = [];
  static const int _txPageSize = 50;

  /// هل آخر صفحة رجعت مليانة؟ ده اللي بيقول إن فيه صفحات تانية، بدل ما نقارن
  /// طول القايمة (بعد تصفية العرض) بعدد الصفوف الخام في القاعدة: أي صف مخفي
  /// كان بيخلي الطول أقل من العدد للأبد، والسطر يفضل موجود وهو مش صحيح.
  bool _txMorePages = true;

  /// عدد الصفوف الخام اللي بنفس التصفية. مش بيقول للقايمة تعرض إيه؛ بيسدّ
  /// الحالة الوحيدة اللي «آخر صفحة مليانة» فيها بتغلط: لما العدد نفسه يطلع
  /// مضاعف لحجم الصفحة، آخر صفحة بترجع مليانة واللي بعدها فاضية.
  int _txTotal = 0;
  // شهور القايمة، بتتقرا مع الصفحة الأولى عشان شيت التصفية يفتح فوراً من غير
  // استنّا قاعدة البيانات.
  List<DateTime> _txMonths = <DateTime>[];
  bool _txLoadingMore = false;
  final ScrollController _homeScroll = ScrollController();

  // التحليلات بتحتاج كل الصفوف، فبتتحمّل لما التبويب يتفتح — مش مع الفتح.
  List<Map<String, dynamic>> _analyticsTransactions = [];
  // الفترة اللي التحليلات بتتكلم عنها. «هذا الشهر» هي الافتراضي لأنها نفس
  // اللي الشاشة كانت بتعرضه قبل ما يبقى في اختيار، فمفيش حد بيفتح التطبيق
  // ويلاقي أرقامه اتغيّرت. الاختيار بيعيش مع الصفحة مش في القاعدة: الرجوع
  // للتطبيق بعد إغلاقه بيفتح على الشهر، وده أوضح من إعداد مخفي محدش شافه.
  AnalyticsRange _analyticsRange = AnalyticsRange.thisMonth;
  // الميزانيات والاشتراكات بتتحمّل مع التحليلات، مش مع فتح التطبيق.
  List<budget_rules.BudgetLimit> _budgets = <budget_rules.BudgetLimit>[];
  Set<String> _dismissedSubs = <String>{};
  List<Map<String, dynamic>> _savedSubs = <Map<String, dynamic>>[];
  List<InstalmentPlan> _plans = <InstalmentPlan>[];
  bool _analyticsLoaded = false;

  // «تقدر تصرف النهاردة» ومسار الرصيد: الاشتراكات المثبتة وحركات آخر ٦٠ يوم،
  // ويوم المرتب. بيتحمّلوا مع فتح الشاشة مش مع تبويب التحليلات، لأن الرقم
  // اللي في أول الرئيسية لازم يبقى صح من أول رسم.
  List<Map<String, dynamic>> _moneySubs = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _moneyTxs = <Map<String, dynamic>>[];

  /// يوم المرتب اللي المستخدم كتبه. null = مش محدد، والرقم بيتحسب على الشهر.
  int? _paydayDay;

  /// الثيم الكحلي اتقرا من القاعدة مرة واحدة، فالتحديثات اللي بعده مابتمسحهوش.
  bool _navySkinLoaded = false;

  /// نفس الحكاية للثيم الفاتح البارد.
  bool _coolSkinLoaded = false;
  // الحسابات التلاتة محسوبة مرة مع كل تحميل، مش مع كل رسم: كل واحدة بتلف على
  // الحركات، ورسمة زي تغيير التبويب مش سبب كافي لإعادة الحساب.
  SpendToday? _spendToday;
  MonthEndProjection? _monthEnd;
  BalancePath? _balancePath;
  bool _analyticsLoading = false;

  // أرقام شرائح الرئيسية من القاعدة، عشان تفضل صح مهما كانت الصفحة.
  double _linkedIncome = 0;
  double _linkedExpense = 0;
  int _unlinkedCount = 0;
  int _simulatedCount = 0;

  bool get _txHasMore => _txMorePages && transactions.length < _txTotal;
  // تصفية وفرز قائمة «أحدث المعاملات»: عرض فوق اللي متحمّل، مفيش جدول جديد.
  // الافتراضي: كل الشهور، كل الأنواع، الأحدث أولاً. مفيش حاجة مخفية من غير ما
  // المستخدم يطلب، عشان قائمة فاضية في أول الشهر ما تتفهمش إن الرسايل ضاعت.
  DateTime? _txMonth;
  String _txType = 'all'; // all | credit | debit
  String _txSort = 'newest'; // newest | oldest | amount
  // حساب واحد، أو «من غير حساب»، أو الكل. المعاملات اللي من غير حساب بتظهر
  // في «الكل» وتحت «من غير حساب» بس، ومش بتتدسّ تحت أي حساب.
  // القيمة -1 هي «من غير حساب»: معرّفات الحسابات بتبدأ من 1، فمفيش تعارض.
  int? _txAccount;

  static const int _txUnlinkedAccount = -1;
  bool isSyncing = false;
  // «مسح كل الرسائل» شغّال دلوقتي: دوسة تانية أثناء التنفيذ مابتفتحش حوار تاني.
  bool _clearingMessages = false;
  bool isOnline = false;
  bool isRunning1000Test = false;
  // أول تحميل من قاعدة البيانات: قبل ما يخلص، الشاشة كانت بتعرض أصفار
  // لحظة، وده كان بيبين للمستخدم إن رصيده صفر.
  bool isInitialLoading = true;
  String? loadErrorMessage;

  /// عدد الرسايل اللي مستنية قراره — بيتعرض على صفها في الإعدادات،
  /// وفيه شبه المكررة كمان.
  int reviewCount = 0;

  /// عدد قواعد التصنيف اللي التطبيق اتعلمها.
  int rulesCount = 0;

  /// عدد كلمات المستخدم في قايمة الكلمات (الجاهزة مش محسوبة).
  int keywordsCount = 0;

  /// إذن قراءة الرسايل زي ما النظام ردّ آخر مرة. `unknown` مش «مرفوض»: معناها
  /// إننا ماعرفناش نسأل، وساعتها مابنطلبش ومابنعرضش صف.
  SmsAccess _smsAccess = SmsAccess.unknown;
  // سؤال أول فتح اتعرض في الفتحة دي: مفيش سؤال تاني قبل ما التطبيق يتقفل.
  bool _smsPromptShownThisRun = false;
  // علامة «اتسأل قبل كده» زي ما اتقرت من القاعدة في الفتحة دي. null = لسه.
  bool? _smsAskedBefore;

  /// الاسم اللي المستخدم كتبه، فاضي لو مفيش. بيتقرا من `app_meta` قبل أول
  /// رسم، وبيتحفظ من الحوار، والتحية في الشريط بتقراه.
  String _userName = '';
  // سؤال الاسم اتعرض في الفتحة دي: مفيش سؤال تاني قبل ما التطبيق يتقفل.
  bool _userNamePromptShownThisRun = false;
  // علامة «اتسأل قبل كده» زي ما اتقرت من القاعدة في الفتحة دي. null = لسه.
  bool? _userNameAskedBefore;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  final List<Map<String, String>> allTestMessages = [
    {
      'label': '1. خصم ATM (البنك الأهلي NBE)',
      'sender': 'NBE',
      'sms': 'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
    },
    {
      'label': '2. إضافة راتب (البنك الأهلي NBE)',
      'sender': 'NBE',
      'sms': 'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 09:15 (تحويل راتب). رصيدك الحالي هو 33,450.00 جم.',
    },
    {
      'label': '3. شراء بطاقة ائتمان (CIB - كارفور)',
      'sender': 'CIB',
      'sms': 'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
    },
    {
      'label': '4. شراء أونلاين بطاقة خصم (QNB - أمازون)',
      'sender': 'QNB',
      'sms': 'تم خصم مبلغ 450.00 جم من بطاقة الخصم المباشر ***3321 مقابل عملية شراء عبر الإنترنت لدى AMAZON.EG بتاريخ 10/12/2026. رصيدك المتاح 11,360.00 جم.',
    },
    {
      'label': '5. تغذية بطاقة مسبقة الدفع (بنك مصر)',
      'sender': 'BM',
      'sms': 'تم إيداع مبلغ 3,000.00 جنيه مصري في بطاقتك المنتهية بـ 7740 بتاريخ 10/12/2026 الساعة 11:05. الرصيد المتاح بالبطاقة الآن هو 3,120.00 جنيه مصري.',
    },
    {
      'label': '6. استرداد أموال Refund (CIB - نون)',
      'sender': 'CIB',
      'sms': 'Refund Alert: EGP 450.00 from NOON.COM has been credited back to your card ending with 6520 on 10/12/2026. Available balance is EGP 49,209.50.',
    },
    {
      'label': '7. عملية مرفوضة (يتم تجاهلها تلقائياً)',
      'sender': 'CIB',
      'sms': 'Declined: Transaction of EGP 5,000.00 on card ***6520 at IKEA EGYPT on 10/12/2026 was declined due to insufficient funds.',
    },
    {
      'label': '8. تحويل صادر إنستاباي (InstaPay)',
      'sender': 'InstaPay',
      'sms': 'تم تنفيذ معاملة تحويل لحظي بمبلغ 2,500.00 جم إلى ahmed.ali@instapay بنجاح. رقم المرجع 610948271.',
    },
    {
      'label': '9. تحويل وارد إنستاباي (InstaPay)',
      'sender': 'InstaPay',
      'sms': 'You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 10/12/2026. Ref: 610948990.',
    },
    {
      'label': '10. تحويل فودافون كاش (VF-Cash)',
      'sender': 'VF-Cash',
      'sms': 'تم تحويل مبلغ 500 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو 1,499 جنيه.',
    },
    {
      'label': '11. استلام فودافون كاش (VF-Cash)',
      'sender': 'VF-Cash',
      'sms': 'تم استلام مبلغ 1,200 جنيه من رقم 01098765432. رصيدك الحالي في فودافون كاش هو 2,699 جنيه.',
    },
    {
      'label': '12. سداد فاتورة كهرباء (بنك مصر)',
      'sender': 'BM',
      'sms': 'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح 13,560.00 جنيه مصري.',
    },
    {
      'label': '13. طلب طعام (طلبات - Talabat)',
      'sender': 'QNB',
      'sms': 'Purchase of EGP 350.00 on card ***3321 at TALABAT EGYPT on 10/12/2026 21:05. Avl Bal: EGP 11,010.00.',
    },
    {
      'label': '14. رسالة تحقق OTP (يتم تجاهلها بأمان)',
      'sender': 'NBE',
      'sms': 'رمز التحقق الخاص بك هو 849201 لإتمام عملية بمبلغ 5,000.00 جم. لا تشارك الرمز مع أحد.',
    },
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // القفل بيتحمّل بعد الفتح، وسؤال الإذن مابيطلعش وفوق الشاشة قفل: أول ما
    // القفل يتفك، الفرصة بتبقى موجودة.
    widget.lock.addListener(_onLockChanged);
    // آخر القايمة = الصفحة اللي بعدها. الشرط بيشتغل مرة واحدة لكل صفحة،
    // والحارس جوّه الدالة بيمنع التكرار.
    _homeScroll.addListener(() {
      if (!_homeScroll.hasClients) return;
      final ScrollPosition position = _homeScroll.position;
      if (position.pixels >= position.maxScrollExtent - 400) {
        unawaited(_loadMoreTransactions());
      }
    });
    _inboxEventsSubscription = listenForQueuedSms(
      const EventChannel('smart_wallet/sms_inbox_events')
          .receiveBroadcastStream(),
      _importQueuedSms,
    );
    _startInboxPolling();
    _initServices();
    // شاشة «الجديد» بعد أول رسم، وبعد ما القفل يتفتح لو كان مقفول — مش فوقه.
    WidgetsBinding.instance.addPostFrameCallback((_) => _startWhatsNewCheck());
  }

  /// شاشة «الجديد» بتتقرر مرة واحدة في عمر الفتحة دي، وبتتعرض مرة واحدة.
  ///
  /// القرار (قراءة النسخة المحفوظة من القاعدة) بيبدأ مع أول رسم، مش لما
  /// القفل يتفتح: القراءة بتحصل مع باقي قراءات الفتح، والشاشة نفسها بتستنى
  /// لحد ما التطبيق يبقى مفتوح عشان ما تطلعش فوق شاشة القفل.
  bool _whatsNewStarted = false;
  bool _whatsNewShown = false;
  List<AppChange> _pendingWhatsNew = const <AppChange>[];

  Future<void> _startWhatsNewCheck() async {
    if (_whatsNewStarted || !mounted) return;
    _whatsNewStarted = true;

    bool hadPreviousInstall = false;
    try {
      hadPreviousInstall = await DatabaseService.instance.hasExistingUserData();
    } catch (_) {
      // قاعدة مقفولة: منقولش إنه مستخدم قديم من غير دليل.
    }
    final WhatsNewDecision decision =
        await WhatsNewStore(DatabaseService.instance).decide(
          currentVersion: appVersion.version,
          hadPreviousInstall: hadPreviousInstall,
        );
    if (!mounted || !decision.shouldShow) return;
    _pendingWhatsNew = decision.changes;
    _showWhatsNewWhenUnlocked();
  }

  void _onLockChanged() {
    // نفس اللحظة اللي القفل بيتفك فيها محتاجة حاجتين: شاشة «الجديد» اللي
    // كانت مستنية، وسؤال إذن الرسايل اللي مابيصحّش يطلع فوق قفل.
    if (_pendingWhatsNew.isNotEmpty) _showWhatsNewWhenUnlocked();
    if (!widget.lock.initializing && !widget.lock.locked) {
      unawaited(_maybeAskForSmsAccess());
    }
  }

  void _showWhatsNewWhenUnlocked() {
    if (_whatsNewShown || !mounted || _pendingWhatsNew.isEmpty) return;
    // مقفول أو لسه بيقرا إعداداته: الشاشة محايدة، ومش معنى إن التطبيق فتح
    // إن المستخدم شاف حاجة.
    if (widget.lock.initializing || widget.lock.locked) return;
    _whatsNewShown = true;
    unawaited(
      showWhatsNewSheet(
        context,
        version: appVersion.version,
        changes: _pendingWhatsNew,
      ),
    );
  }

  /// «الجديد في هذا الإصدار» من الإعدادات: نفس الشاشة، بنود النسخة الحالية،
  /// في أي وقت — مش مرة واحدة بس.
  void _showWhatsNewFromSettings() {
    final List<AppChange> changes = changelogForVersion(appVersion.version);
    if (changes.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('مفيش تغييرات مكتوبة للإصدار ده في سجل التغييرات.'),
          ),
        );
      return;
    }
    unawaited(
      showWhatsNewSheet(context, version: appVersion.version, changes: changes),
    );
  }

  Future<void> _initServices() async {
    await _loadCustomCategories();
    // الاسم قبل أول رسم بالأرقام: التحية تظهر كاملة من أول فريم بدل ما تنط
    // من «مرحباً» ل«مرحباً، فلان» بعد ما الشاشة تبان.
    await _loadUserName();
    await _refreshData();
    if (mounted) setState(() => isInitialLoading = false);
    await _drainNativeSmsInbox();
    // الحالة بتتقرا قبل الاستيراد عشان الشاشة تعرف من أول لحظة تقول الحقيقة.
    await _loadSmsAccess();
    await _catchUpInboxOnStartup();
    await _refreshData();
    unawaited(_reconcileSubscriptionReminders());
    _monitorConnectivity();
    await NotificationTrackerService.initialize(() async {
      await _refreshData();
    });
    // السؤالين آخر حاجة: الشاشة بقت مبنيّة والأرقام ظاهرة، فمفيش حوار بيدخل
    // وسط تحميل. واحد ورا التاني، مش فوق بعض — حوار فوق حوار بيبان كأن
    // التطبيق وقع.
    unawaited(_runFirstRunPrompts());
    // النسخة التلقائية بتتفحص بعد ما سلسلة قراءات الفتح تخلص، مش في أول
    // رسم: الفحص بيقرا من القاعدة، وقراءة زيادة في وسط قراءات الفتح بتقف
    // مستنية قفل قاعدة البيانات (sqflite بيحط مؤقت ١٠ ثواني على الانتظار)،
    // وده بيخلّي التطبيق يسيب مؤقت شغّال بعد ما الشاشة تتقفل.
    // والشغل الأسبوعي عند النظام بيتسجّل في نفس السلسلة بعدها، من الإعدادات
    // المحفوظة: لو النظام شاله، بيرجع موجود في أول فتح من غير ما المستخدم
    // يعمل حاجة. سلسلة واحدة، مش قراءتين متوازيتين.
    unawaited(
      _maybeRunAutoBackup().then((AutoBackupSettings? settings) {
        if (settings == null) return null;
        return applyAutoBackupSettings(
          settings: settings,
          scheduler: _autoBackupScheduler,
        );
      }),
    );
  }

  Future<void> _runFirstRunPrompts() async {
    await _maybeAskForSmsAccess();
    await _maybeAskForUserName();
  }

  /// بيقرا الاسم المحفوظ ويحدّث التحية لو اتغير.
  Future<void> _loadUserName() async {
    final String name = await readUserName(DatabaseService.instance);
    if (!mounted || name == _userName) return;
    setState(() => _userName = name);
  }

  /// أول فتح: السؤال مرة واحدة في عمر التثبيت.
  ///
  /// بيخرج من غير سؤال في تلات حالات: اتسأل قبل كده، أو الشاشة لسه مقفولة،
  /// أو اتعرض في الفتحة دي.
  Future<void> _maybeAskForUserName() async {
    if (!mounted || _userNamePromptShownThisRun) return;
    if (widget.lock.initializing || widget.lock.locked) return;
    if (await _userNameWasAsked()) return;
    if (!mounted) return;
    _userNamePromptShownThisRun = true;
    final String? entered = await _userNameDialog(firstRun: true);
    // العلامة بتتكتب للردين: «تخطي» قرار بيتحفظ، ولو الحوار اتقفل من غير رد
    // مابنكررش عليه في كل فتح.
    try {
      await markUserNameAsked(DatabaseService.instance);
      _userNameAskedBefore = true;
    } catch (error) {
      debugPrint('user name flag unwritable: $error');
    }
    if (!mounted || entered == null) return;
    await _applyUserName(entered);
  }

  /// العلامة بتتقرا مرة واحدة في الفتحة.
  Future<bool> _userNameWasAsked() async {
    final bool? cached = _userNameAskedBefore;
    if (cached != null) return cached;
    final bool asked = await userNameAsked(DatabaseService.instance);
    _userNameAskedBefore = asked;
    return asked;
  }

  /// بيحفظ الاسم (أو بيمسحه لو الخانة فاضية) ويحدّث التحية.
  Future<void> _applyUserName(String raw) async {
    final String name = normalizeUserName(raw);
    try {
      await writeUserName(DatabaseService.instance, name);
    } catch (error) {
      debugPrint('user name unwritable: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(UserNameText.saveFailed)));
      return;
    }
    if (!mounted) return;
    setState(() => _userName = name);
  }

  /// تعديل الاسم من الإعدادات: نفس الحوار، وأزرار المسح والإلغاء.
  Future<void> _editUserName() async {
    final String? entered = await _userNameDialog(firstRun: false);
    // إلغاء: مفيش تغيير. النص الفاضي معناه «امسح».
    if (entered == null) return;
    await _applyUserName(entered);
  }

  /// حوار الاسم. بيرجّع النص اللي المستخدم كتبه، أو نص فاضي لو تخطى/مسح،
  /// أو null لو قفل الحوار من غير رد.
  Future<String?> _userNameDialog({required bool firstRun}) =>
      showDialog<String>(
        context: context,
        barrierDismissible: !firstRun,
        builder: (BuildContext context) =>
            UserNameDialog(initialName: _userName, firstRun: firstRun),
      );

  /// بيقرا حالة الإذن من النظام ويحدّث الشاشة لو اتغيرت.
  Future<void> _loadSmsAccess() async {
    final SmsAccess access = await SmsAccessGateway.read();
    if (!mounted || access == _smsAccess) return;
    setState(() => _smsAccess = access);
  }

  /// سؤال أول فتح، مرة واحدة في عمر التثبيت.
  ///
  /// بيخرج من غير سؤال في تلات حالات: اتسأل قبل كده، أو النظام مش رادّ
  /// (`unknown`)، أو الشاشة لسه مقفولة.
  Future<void> _maybeAskForSmsAccess() async {
    if (!mounted || _smsPromptShownThisRun) return;
    if (widget.lock.initializing || widget.lock.locked) return;
    // القرار اللي مابيحتاجش قاعدة بيتم الأول: لو الإذن متفعّل أو الحالة مش
    // معروفة، مفيش سبب نلمس القاعدة أصلاً.
    if (_smsAccess != SmsAccess.denied) return;
    final bool askedBefore = await _smsWasAsked();
    if (!mounted) return;
    final SmsAccessPrompt prompt = SmsAccessPrompt(
      access: _smsAccess,
      askedBefore: askedBefore,
    );
    if (!prompt.askOnLaunch) return;
    _smsPromptShownThisRun = true;
    final bool? allow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => _smsAccessDialog(),
    );
    // العلامة بتتكتب قبل أي طلب، وبتتكتب للردين: «مش دلوقتي» معناها مفيش
    // سؤال تاني، ولو المستخدم قفل الحوار من غير رد مابنكررش عليه في كل فتح.
    try {
      await DatabaseService.instance.writeMeta(kSmsAccessAskedKey, '1');
      _smsAskedBefore = true;
    } catch (error) {
      debugPrint('SMS permission flag unwritable: $error');
    }
    if (allow != true) return;
    await _requestSmsAccess();
  }

  /// العلامة بتتقرا مرة واحدة في الفتحة، ولو القاعدة مش قادرة تقرا بنعتبر
  /// إننا سألنا: حوار على قراءة فاشلة أسوأ من مفيش حوار، والصف موجود برضه.
  Future<bool> _smsWasAsked() async {
    final bool? cached = _smsAskedBefore;
    if (cached != null) return cached;
    try {
      final bool asked =
          await DatabaseService.instance.readMeta(kSmsAccessAskedKey) == '1';
      _smsAskedBefore = asked;
      return asked;
    } catch (error) {
      debugPrint('SMS permission flag unreadable: $error');
      return true;
    }
  }

  /// حوار السؤال: سطر واحد يقول الإذن ده لمين، وزرار واضح للرفض.
  Widget _smsAccessDialog() {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        key: const Key('sms-access-dialog'),
        title: const Text(SmsAccessText.dialogTitle),
        content: const Text(SmsAccessText.dialogBody),
        actions: <Widget>[
          TextButton(
            key: const Key('sms-access-not-now'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text(SmsAccessText.notNow),
          ),
          FilledButton(
            key: const Key('sms-access-allow'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(SmsAccessText.allow),
          ),
        ],
      ),
    );
  }

  /// بيطلب الإذن، ولو اتفعّل بيستورد اللي وصل وهو مقفول على طول.
  Future<void> _requestSmsAccess() async {
    final SmsAccess access = await SmsAccessGateway.ask();
    if (!mounted) return;
    setState(() => _smsAccess = access);
    if (access.isGranted) {
      // الرسايل اللي وصلت والإذن ناقص ماقريتش؛ بنقراها دلوقتي بدل ما نستنى
      // إعادة فتح التطبيق.
      await _drainNativeSmsInbox();
      await _catchUpInboxOnStartup();
      await _refreshData();
      if (!mounted) return;
      _showSnack(SmsAccessText.grantedSnack);
      return;
    }
    if (access.isMissing) {
      _showSnack(
        access == SmsAccess.permanentlyDenied
            ? SmsAccessText.rowBodyBlocked
            : SmsAccessText.stillDenied,
      );
    }
  }

  Future<void> _onSmsAccessRowTap() async {
    final SmsAccessPrompt prompt = SmsAccessPrompt(
      access: _smsAccess,
      askedBefore: true,
    );
    if (prompt.tapOpensSettings) {
      bool opened = false;
      try {
        opened = await SmsAccessGateway.openSettings();
      } catch (error) {
        debugPrint('Opening app settings failed: $error');
      }
      if (!opened && mounted) _showSnack(SmsAccessText.settingsNotOpened);
      return;
    }
    await _requestSmsAccess();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// صف الرئيسية: بيقول إن الرسايل مش بتتقرا طول ما الإذن ناقص، وبيسيب طريق
  /// للتفعيل. مابيتشالش بالدوس عليه — الصف ده هو الطريق الوحيد بعد «مش دلوقتي».
  Widget _smsAccessRow() {
    final SmsAccessPrompt prompt = SmsAccessPrompt(
      access: _smsAccess,
      askedBefore: true,
    );
    if (!prompt.showHomeRow) return const SizedBox.shrink();
    final bool blocked = prompt.tapOpensSettings;
    final Color accent = blocked
        ? AppColors.debit(context)
        : const Color(0xFFF59E0B);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        // حدّ بلون التنبيه: الصف مش صف عادي في القايمة، ولازم يبان على
        // الخلفية الفاتحة من غير ظل تقيل.
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: accent.withOpacity(0.35)),
        ),
        child: InkWell(
          key: const Key('sms-access-row'),
          borderRadius: BorderRadius.circular(16),
          onTap: _onSmsAccessRowTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    blocked ? Icons.lock_outline : Icons.sms_failed_outlined,
                    color: accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        blocked
                            ? SmsAccessText.rowTitleBlocked
                            : SmsAccessText.rowTitleDenied,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        blocked
                            ? SmsAccessText.rowBodyBlocked
                            : SmsAccessText.rowBodyDenied,
                        style: TextStyle(
                          color: AppColors.secondaryText(context),
                          fontSize: 11,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  AppIcons.caretLeft,
                  color: AppColors.secondaryText(context),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// مطابقة تنبيهات التجديد مع الاشتراكات المحفوظة عند فتح التطبيق.
  ///
  /// الجدولة بعد إعادة التشغيل بيتولّاها النظام (ScheduledNotificationBoot
  /// Receiver في البلجن)، والمطابقة دي هي الشبكة التانية: اشتراك اتوقف أو
  /// اتشال والتنبيه بتاعه لسه مجدول بيتمسح هنا. فشلها مايوقفش فتح التطبيق،
  /// والتنبيهات حاجة إضافية على السجل مش أساس.
  Future<void> _reconcileSubscriptionReminders() async {
    try {
      final List<Map<String, dynamic>> subs = await DatabaseService.instance
          .savedSubscriptions();
      await reconcileSubscriptionReminders(subs);
    } catch (error) {
      debugPrint('REMINDER_STARTUP_FAILED >>> $error');
    }
  }

  /// تحميل تصنيفات المستخدم في الذاكرة عشان `categoryFor` يعرفها في كل شاشة.
  Future<void> _loadCustomCategories() async {
    try {
      final List<Map<String, dynamic>> rows = await DatabaseService.instance
          .customCategories();
      setCustomCategories(<AppCategory>[
        for (final Map<String, dynamic> row in rows)
          AppCategory(
            id: 'custom_${row['id']}',
            nameAr: (row['name'] ?? '').toString(),
            nameEn: (row['name'] ?? '').toString(),
            icon: AppIcons.tag,
            color: const Color(0xFF64748B),
            parent: row['parent']?.toString(),
            matches: <String>[(row['name'] ?? '').toString()],
          ),
      ]);
    } catch (_) {
      // قاعدة بيانات قديمة أو مقفولة: المنتقي بيشتغل بالتصنيفات الافتراضية.
    }
  }

  /// اسم تصنيف مستخدم بالفعل — سواء من الافتراضيين أو من تصنيفات المستخدم.
  /// بنمنعه بدل ما نسمح إنه يغطي تصنيف موجود من غير ما حد يشوف.
  bool _categoryNameTaken(String name) {
    final String n = name.trim().toLowerCase();
    if (n.isEmpty) return false;
    for (final AppCategory c in kAllCategories) {
      if (c.nameAr.trim().toLowerCase() == n ||
          c.nameEn.trim().toLowerCase() == n) {
        return true;
      }
    }
    return false;
  }

  /// صف «+ تصنيف جديد» في المنتقي: بيسأل عن الاسم، بيحفظه، وبيرجّعه مختار.
  Future<AppCategory?> _createCategoryFromPicker() async {
    final TextEditingController controller = TextEditingController();
    String? error;
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) {
          void submit() {
            final String clean = controller.text.trim();
            if (clean.isEmpty) {
              setDialogState(() => error = 'اكتب اسم للتصنيف');
              return;
            }
            if (_categoryNameTaken(clean)) {
              setDialogState(() => error = 'الاسم مستخدم');
              return;
            }
            Navigator.pop(context, clean);
          }

          return AlertDialog(
            title: const Text('تصنيف جديد'),
            content: TextField(
              key: const Key('new-category-name'),
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'اسم التصنيف',
                errorText: error,
              ),
              onSubmitted: (String value) => submit(),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                key: const Key('new-category-save'),
                onPressed: submit,
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );
    final String clean = (name ?? '').trim();
    if (clean.isEmpty) return null;
    await DatabaseService.instance.addCustomCategory(clean);
    await _loadCustomCategories();
    return categoryById(
      'custom_${kCustomCategories.first.id.replaceAll('custom_', '')}',
    );
  }

  Future<int> _drainNativeSmsInbox() async {
    const channel = MethodChannel('smart_wallet/sms_inbox');
    // A previous interrupted batch is retried before any newer batch. The loop
    // itself lives in sms_inbox.dart so its failure behaviour is unit tested.
    final result = await drainInbox(
      take: () => channel.invokeMethod<String>('takeInbox'),
      acknowledge: () async =>
          await channel.invokeMethod<bool>('ackInbox') == true,
      importSms: (InboxSms message) => DatabaseService.instance.importSms(
        message.sender,
        message.body,
        receivedAt: DateTime.tryParse(message.receivedAt),
      ),
      // رسالة المحلّل رفضها بتتحفظ قبل ما الدفعة تتفك: من غير كده الرسالة
      // الواحدة اللي مش مقروءة بتحبس الطابور كله، لأن الملف المنتظر هو
      // النسخة الوحيدة وكل فتح بياخده تاني، والرسايل اللي بتوصل بعده عمرها
      // ما تتاخد أصلاً. والرقم اللي بيرجع من المعالج هو اللي بيقرر: لو رسالة
      // واحدة مالهاش نسخة، الدفعة بتفضل على الجهاز.
      quarantine: (List<InboxSms> rejected) =>
          DatabaseService.instance.quarantineRejectedMessages(rejected),
    );
    if (result.malformed > 0) {
      // سجل مالهوش نص أصلاً: مفيش رسالة بتضيع، بس العدد بيتقال بدل ما السطر
      // يختفي في صمت.
      debugPrint(
        'SMS inbox skipped ${result.malformed} record(s) with no body',
      );
    }
    final bool batchKept = result.error != null || result.stoppedOnAckFailure;
    if (result.hasRejected) {
      // اللي بيتطبع هو اللي اتخزن فعلاً، والجملة التانية بتقول الدفعة فين.
      // السطر القديم كان بيقول «اتنقلت للمراجعة» حتى لما مفيش حاجة اتخزنت.
      debugPrint(
        'SMS inbox stored ${result.quarantined} of '
        '${result.rejected.length} unreadable message(s) for review; '
        '${batchKept ? 'batch stays on disk for the next pass' : 'batch released'}: '
        '${result.rejected.map((InboxSms m) => m.sender).join(', ')}',
      );
      if (result.quarantined > 0 && mounted) {
        final int pending = await DatabaseService.instance.pendingReviewCount();
        if (mounted) setState(() => reviewCount = pending);
      }
    }
    if (result.error != null) {
      // Keep the pending batch on disk so it can be retried next launch.
      debugPrint('Native SMS inbox sync failed: ${result.error}');
    } else if (!result.hasRejected && result.stoppedOnAckFailure) {
      debugPrint('SMS inbox batch was not acknowledged; it stays on disk');
    }
    return result.saved;
  }

  /// Imports bank SMS that arrived since the last launch and are not in the
  /// database yet.
  ///
  /// Android delivers no SMS_RECEIVED broadcast to a package that was
  /// force-stopped or has never been launched, so the durable queue never sees
  /// those messages. The system inbox still holds them, and the dedupe key
  /// stops a message the queue already imported from being stored twice.
  ///
  /// Only messages newer than the last import are taken. On a fresh install
  /// the floor is the install time, so a message that arrives between install
  /// and the first open is still imported; after an in-app wipe the floor is
  /// the wipe, so the old inbox cannot come back. Either way the older inbox is
  /// the archive: it stays behind «استيراد من الرسايل القديمة».
  Future<void> _catchUpInboxOnStartup() async {
    try {
      // نفس مصدر الحالة اللي الشاشة بتقرا منه، عشان الاستيراد والصف ما
      // يتناقضوش في نفس اللحظة.
      final SmsAccess access = await SmsAccessGateway.read();
      if (!access.isGranted) {
        // Worth a line: without it the inbox catch-up silently does nothing,
        // which looks exactly like "the message was never imported".
        debugPrint('Startup inbox catch-up skipped: sms permission is $access');
        return;
      }
      final InboxImportSummary summary = await _inboxImporter()
          .importNewSinceLastRun();
      if (summary.firstRun) {
        debugPrint(
          'Startup inbox catch-up: first launch on this install, '
          'imported ${summary.saved} message(s) that arrived after install, '
          'left ${summary.skippedOld} older one(s) behind the manual import',
        );
        return;
      }
      debugPrint(
        'Startup inbox catch-up scanned ${summary.scanned} inbox SMS, '
        'imported ${summary.saved}, duplicates ${summary.duplicates}, '
        'not bank ${summary.notBank}, older than last import '
        '${summary.skippedOld}',
      );
    } catch (error) {
      debugPrint('Startup inbox catch-up failed: $error');
    }
  }

  InboxBacklogImporter _inboxImporter() => InboxBacklogImporter(
    store: DatabaseService.instance,
    source: const SystemInboxSource(),
    firstInstallTime: _firstInstallTime,
  );

  /// وقت أول تثبيت التطبيق على الجهاز، من PackageManager. أول فتح بيستخدمه
  /// كأرضية للاستيراد: رسالة وصلت بعد التثبيت جديدة، واللي قبله أرشيف.
  /// لو النظام ماعطاش الرقم، بنرجع null والفتح الأول بيسيب الصندوق أرشيف.
  Future<DateTime?> _firstInstallTime() async {
    try {
      const MethodChannel channel = MethodChannel('smart_wallet/sms_inbox');
      final int? millis = await channel.invokeMethod<int>('firstInstallTime');
      if (millis == null || millis <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(millis);
    } catch (error) {
      debugPrint('Install time unavailable: $error');
      return null;
    }
  }

  Future<void> _monitorConnectivity() async {
    final connectivity = Connectivity();
    final result = await connectivity.checkConnectivity();
    if (!mounted) return;
    setState(() => isOnline = !result.contains(ConnectivityResult.none));

    // Avoid retaining duplicate listeners if connectivity monitoring is
    // initialized more than once during this State's lifetime.
    await _connectivitySubscription?.cancel();
    if (!mounted) return;
    _connectivitySubscription = connectivity.onConnectivityChanged.listen((
      List<ConnectivityResult> results,
    ) {
      if (mounted) {
        setState(() => isOnline = !results.contains(ConnectivityResult.none));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!shouldDrainInboxOnLifecycle(state)) {
      _stopInboxPolling();
      return;
    }
    // الإذن ممكن يتغيّر وإحنا بره التطبيق (المستخدم فعّله أو شاله من
    // الإعدادات)، فالرجوع بيقرا الحالة من جديد.
    unawaited(_refreshSmsAccessOnResume());
    // The receiver wrote the message to the queue while the app was open; import
    // it now and refresh, so it never needs a restart to appear.
    // الاستيراد الأول، وبعده فحص النسخة: الاتنين بيقروا من نفس القاعدة،
    // والتوازي بينهم بيخلي واحد يستنى قفل القاعدة بمؤقت.
    unawaited(_importQueuedSms().then((_) => _maybeRunAutoBackup()));
    _startInboxPolling();
  }

  /// بيرجع من الخلفية: لو الإذن اتفعّل وإحنا بره، بيستورد اللي فات على طول.
  Future<void> _refreshSmsAccessOnResume() async {
    final bool wasGranted = _smsAccess.isGranted;
    await _loadSmsAccess();
    if (!mounted || wasGranted || !_smsAccess.isGranted) return;
    await _drainNativeSmsInbox();
    await _catchUpInboxOnStartup();
    await _refreshData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.lock.removeListener(_onLockChanged);
    unawaited(_inboxEventsSubscription?.cancel());
    _homeScroll.dispose();
    _inboxEventsSubscription = null;
    _inboxPoller.close();
    unawaited(_connectivitySubscription?.cancel());
    _connectivitySubscription = null;
    super.dispose();
  }

  /// أول يوم في نافذة الحركات اللي الرقم بيتحسب منها: ٦٠ يوم ورا، أطول من
  /// عيّنة المعدل (٣٠) ومن أطول دورة مرتب (٣١) بهامش.
  static DateTime _moneyWindowStart() {
    final DateTime now = moneyTruthNow();
    return DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 60));
  }

  /// بيعيد حساب «تقدر تصرف النهاردة» وتوقع آخر الشهر والمسار من الحالة.
  ///
  /// بيتنادى جوّه `setState` عن قصد: الشاشة بترسم القيم الجديدة في نفس
  /// الدورة، ومفيش لحظة بتعرض فيها رقم قديم مع بيانات جديدة.
  void _recomputeMoneyTruth() {
    final DateTime now = moneyTruthNow();
    _spendToday = spendToday(
      accounts: accounts,
      transactions: _moneyTxs,
      plans: _plans,
      subscriptions: _moneySubs,
      paydayDay: _paydayDay,
      now: now,
    );
    _monthEnd = monthEndProjection(
      accounts: accounts,
      transactions: _moneyTxs,
      plans: _plans,
      subscriptions: _moneySubs,
      now: now,
    );
    _balancePath = balancePath(
      accounts: accounts,
      transactions: _moneyTxs,
      plans: _plans,
      subscriptions: _moneySubs,
      now: now,
    );
  }

  /// شيت «الرقم ده جاي منين»، ومنه لمسار الرصيد.
  Future<void> _explainSpendToday() async {
    final SpendToday? data = _spendToday;
    if (data == null) return;
    await showSpendTodaySheet(
      context,
      data: data,
      monthEnd: _monthEnd,
      onOpenPath: _openBalancePath,
    );
  }

  /// مسار الرصيد ٤٥ يوم. لو المسار لسه ما اتحسبش (أول فتحة قبل التحميل)،
  /// مابنفتحش صفحة فاضية.
  void _openBalancePath() {
    final BalancePath? path = _balancePath;
    final MonthEndProjection? end = _monthEnd;
    if (path == null || end == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BalancePathPage(
          path: path,
          monthEnd: end,
          incomeReminders: LocalIncomeReminderScheduler(),
        ),
      ),
    );
  }

  /// تعديل يوم المرتب من الإعدادات.
  ///
  /// الافتراضي «مش محدد» مش ١ ولا ٢٥: التطبيق مش عنده طريقة يعرف يوم مرتب
  /// حد، ويوم مخمّن بيخلي العدّاد كدب طول الشهر. المستخدم هو اللي يقوله.
  Future<void> _editPayday() async {
    final int? day = await showDialog<int>(
      context: context,
      builder: (BuildContext context) => PaydayDialog(initialDay: _paydayDay),
    );
    if (day == null) return;
    await DatabaseService.instance.writeMeta(
      kPaydayMetaKey,
      day <= 0 ? '' : '$day',
    );
    if (!mounted) return;
    setState(() {
      _paydayDay = day <= 0 ? null : day;
      _recomputeMoneyTruth();
    });
  }

  Future<void> _refreshData() async {
    try {
      final loadedAccounts = await DatabaseService.instance.getAccounts();
      // كل قراءات الفتح بتتبعت مع بعض: خمس رحلات متتالية للقاعدة بيطوّلوا
      // أول شاشة من غير أي فايدة.
      final List<Object?> loaded = await Future.wait<Object?>(<Future<Object?>>[
        DatabaseService.instance.transactionsPage(
          type: _txType,
          month: _txMonth,
          accountId: _txAccount == _txUnlinkedAccount ? null : _txAccount,
          unlinkedOnly: _txAccount == _txUnlinkedAccount,
          sort: _txSort,
          // تحديث الخلفية (الطابور كل ٥ ثواني) بيعيد قراءة اللي المستخدم
          // وصله، مش صفحة واحدة: غير كده القايمة بتنط من ١٢٠ صف لـ٥٠ كل ما
          // رسالة تدخل، والسطر «لسه فيه معاملات أقدم» يرجع يظهر.
          limit: transactions.length > _txPageSize
              ? transactions.length
              : _txPageSize,
          offset: 0,
        ),
        DatabaseService.instance.transactionsCount(
          type: _txType,
          month: _txMonth,
          accountId: _txAccount == _txUnlinkedAccount ? null : _txAccount,
          unlinkedOnly: _txAccount == _txUnlinkedAccount,
        ),
        DatabaseService.instance.linkedTotals(),
        DatabaseService.instance.unlinkedTransactionsCount(),
        DatabaseService.instance.transactionMonths(),
        DatabaseService.instance.pendingReviewCount(),
        DatabaseService.instance.merchantRuleCount(),
        DatabaseService.instance.reviewSimulatedTransactions(),
        DatabaseService.instance.getInstalmentPlans(),
        DatabaseService.instance.keywordCount(),
        DatabaseService.instance.savedSubscriptions(),
        DatabaseService.instance.transactionsSince(_moneyWindowStart()),
        DatabaseService.instance.readMeta(kPaydayMetaKey),
        DatabaseService.instance.readMeta(kNavySkinMetaKey),
        DatabaseService.instance.readMeta(kCoolSkinMetaKey),
      ]);
      final List<Map<String, dynamic>> loadedTxs =
          loaded[0]! as List<Map<String, dynamic>>;
      final int totalNow = loaded[1]! as int;
      final int txLimit = transactions.length > _txPageSize
          ? transactions.length
          : _txPageSize;
      final Map<String, double> totals = loaded[2]! as Map<String, double>;
      final int unlinkedCountNow = loaded[3]! as int;
      final List<DateTime> monthsNow = loaded[4]! as List<DateTime>;
      final int pendingReview = loaded[5]! as int;
      final int learnedRules = loaded[6]! as int;
      final int simulatedNow = (loaded[7]! as SimulatedCleanupReview).total;
      final List<InstalmentPlan> plansNow = loaded[8]! as List<InstalmentPlan>;
      final int keywordsNow = loaded[9]! as int;
      final List<Map<String, dynamic>> subsNow =
          loaded[10]! as List<Map<String, dynamic>>;
      final List<Map<String, dynamic>> moneyTxsNow =
          loaded[11]! as List<Map<String, dynamic>>;
      final int? paydayNow = parsePaydayDay(loaded[12] as String?);
      // الثيم الكحلي محفوظ في app_meta، والقراءة بتحصل مرة واحدة بس عند
      // أول تحميل: التحديث اللي بعد كل صفحة مابيرجعش يكتب فوق اللي
      // المستخدم اختاره من السويتش (وإلا الثيم بيرجع لغامق وهو بيدوس).
      final bool navyNow = (loaded[13] as String?) == '1';
      if (!_navySkinLoaded) {
        _navySkinLoaded = true;
        kNavySkin.value = navyNow;
      }
      final bool coolNow = (loaded[14] as String?) == '1';
      if (!_coolSkinLoaded) {
        _coolSkinLoaded = true;
        kCoolSkin.value = coolNow;
      }
      if (mounted) {
        setState(() {
          // الحساب اللي التصفية متعلّقة بيه ممكن يكون اتحذف. التصفية بترجع
          // «الكل» بدل ما القايمة تفضل فاضية من غير سبب ظاهر.
          if (_txAccount != null &&
              _txAccount != _txUnlinkedAccount &&
              !loadedAccounts.any(
                (Map<String, dynamic> a) => a['id'] == _txAccount,
              )) {
            _txAccount = null;
          }
          accounts = loadedAccounts;
          transactions = loadedTxs;
          _txMorePages = loadedTxs.length >= txLimit;
          _txTotal = totalNow;
          reviewCount = pendingReview;
          rulesCount = learnedRules;
          keywordsCount = keywordsNow;
          _linkedIncome = totals['income'] ?? 0;
          _linkedExpense = totals['expense'] ?? 0;
          _unlinkedCount = unlinkedCountNow;
          _simulatedCount = simulatedNow;
          _plans = plansNow;
          _moneySubs = subsNow;
          _moneyTxs = moneyTxsNow;
          _paydayDay = paydayNow;
          _recomputeMoneyTruth();
          _txMonths = monthsNow;
          loadErrorMessage = null;
        });
      }
    } catch (e) {
      debugPrint('REFRESH_FAILED >>> $e');
      if (mounted)
        setState(() => loadErrorMessage = 'تعذر قراءة بياناتك المحفوظة.');
    }
  }

  /// Imports the whole system inbox, old messages included, because the user
  /// asked for it from «استيراد من الرسايل القديمة».
  ///
  /// The count it reports is what actually landed: pressing it twice adds
  /// nothing the second time, and it says so.
  Future<void> _importOldSmsInbox() async {
    if (isSyncing) return;
    final bool confirmed = await _confirmOldSmsImport();
    if (!confirmed || !mounted) return;
    setState(() => isSyncing = true);
    // من غير finally، أي استثناء من قراءة صندوق الرسائل (بيحصل على أجهزة
    // معينة) كان بيسيب أيقونة المزامنة بتلف للأبد ومن غير أي رسالة.
    try {
      // نفس مسار الإذن اللي الرئيسية بتستخدمه: مكان واحد بيسأل النظام، عشان
      // الطلب اللي من هنا كمان يحدّث الصف والشريحة.
      SmsAccess access = _smsAccess;
      if (!access.isGranted) {
        access = await SmsAccessGateway.ask();
        if (mounted) setState(() => _smsAccess = access);
      }

      if (access == SmsAccess.permanentlyDenied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'إذن قراءة الرسائل مرفوض نهائياً؛ يرجى تفعيله من إعدادات التطبيق.',
              ),
            ),
          );
        }
        return;
      }

      if (!access.isGranted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('استيراد الرسايل القديمة محتاج إذن قراءة الرسائل.'),
            ),
          );
        }
        return;
      }

      // الطابور الداخلي الأول: رسالة وصلت والتطبيق مقفول ومكانتش في الصندوق
      // لأي سبب بتتسجل هنا، والعدّاد بيضمها للرقم اللي المستخدم بيشوفه.
      final int queued = await _drainNativeSmsInbox();
      final InboxImportSummary backlog = await _inboxImporter().importBacklog();
      final InboxImportSummary summary = InboxImportSummary(
        scanned: backlog.scanned,
        saved: backlog.saved + queued,
        duplicates: backlog.duplicates,
        notBank: backlog.notBank,
      );

      await _refreshData();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(oldSmsImportMessage(summary))));
      }
    } catch (e) {
      debugPrint('SYNC_FAILED >>> $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'فشل استيراد الرسايل القديمة. جرّب تاني، ولو المشكلة استمرت اقفل التطبيق وافتحه.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isSyncing = false);
    }
  }

  /// تأكيد قبل ما سنة رسايل تدخل السجل مرة واحدة. دوسة واحدة («استيراد»)
  /// وبعدها بيبدأ، ومكتوب فيها إن الأرصدة الحالية مش هتتغير.
  Future<bool> _confirmOldSmsImport() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('استيراد من الرسايل القديمة'),
          content: const Text(
            'هيقرا الرسائل البنكية اللي في صندوق الرسائل ويضيف اللي مش متسجل. '
            'القديم بيتضاف للسجل من غير ما يغيّر أرصدة حساباتك الحالية، '
            'والرسايل اللي بتوصل من دلوقتي بتتسجل لوحدها.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('استيراد'),
            ),
          ],
        ),
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _runMandatory1000MessagesTest() async {
    if (!kShowTestMenu) return;
    if (isRunning1000Test) return;
    setState(() => isRunning1000Test = true);
    try {
      final report = await DatabaseService.instance
          .runMandatory1000SmsBenchmark();
      await _refreshData();
      if (mounted) {
        showDialog<void>(
          context: context,
          builder: (context) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text('تقرير الاختبار الإلزامي (1000 رسالة)'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'إجمالي الرسائل المختبرة: ${report['total_tested']} رسالة',
                  ),
                  Text('رسائل صالحة ومحللة: ${report['parsed_valid']}'),
                  Text(
                    'رسائل مستبعدة (OTP / مرفوضة): ${report['filtered_out']}',
                  ),
                  Text('معاملات جديدة محفوظة: ${report['saved_new']}'),
                  Text('رسائل مكررة تم منعها: ${report['duplicates_ignored']}'),
                  Text('زمن التنفيذ: ${report['elapsed_ms']} مللي ثانية'),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('تمام'),
                ),
              ],
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isRunning1000Test = false);
    }
  }

  bool _simulatorCleanupRunning = false;

  Future<void> _confirmSimulatorCleanup() async {
    if (_simulatorCleanupRunning) return;
    _simulatorCleanupRunning = true;
    try {
      final db = DatabaseService.instance;
      final preview = await db.previewSimulatorCleanup();
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => SimulatorCleanupDialog(preview: preview),
      );
      if (confirmed != true || !mounted) return;
      final count = await db.applySimulatorCleanup(preview);
      if (count != null) await _refreshData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == null
                ? 'المعاملات اتغيّرت. راجع المعاينة تاني.'
                : 'اتحذفت $count معاملة تجريبية. الأرصدة زي ما هي.',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الحذف ماكملش. جرّب تاني.')),
        );
      }
    } finally {
      _simulatorCleanupRunning = false;
    }
  }

  /// تصدير الرسايل الخام: ملف بيخرج من التطبيق بإيد المستخدم.
  ///
  /// التطبيق مالوش صلاحية إنترنت، والملف بيوصل من منتقي النظام (SAF) أو شيت
  /// المشاركة. مفيش رفع هنا ولا في أي حتة تانية، ومفيش أي حاجة من غير نص
  /// الرسالة نفسها: مفيش جهات اتصال ولا معرّفات جهاز.
  Future<void> _exportRawMessages() async {
    List<RawMessage> messages;
    try {
      messages = await DatabaseService.instance.rawMessagesForExport();
    } catch (e) {
      debugPrint('RAW_EXPORT_READ_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تجهيز الرسايل. جرّب تاني.')),
      );
      return;
    }
    if (!mounted) return;
    if (messages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش رسايل محفوظة تتصدّر.')),
      );
      return;
    }

    final DateTime now = DateTime.now();
    final RawMessagesFile file = buildRawMessagesFile(
      messages,
      appVersion: appVersion.label,
      exportedAt: now,
    );
    final int simulated = messages.where((RawMessage m) => m.simulated).length;
    final String sizeText = file.byteCount < 1024 * 1024
        ? '${(file.byteCount / 1024).ceil()} كيلوبايت'
        : '${(file.byteCount / (1024 * 1024)).toStringAsFixed(1)} ميجابايت';
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        key: const Key('raw-export-dialog'),
        title: const Text('تصدير الرسايل الخام'),
        content: Text(
          '${arabicCounted(file.messageCount, one: 'رسالة', two: 'رسالتان', few: 'رسائل', many: 'رسالة')} (منهم $simulated من المحاكاة) في '
          '${file.parts.length == 1 ? 'ملف واحد' : '${file.parts.length} ملفات'}، '
          'حوالي $sizeText.\n\n'
          'الملف بيتحفظ على جهازك، والتطبيق مابيرفعوش ولا بيبعته لحاجة. '
          'إنت اللي تبعته.',
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('raw-export-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('raw-export-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(file.parts.length == 1 ? 'احفظ الملف' : 'جهّز الملفات'),
          ),
        ],
      ),
    );
    if (go != true) return;

    try {
      if (file.parts.length == 1) {
        final String name = rawMessagesFileName(1, 1, now);
        final String? savedPath = await FilePicker.platform.saveFile(
          dialogTitle: 'احفظ ملف الرسايل',
          fileName: name,
          type: FileType.any,
          bytes: Uint8List.fromList(utf8.encode(file.parts.first)),
        );
        if (savedPath == null) return; // المستخدم قفل النافذة من غير ما يحفظ.
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'خرجت ${arabicCounted(file.messageCount, one: 'رسالة', two: 'رسالتان', few: 'رسائل', many: 'رسالة')} في «$name». التطبيق مابعتش حاجة.',
            ),
          ),
        );
        return;
      }

      // الملف كبير: بيتقسّم أجزاء، وكلها بتخرج مع بعض في شيت المشاركة.
      final Directory dir = await Directory.systemTemp.createTemp(
        'raw-messages',
      );
      final List<XFile> files = <XFile>[];
      for (var i = 0; i < file.parts.length; i++) {
        final File part = File(
          p.join(dir.path, rawMessagesFileName(i + 1, file.parts.length, now)),
        );
        await part.writeAsString(file.parts[i], flush: true);
        files.add(XFile(part.path, mimeType: 'application/x-ndjson'));
      }
      await Share.shareXFiles(files, subject: 'الرسايل الخام');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'خرجت ${arabicCounted(file.messageCount, one: 'رسالة', two: 'رسالتان', few: 'رسائل', many: 'رسالة')} في ${file.parts.length} ملفات. التطبيق مابعتش حاجة.',
          ),
        ),
      );
    } catch (e) {
      debugPrint('RAW_EXPORT_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر حفظ الملف. جرّب تاني.')),
      );
    }
  }

  /// حفظ النسخة الاحتياطية في ملف يختار المستخدم مكانه (منتقي النظام)، عشان
  /// تفضل معاه بعد إعادة تثبيت التطبيق. مفيش أي صلاحية إضافية: منتقي النظام
  /// (SAF) هو اللي بيمنح الوصول للملف المختار بس.
  Future<void> _exportBackupToFile() async {
    try {
      final Uint8List backup = await DatabaseService.instance
          .exportBackupArchive();
      final DateTime now = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final String fileName =
          'smart-wallet-backup-${now.year}-${two(now.month)}-${two(now.day)}.zip';
      final String? savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'احفظ النسخة الاحتياطية',
        fileName: fileName,
        type: FileType.any,
        bytes: backup,
      );
      if (savedPath == null) return; // المستخدم قفل النافذة من غير ما يحفظ.
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'اتحفظت النسخة الاحتياطية في «$fileName». احتفظ بالملف في مكان تقدر توصله بعد إعادة التثبيت.',
          ),
        ),
      );
    } on WalletBackupPhotoError catch (e) {
      debugPrint('BACKUP_SAVE_PHOTO_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'النسخة ما اتحفظتش: فيه مشكلة في ملفات صور الفواتير أو حجم النسخة.',
          ),
        ),
      );
    } catch (e) {
      debugPrint('BACKUP_SAVE_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر حفظ ملف النسخة الاحتياطية. جرّب تاني.'),
        ),
      );
    }
  }

  /// استعادة النسخة الاحتياطية من ملف اختاره المستخدم.
  Future<void> _restoreBackupFromFile() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        dialogTitle: 'اختار ملف النسخة الاحتياطية',
        type: FileType.any,
        withData: false,
      );
      if (result == null || result.files.isEmpty) return; // اتلغى الاختيار.
      final PlatformFile picked = result.files.first;
      if (picked.size > maxWalletBackupBytes) {
        throw const FormatException('Backup is too large');
      }
      final Uint8List content;
      if (picked.bytes != null) {
        content = picked.bytes!;
      } else if (picked.path != null) {
        final file = File(picked.path!);
        if (await file.length() > maxWalletBackupBytes) {
          throw const FormatException('Backup is too large');
        }
        content = await file.readAsBytes();
      } else {
        throw const FormatException('الملف مش مقروء');
      }
      await DatabaseService.instance.restoreBackupBytes(content);
      await _refreshData();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تمت استعادة النسخة. البيانات المطابقة ما اتكررتش.'),
        ),
      );
    } on WalletBackupConflict catch (e) {
      debugPrint('BACKUP_RESTORE_CONFLICT >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('النسخة بتتعارض مع بيانات موجودة. ولا سجل اتغيّر.'),
        ),
      );
    } on WalletBackupPhotoError catch (e) {
      debugPrint('BACKUP_RESTORE_PHOTO_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'الاستعادة وقفت بسبب صور فواتير ناقصة أو غير صالحة. ولا سجل اتغيّر.',
          ),
        ),
      );
    } on FormatException catch (e) {
      debugPrint('BACKUP_RESTORE_BAD_FILE >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('الملف ده مش نسخة احتياطية صالحة للتطبيق.'),
        ),
      );
    } catch (e) {
      debugPrint('BACKUP_RESTORE_FAILED >>> $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر استرداد النسخة الاحتياطية. جرّب تاني.'),
        ),
      );
    }
  }

  void _showBackupRestoreModal() {
    final restoreController = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            top: 24,
            left: 20,
            right: 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'النسخ الاحتياطي والاستعادة',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'الملف فيه بيانات المحفظة وصور الفواتير. خليه في مكان آمن. '
                  'تقدر تستعيده على تثبيت جديد، أو لو البيانات الموجودة مطابقة للنسخة.',
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _exportBackupToFile,
                    icon: const Icon(AppIcons.cloudArrowUp),
                    label: const Text('حفظ نسخة كاملة (ZIP)'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF10B981)),
                    ),
                    onPressed: _restoreBackupFromFile,
                    icon: const Icon(AppIcons.arrowDown),
                    label: const Text('استعادة من ملف (ZIP أو JSON)'),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'معاك نسخة JSON قديمة؟ تقدر تلصقها هنا:',
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: restoreController,
                  maxLines: 3,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'كود JSON القديم',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF10B981)),
                    ),
                    onPressed: () async {
                      if (restoreController.text.trim().isNotEmpty) {
                        try {
                          final String raw = restoreController.text.trim();
                          // الصيغة القديمة مش بتحمل حقول التصنيف والمطابقة،
                          // فبنقول للمستخدم قبل ما يكمّل بدل ما الاستعادة
                          // تقول «تمت» وهي ضيّعت حقول.
                          final LegacyBackupScan scan = scanLegacyBackupJson(raw);
                          if (scan.needsWarning) {
                            final bool? proceed = await showDialog<bool>(
                              context: context,
                              builder: (BuildContext ctx) =>
                                  LegacyBackupWarningDialog(scan: scan),
                            );
                            if (proceed != true) return;
                          }
                          await DatabaseService.instance.restoreBackupJson(raw);
                          await _refreshData();
                          if (mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'تمت استعادة النسخة. البيانات المطابقة ما اتكررتش.',
                                ),
                              ),
                            );
                          }
                        } on WalletBackupConflict {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'النسخة بتتعارض مع بيانات موجودة. ولا سجل اتغيّر.',
                                ),
                              ),
                            );
                          }
                        } on WalletBackupPhotoError {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'اختار ملف ZIP عشان تستعيد صور الفواتير.',
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'صيغة النسخة الاحتياطية غير صحيحة.',
                                ),
                              ),
                            );
                          }
                        }
                      }
                    },
                    icon: Icon(
                      AppIcons.arrowUDownLeft,
                      color: AppColors.credit(context),
                    ),
                    label: Text(
                      'استعادة النسخة القديمة',
                      style: TextStyle(
                        color: AppColors.credit(context),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showSmsSimulatorModal() {
    // مفيش أي طريق للمحاكي في نسخة release: الزر نفسه kShowTestMenu، والده حزام
    // تاني لو حد نادى الدالة من مكان تاني.
    if (!kShowTestMenu) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          initialChildSize: 0.75,
          maxChildSize: 0.9,
          minChildSize: 0.5,
          expand: false,
          builder: (context, scrollController) => Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'مُحاكي رسائل البنوك والمحافظ (14 سيناريو واقعي)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          // حسابات تجريبية للتطوير بس: ممنوعة تماماً في release.
                          if (kDebugMode && accounts.isEmpty) {
                            await DatabaseService.instance.addAccount(
                              bankName: 'البنك التجاري الدولي - CIB',
                              accountType: 'credit_card',
                              last4: '6520',
                              initialBalance: 47700.00,
                            );
                            await DatabaseService.instance.addAccount(
                              bankName: 'البنك الأهلي المصري - NBE',
                              accountType: 'debit_card',
                              last4: benchmarkAccountSuffixes['NBE']!,
                              initialBalance: 28450.00,
                            );
                            await DatabaseService.instance.addAccount(
                              bankName: 'بنك مصر - Banque Misr',
                              accountType: 'bank_account',
                              last4: '3091',
                              initialBalance: 14200.00,
                            );
                            await DatabaseService.instance.addAccount(
                              bankName: 'فودافون كاش - VF-Cash',
                              accountType: 'wallet',
                              last4: '5678',
                              initialBalance: 1499.00,
                            );
                          }
                          int count = 0;
                          for (var item in allTestMessages) {
                            bool ok = await DatabaseService.instance
                                .simulateSms(item['sender']!, item['sms']!);
                            if (ok) count++;
                          }
                          await _refreshData();
                          if (mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'تم تنفيذ $count معاملة صالحة وتجاهل المرفوضة و OTP!',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('تشغيل الكل دفعة واحدة'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'حذف معاملات المحاكاة الآمنة',
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                      onPressed: _confirmSimulatorCleanup,
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: allTestMessages.length,
                    itemBuilder: (context, index) {
                      final item = allTestMessages[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(
                            item['label']!,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: MessageBodyText(
                            item['sms']!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: const Icon(
                            Icons.send,
                            color: Color(0xFF10B981),
                            size: 20,
                          ),
                          onTap: () async {
                            bool saved = await DatabaseService.instance
                                .simulateSms(item['sender']!, item['sms']!);
                            await _refreshData();
                            if (mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    saved
                                        ? 'تم تسجيل العملية وتحديث الرصيد بنجاح!'
                                        : 'تم تجاهل الرسالة (مرفوضة أو OTP أو مكررة).',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAddCardDialog() {
    // الاسم الافتراضي من السجل، بنفس الشكل اللي المنتقي بيرجّعه — «CIB»
    // لوحدها كانت بتكتب اسم مش موجود في السجل بعد ما الاسم بقى «... - مصر (CIB)».
    String selectedBank = bankEntryLabel(bankEntryFor('CIB')!);
    String selectedType = 'credit_card';
    // كتابات الحساب: كل كتابة بتتسجل شيب فوق المربع، والمربع بيفضل سطر واحد
    // مستني اللي بعدها. الترتيب محفوظ، وأول كتابة هي اللي بتتحفظ في العمود
    // القديم `accounts.last4`.
    final List<String> tails = <String>[];
    String? tailError;
    final TextEditingController tailInputController = TextEditingController();
    final TextEditingController balanceController = TextEditingController();
    final TextEditingController limitController = TextEditingController();
    final TextEditingController walletNumberController =
        TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) => Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              top: 24,
              left: 20,
              right: 20,
            ),
            // الشيت بقى بيطول مع كل كتابة بتتضاف، فلازم يتسحب: عمود مش متسحب
            // بيطلع شريط أوڤرفلو على الأجهزة القصيرة.
            child: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (BuildContext context, StateSetter setSheetState) {
                  // إضافة كتابة: بتتفحص قبل ما تبقى شيب، فاللي بيتسجل سليم
                  // دايمًا، والخطأ بيظهر تحت المربع اللي اتكتب فيه.
                  void addTail() {
                    // اللي بيتكتب ممكن يكون الرقم كامل (لصق)، والمقصود آخر
                    // أربع خانات منه. القص هنا، مش في الخانة.
                    final String raw = trailingLast4(
                      tailInputController.text.trim(),
                    );
                    final TailIssue? issue = tailIssue(raw);
                    if (issue != null) {
                      setSheetState(() => tailError = tailIssueMessage(issue));
                      return;
                    }
                    final String normalized = normalizeAccountTail(raw);
                    if (tails.contains(normalized)) {
                      setSheetState(() => tailError = 'الكتابة دي مضافة فوق');
                      return;
                    }
                    if (tails.length >= kMaxAccountTails) {
                      setSheetState(
                        () =>
                            tailError = 'الحد $kMaxAccountTails كتابات للحساب',
                      );
                      return;
                    }
                    // الكتابة اللي بتشبه حساب تاني مابتترفضش: صاحب الحساب هو
                    // اللي بيوصف حسابه، والتصادم بيتحل وقت الرسالة في قايمة
                    // المراجعة.
                    setSheetState(() {
                      tails.add(normalized);
                      tailInputController.clear();
                      tailError = null;
                    });
                  }

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'إضافة حساب أو بطاقة بنكية',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      // القائمة الكاملة من سجل البنك المركزي (37 بنك) مع لوجو
                      // لكل واحد، بدل القائمة القصيرة اللي كانت بتعرض 6.
                      InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () async {
                          final BankEntry? picked = await showBankPicker(
                            context,
                          );
                          if (picked == null) return;
                          setSheetState(
                            () => selectedBank = bankEntryLabel(picked),
                          );
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'البنك أو المحفظة',
                            border: OutlineInputBorder(),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  selectedBank.isEmpty
                                      ? 'اختر البنك'
                                      : selectedBank,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: selectedBank.isEmpty
                                        ? AppColors.secondaryText(context)
                                        : null,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.arrow_drop_down,
                                color: AppColors.secondaryText(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // النوع خمسة اختيارات منفصلة: «حساب بنكي جاري / توفير»
                      // كان اختيار واحد بمعنيين.
                      Text(
                        'نوع الحساب أو البطاقة',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondaryText(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final AccountTypeOption option in kAccountTypes)
                            AccountTypeChip(
                              key: Key('account-type-${option.value}'),
                              label: option.label,
                              selected: selectedType == option.value,
                              onTap: () => setSheetState(
                                () => selectedType = option.value,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'أرقام الحساب في رسائل البنك',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondaryText(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // الكتابات المسجّلة فوق المربع، كل واحدة ليها ×.
                      if (tails.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (int i = 0; i < tails.length; i++)
                                TailChip(
                                  key: Key('account-tail-chip-$i'),
                                  label: tails[i],
                                  onRemove: () => setSheetState(() {
                                    tails.removeAt(i);
                                    tailError = null;
                                  }),
                                ),
                            ],
                          ),
                        ),
                      TextField(
                        key: const Key('account-tail-input'),
                        controller: tailInputController,
                        keyboardType: TextInputType.text,
                        textCapitalization: TextCapitalization.characters,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (String _) => addTail(),
                        decoration: InputDecoration(
                          // العنوان من غير مثال: المثال مكانه الـhint جوّه
                          // الخانة، وواحد بس. قبل كده كان «(مثال: 6520 أو
                          // x007)» في العنوان، والاتنين بيتقروا كقيمة مكتوبة.
                          labelText: 'آخر أرقام الحساب',
                          // الـhint ديكور: مابيدخلش الـcontroller ومابيتحفظش.
                          hintText: kAccountTailExample,
                          // الباهت هو اللي بيفرّق الديكور عن اللي المستخدم كتبه.
                          hintStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.normal,
                            color: AppColors.secondaryText(context)
                                .withOpacity(0.55),
                          ),
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          errorText: tailError,
                          errorMaxLines: 2,
                          counterText: '',
                          // الإضافة جوّه الخانة: الكتابة بتتحول شيب فوقها
                          // والمربع بيفضل سطر واحد.
                          suffixIcon: IconButton(
                            key: const Key('account-tail-add'),
                            tooltip: 'سجّل الكتابة دي',
                            icon: const Icon(
                              Icons.add_circle_outline,
                              size: 20,
                              color: Color(0xFF10B981),
                            ),
                            onPressed: tails.length >= kMaxAccountTails
                                ? null
                                : addTail,
                          ),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${tails.length} من $kMaxAccountTails',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.secondaryText(context),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // الجملة دي بتوصف اللي الكود بيعمله دلوقتي: الكتابات
                          // بتتحفظ كلها، والمطابقة بتستخدمها كلها.
                          Expanded(
                            child: Text(
                              'X معناها خانة مقنّعة. التطبيق بيسجّل كل الكتابات وبيطابق بيها كلها.',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.secondaryText(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (selectedType == 'wallet') ...<Widget>[
                        TextField(
                          key: const Key('account-wallet-number'),
                          controller: walletNumberController,
                          keyboardType: TextInputType.phone,
                          textDirection: TextDirection.ltr,
                          onChanged: (_) => setSheetState(() {}),
                          decoration: InputDecoration(
                            labelText: 'رقم المحفظة (مثال: 01012345678)',
                            helperText:
                                normalizeWalletNumber(
                                  walletNumberController.text,
                                ).isEmpty
                                ? 'الرقم ده هو اللي بيربط رسايل المحفظة بالحساب، والذيل بيتحسب منه.'
                                : 'هيتحفظ: ${trailingLast4(walletNumberController.text)}',
                            helperMaxLines: 2,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      // الرصيد في كل الأنواع، بما فيهم الكارت: رصيد الكارت هو
                      // اللي عليه، مش المتاح. المتاح بيتحسب تحت ومابيتكتبش.
                      TextField(
                        key: const Key('account-money'),
                        controller: balanceController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: accountBalanceLabel(selectedType),
                          helperText: accountBalanceHelper(selectedType),
                          helperMaxLines: 2,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      if (isCreditCard(selectedType)) ...<Widget>[
                        const SizedBox(height: 8),
                        TextField(
                          key: const Key('account-credit-limit'),
                          controller: limitController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'الحد الائتماني',
                            helperText: 'أقصى حد البنك اداهولك',
                            helperMaxLines: 2,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        CreditAvailableLine(
                          balance: balanceController,
                          limit: limitController,
                        ),
                      ],
                      // سطر «المتاح للاستخدام» مش ملزوق في الزرار: ٢٤ مسافة
                      // تحته، فالزرار مايبقاش على حرف الشيت.
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () async {
                            final bool isWallet = selectedType == 'wallet';
                            final String typedWallet = walletNumberController
                                .text
                                .trim();
                            if (isWallet &&
                                normalizeWalletNumber(typedWallet).length < 9) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'رقم المحفظة لازم يكون رقم كامل، زي 01012345678.',
                                  ),
                                ),
                              );
                              return;
                            }
                            // المحفظة بتتعرف برقمها: الذيل بيتحسب من آخر أربع
                            // أرقام فيه. لو المستخدم سجّل كتابة بنفسه، بنسيبها.
                            if (isWallet && tails.isEmpty) {
                              setSheetState(
                                () => tails.add(trailingLast4(typedWallet)),
                              );
                            }
                            if (tails.isEmpty) {
                              // مفيش كتابة: الخطأ تحت المربع اللي بيتكتب فيه.
                              setSheetState(
                                () => tailError = tailIssueMessage(
                                  TailIssue.empty,
                                ),
                              );
                              return;
                            }
                            final double? typed = parseMoneyInput(
                              balanceController.text,
                            );
                            if (typed == null &&
                                balanceController.text.trim().isNotEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'الرصيد لازم يكون رقم، زي 12500 أو 12,500.00.',
                                  ),
                                ),
                              );
                              return;
                            }
                            double? typedLimit;
                            if (isCreditCard(selectedType)) {
                              typedLimit = parseMoneyInput(
                                limitController.text,
                              );
                              if (typedLimit == null &&
                                  limitController.text.trim().isNotEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'الحد الائتماني لازم يكون رقم، زي 50000 أو 50,000.00.',
                                    ),
                                  ),
                                );
                                return;
                              }
                            }
                            await DatabaseService.instance.addAccount(
                              bankName: selectedBank,
                              accountType: selectedType,
                              last4: tails.first,
                              initialBalance: typed ?? 0.0,
                              walletNumber:
                                  walletNumberController.text.trim().isEmpty
                                  ? null
                                  : walletNumberController.text.trim(),
                              creditLimit: typedLimit,
                              tails: tails,
                            );
                            await _refreshData();
                            if (mounted) Navigator.pop(context);
                          },
                          child: const Text(
                            'حفظ وتفعيل الربط التلقائي',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The card's theme, from the one table.
  ///
  /// `bank_name` is free text the user typed, so it goes through
  /// [bankThemeIdFor] first, which asks the register. A name nothing recognises
  /// keeps the neutral fallback instead of being given a bank's colours it
  /// never had: a purple card for an unnamed account read as if the app knew
  /// which bank it was.
  BankCardTheme _cardThemeFor(Map<String, dynamic> card) =>
      cardThemeFor(bankThemeIdFor((card['bank_name'] ?? '').toString()));

  String _getCardTypeLabel(String type) {
    switch (type) {
      case 'credit_card':
        return 'بطاقة ائتمان Titanium';
      case 'debit_card':
        return 'بطاقة خصم مباشر Platinum';
      case 'wallet':
        return 'محفظة إلكترونية';
      case 'bank_current':
        return 'حساب جاري';
      case 'bank_savings':
        return 'حساب توفير';
      default:
        return 'حساب بنكي';
    }
  }

  @override
  Widget build(BuildContext context) {
    // على الشاشات الضيقة (320dp) الأيقونات بتاكل مساحة العنوان، فبنضغطها
    // بدل ما العنوان يتقص حرفين.
    final bool compactHeader = MediaQuery.sizeOf(context).width < 380;
    final double actionSize = compactHeader ? 32 : 38;
    final double actionIconSize = compactHeader ? 19 : 22;
    final double totalBalance = calculateCashBalance(accounts);
    // نفس تعريف كارت مقارنة الشهور: الاسترداد والكاش باك مش دخل، بيقلّلوا
    // المصروف بدل ما يزوّدوا الدخل، عشان الرقمين في نفس الشاشة يتفقوا.
    // A move between his own accounts is neither income nor spending.
    // The home chips describe recorded movement on linked accounts only.
    // This is presentation: don't change available cash, analytics or rows.
    final double totalIncome = _linkedIncome;
    final double totalExpense = _linkedExpense;

    CrashLogger.instance.setScreen(
      const <String>['الرئيسية', 'التحليلات', 'الإعدادات'][_currentIndex],
    );
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 56,
        titleSpacing: 8,
        // FittedBox.scaleDown كان بيعصر العنوان لحد ما يبقى غير مقروء على 320dp
        // لما الأدوات بتاخد مساحة الهيدر كلها؛ القص بالنقط أوضح بكتير.
        // التحية بقت الاسم المحفوظ في الإعدادات: «مرحباً، الاسم» لو فيه اسم،
        // و«مرحباً» لوحدها لو مفيش. الاسم جاي من المستخدم وقت التشغيل، مش ثابت
        // في الكود — وtest/no_personal_name_test.dart لسه بيمنع أي اسم شخص
        // مكتوب في المصدر.
        title: Text(
          switch (_currentIndex) {
            0 => homeGreeting(_userName),
            1 => 'التحليلات',
            _ => 'الإعدادات',
          },
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        actions: [
          // الشريط اتقصّ عن قصد: مزامنة، إشعارات، تبديل الوضع، والقائمة.
          // القائمة كانت آخر أيقونة في شريط مزحوم بأدوات التطوير، فكانت
          // بتتقص على 360dp وصاحب المشروع مكانش شايفها خالص. أدوات التطوير بقت جوه
          // القائمة، فالشريط ثابت على 4 عناصر مهما كانت نسخة البناء.
          IconButton(
            tooltip: 'استيراد من الرسايل القديمة',
            iconSize: actionIconSize,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(
              width: actionSize,
              height: actionSize,
            ),
            icon: isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(AppIcons.arrowsClockwise),
            onPressed: _importOldSmsInbox,
          ),
          IconButton(
            tooltip: 'تفعيل قراءة إشعارات التطبيقات',
            iconSize: actionIconSize,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(
              width: actionSize,
              height: actionSize,
            ),
            icon: const Icon(AppIcons.bellRinging),
            onPressed: () async {
              final granted = await NotificationTrackerService.requestAccess();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    granted
                        ? 'تم تفعيل قراءة إشعارات التطبيقات'
                        : 'لم يتم تفعيل صلاحية الإشعارات',
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'تبديل الوضع الليلي والنهاري',
            iconSize: actionIconSize,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(
              width: actionSize,
              height: actionSize,
            ),
            icon: Icon(widget.isDarkMode ? AppIcons.sun : AppIcons.moon),
            onPressed: widget.onToggleTheme,
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() => _currentIndex = index);
          if (index == 1) unawaited(_ensureAnalyticsLoaded());
        },
        selectedItemColor: AppColors.brand(context),
        type: BottomNavigationBarType.fixed,
        // التلات تابات بنفس الشكل: نفس الأيقونة الخطية، والنشط بس بياخد
        // كبسولة بلون الهوية حواليها. قبل كده كان النشط بياخد أيقونة Fill،
        // وأيقونة «التحليلات» الممتلئة في الخط بتيجي جوه مربع — فكان شكل
        // التاب النشط مختلف من تاب لتاني.
        items: <BottomNavigationBarItem>[
          _navItem(AppIcons.house, 'الرئيسية', 0),
          _navItem(AppIcons.chartLineUp, 'التحليلات', 1),
          _navItem(AppIcons.gearSix, 'الإعدادات', 2),
        ],
      ),
      body: isInitialLoading
          ? _buildLoadingState()
          : loadErrorMessage != null && accounts.isEmpty && transactions.isEmpty
          ? _buildErrorState(loadErrorMessage!)
          : switch (_currentIndex) {
              0 => _buildHomeTab(totalBalance, totalIncome, totalExpense),
              1 => _buildAnalyticsTab(),
              _ => _buildSettingsTab(),
            },
    );
  }

  /// تاب الشريط السفلي: أيقونة خطية واحدة في الحالتين، والنشط بياخد
  /// كبسولة بلون الهوية حواليها. الشكل واحد للرئيسية والتحليلات والإعدادات،
  /// والحجم ثابت في الحالتين عشان التاب مايتحركش لما تتنقل.
  BottomNavigationBarItem _navItem(IconData icon, String label, int index) {
    final bool active = _currentIndex == index;
    // كبسولة النشط بقت أغمق في الفاتح (2.1.0): 4:1 مع خلفية الشريط بدل
    // 1.21:1، عشان الحالة النشطة تبان من غير الاعتماد على اللون لوحده.
    final ActivePill pill = AppColors.activePill(context);
    final Color ink = active ? pill.ink : AppColors.secondaryText(context);
    Widget tile({required bool selected}) => Container(
      height: 30,
      width: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? pill.fill : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Icon(icon, size: 22, color: ink),
    );
    return BottomNavigationBarItem(
      icon: tile(selected: false),
      activeIcon: tile(selected: true),
      label: label,
    );
  }

  // حالة التحميل الأولي: تمنع ظهور أرصدة صفرية قبل ما البيانات توصل.
  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 14),
          Text(
            'بيتم تحميل بياناتك المحفوظة...',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
        ],
      ),
    );
  }

  // حالة الخطأ: بتوضح إن القراءة فشلت وبتدي المستخدم إعادة محاولة بدل شاشة فاضية.
  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 36, color: Color(0xFFEF4444)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () async {
                setState(() {
                  isInitialLoading = true;
                  loadErrorMessage = null;
                });
                await _refreshData();
                if (mounted) setState(() => isInitialLoading = false);
              },
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  /// عنوان قسم موحّد: نفس المقاس والمسافات في كل أقسام الشاشة، عشان التسلسل
  /// البصري ما يختلفش من قسم لقسم.
  static const List<String> _arMonths = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  bool get _txFilterActive =>
      _txMonth != null ||
      _txType != 'all' ||
      _txSort != 'newest' ||
      _txAccount != null;

  void _clearTxFilter() {
    setState(() {
      _txMonth = null;
      _txType = 'all';
      _txSort = 'newest';
      _txAccount = null;
    });
    unawaited(_reloadTransactions());
  }

  /// اسم الحساب زي ما بيتكتب في التصفية وفي وصفها.
  String _txAccountLabel(int id) {
    if (id == _txUnlinkedAccount) return 'من غير حساب';
    for (final Map<String, dynamic> account in accounts) {
      if (account['id'] == id) {
        final bool closed = account['closed_at'] != null;
        return '${bankDisplayName('${account['bank_name']}')} • '
            '${account['last4']}${closed ? ' (مقفول)' : ''}';
      }
    }
    return 'حساب مش موجود';
  }

  /// بتعيد تحميل الصفحة الأولى بالتصفية الشغالة.
  Future<void> _reloadTransactions() async {
    try {
      final int? accountId = _txAccount == _txUnlinkedAccount
          ? null
          : _txAccount;
      final bool unlinkedOnly = _txAccount == _txUnlinkedAccount;
      final List<Map<String, dynamic>> rows = await DatabaseService.instance
          .transactionsPage(
            type: _txType,
            month: _txMonth,
            accountId: accountId,
            unlinkedOnly: unlinkedOnly,
            sort: _txSort,
            limit: _txPageSize,
            offset: 0,
          );
      final int total = await DatabaseService.instance.transactionsCount(
        type: _txType,
        month: _txMonth,
        accountId: accountId,
        unlinkedOnly: unlinkedOnly,
      );
      if (!mounted) return;
      setState(() {
        transactions = rows;
        _txMorePages = rows.length >= _txPageSize;
        _txTotal = total;
      });
    } catch (error) {
      debugPrint('TX_PAGE_FAILED >>> $error');
    }
  }

  /// الصفحة اللي بعدها، لما المستخدم يوصل لآخر اللي متحمّل.
  Future<void> _loadMoreTransactions() async {
    if (_txLoadingMore || !_txHasMore) return;
    _txLoadingMore = true;
    try {
      final List<Map<String, dynamic>> rows = await DatabaseService.instance
          .transactionsPage(
            type: _txType,
            month: _txMonth,
            accountId: _txAccount == _txUnlinkedAccount ? null : _txAccount,
            unlinkedOnly: _txAccount == _txUnlinkedAccount,
            sort: _txSort,
            limit: _txPageSize,
            offset: transactions.length,
          );
      if (!mounted) return;
      setState(() {
        transactions = <Map<String, dynamic>>[...transactions, ...rows];
        _txMorePages = rows.length >= _txPageSize;
      });
    } catch (error) {
      debugPrint('TX_PAGE_MORE_FAILED >>> $error');
    } finally {
      _txLoadingMore = false;
    }
  }

  /// التحليلات: كل الصفوف، مرة واحدة، أول ما التبويب يتفتح.
  Future<void> _ensureAnalyticsLoaded() async {
    if (_analyticsLoaded || _analyticsLoading) return;
    _analyticsLoading = true;
    try {
      final List<Object?> loaded = await Future.wait<Object?>(<Future<Object?>>[
        DatabaseService.instance.getTransactions(),
        DatabaseService.instance.getCategoryBudgets(),
        DatabaseService.instance.dismissedSubscriptions(),
        DatabaseService.instance.savedSubscriptions(),
      ]);
      if (!mounted) return;
      setState(() {
        _analyticsTransactions = loaded[0]! as List<Map<String, dynamic>>;
        _budgets = loaded[1]! as List<budget_rules.BudgetLimit>;
        _dismissedSubs = loaded[2]! as Set<String>;
        _savedSubs = loaded[3]! as List<Map<String, dynamic>>;
        _analyticsLoaded = true;
      });
    } catch (error) {
      debugPrint('ANALYTICS_LOAD_FAILED >>> $error');
    } finally {
      _analyticsLoading = false;
    }
  }

  /// الصفوف اللي على الشاشة: التصفية والترتيب والقص بقوا في قاعدة البيانات،
  /// فـ `transactions` هي الصفحة الأولى اللي اتقرت خلاص.
  List<Map<String, dynamic>> _visibleTransactions() => transactions;

  /// شاشة «كل العمليات»: نفس البيانات، بس بحث وفلاتر وتجميع بالتاريخ وتحيل
  /// أقدم بزرار. القسم اللي في الرئيسية بيفضل معاينة آخر الحركات.
  Future<void> _openAllTransactions() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TransactionsPage(
          load: (TransactionsFilter filter, int limit, int offset) =>
              DatabaseService.instance.transactionsSearch(
                query: filter.query,
                type: filter.type,
                month: filter.month,
                billsOnly: filter.billsOnly,
                unlinkedOnly: filter.unlinkedOnly,
                sort: filter.sort,
                limit: limit,
                offset: offset,
              ),
          count: (TransactionsFilter filter) =>
              DatabaseService.instance.transactionsSearchCount(
                query: filter.query,
                type: filter.type,
                month: filter.month,
                billsOnly: filter.billsOnly,
                unlinkedOnly: filter.unlinkedOnly,
              ),
          totals: (TransactionsFilter filter) =>
              DatabaseService.instance.transactionsSearchTotals(
                query: filter.query,
                type: filter.type,
                month: filter.month,
                billsOnly: filter.billsOnly,
                unlinkedOnly: filter.unlinkedOnly,
              ),
          months: () => DatabaseService.instance.transactionMonths(),
          accounts: accounts,
          onOpen: (Map<String, dynamic> tx) {
            unawaited(_showTransactionDetail(tx));
          },
        ),
      ),
    );
    if (!mounted) return;
    await _refreshData();
  }

  /// وصف التصفية الشغالة، الأهم الأول (النوع ثم الترتيب ثم الشهر) عشان لو
  /// اتقصّ في الزرار الصغير يفضل أول حاجة باينة.
  String _txFilterSummary() {
    final List<String> parts = <String>[];
    if (_txType == 'credit') parts.add('دخل');
    if (_txType == 'debit') parts.add('مصروف');
    if (_txAccount != null) parts.add(_txAccountLabel(_txAccount!));
    if (_txSort == 'oldest') parts.add('الأقدم أولاً');
    if (_txSort == 'amount') parts.add('الأكبر مبلغاً');
    if (_txMonth != null) parts.add(_arMonths[_txMonth!.month - 1]);
    return parts.join(' · ');
  }

  Future<void> _openTxFilter() async {
    final DateTime now = DateTime.now();
    final Set<String> seen = <String>{};
    final List<DateTime> months = <DateTime>[];
    // الشهور بتيجي من قاعدة البيانات، مش من الصفحة المحمّلة، عشان الشهر اللي
    // معاملاته لسه ماوصلتش مايغيبش من الفلتر.
    for (final DateTime d in <DateTime>[
      DateTime(now.year, now.month),
      ..._txMonths,
    ]) {
      if (d.year > 1970 && seen.add('${d.year}-${d.month}')) months.add(d);
    }
    months.sort((a, b) => b.compareTo(a));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setSheet) {
          Widget chip(String label, bool on, VoidCallback tap, {Key? key}) =>
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  key: key,
                  label: Text(label),
                  selected: on,
                  onSelected: (_) {
                    tap();
                    setSheet(() {});
                    // التصفية بقت في القاعدة، فكل تغيير بيعيد تحميل
                    // الصفحة الأولى.
                    unawaited(_reloadTransactions());
                  },
                ),
              );
          Widget group(String title, List<Widget> chips) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: chips),
                ),
              ],
            ),
          );
          return Directionality(
            textDirection: TextDirection.rtl,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    group('الشهر', <Widget>[
                      chip(
                        'الكل',
                        _txMonth == null,
                        () => setState(() => _txMonth = null),
                        key: const Key('tx-month-all'),
                      ),
                      for (final DateTime m in months)
                        chip(
                          '${_arMonths[m.month - 1]} ${m.year}',
                          _txMonth != null &&
                              _txMonth!.year == m.year &&
                              _txMonth!.month == m.month,
                          () => setState(() => _txMonth = m),
                        ),
                    ]),
                    group('النوع', <Widget>[
                      chip(
                        'الكل',
                        _txType == 'all',
                        () => setState(() => _txType = 'all'),
                      ),
                      chip(
                        'دخل',
                        _txType == 'credit',
                        () => setState(() => _txType = 'credit'),
                      ),
                      chip(
                        'مصروف',
                        _txType == 'debit',
                        () => setState(() => _txType = 'debit'),
                        key: const Key('tx-type-debit'),
                      ),
                    ]),
                    if (accounts.isNotEmpty)
                      group('الحساب', <Widget>[
                        chip(
                          'الكل',
                          _txAccount == null,
                          () => setState(() => _txAccount = null),
                          key: const Key('tx-account-all'),
                        ),
                        // مجموعة واحدة واختيار واحد: اختيار حساب بيلغي
                        // «من غير حساب» والعكس، فمستحيل يختار الاتنين مع
                        // بعض ويطلع بقايمة فاضية من غير سبب.
                        chip(
                          'من غير حساب',
                          _txAccount == _txUnlinkedAccount,
                          () => setState(() => _txAccount = _txUnlinkedAccount),
                          key: const Key('tx-account-unlinked'),
                        ),
                        for (final Map<String, dynamic> account in accounts)
                          chip(
                            _txAccountLabel(account['id'] as int),
                            _txAccount == account['id'],
                            () => setState(
                              () => _txAccount = account['id'] as int,
                            ),
                            key: Key('tx-account-${account['id']}'),
                          ),
                      ]),
                    group('الترتيب', <Widget>[
                      chip(
                        'الأحدث أولاً',
                        _txSort == 'newest',
                        () => setState(() => _txSort = 'newest'),
                      ),
                      chip(
                        'الأقدم أولاً',
                        _txSort == 'oldest',
                        () => setState(() => _txSort = 'oldest'),
                      ),
                      chip(
                        'الأكبر مبلغاً',
                        _txSort == 'amount',
                        () => setState(() => _txSort = 'amount'),
                      ),
                    ]),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('تمام'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// عنوان «أحدث المعاملات» وجنبه زرار واحد صغير. لما فيه تصفية شغالة الزرار
  /// بيتلوّن وبيكتب هي إيه، ومعاه × بتمسحها بلمسة.
  Widget _txHeader() {
    final bool active = _txFilterActive;
    final Color accent = Theme.of(context).colorScheme.primary;
    // العنوان في سطر لوحده، والأزرار في سطر تحته: «الكل» جنب زرار التصفية.
    // قبل كده كانوا في سطر واحد، واسم حساب طويل في زرار التصفية كان بيزق
    // العنوان فينزل سطرين. كده العنوان بيفضل سطر واحد مهما طال اسم الحساب.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          'أحدث المعاملات التلقائية',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            // «الكل» بيفتح شاشة كل العمليات. القسم ده بيفضل معاينة آخر
            // الحركات، والشاشة الكاملة هي اللي فيها البحث والفلاتر والتجميع.
            InkWell(
              key: const Key('tx-open-all'),
              borderRadius: BorderRadius.circular(24),
              onTap: _openAllTransactions,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'الكل',
                        style: TextStyle(
                          fontSize: 12,
                          color: accent,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(AppIcons.caretLeft, size: 12, color: accent),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Tooltip(
                message: active ? _txFilterSummary() : 'تصفية وفرز',
                child: Container(
                  decoration: BoxDecoration(
                    color: active ? accent.withOpacity(0.16) : null,
                    border: Border.all(color: accent.withOpacity(0.5)),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      InkWell(
                        key: const Key('tx-filter-button'),
                        borderRadius: BorderRadius.circular(24),
                        onTap: _openTxFilter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(
                              start: 12,
                              end: active ? 4 : 12,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                if (!active) ...<Widget>[
                                  Icon(Icons.tune, size: 16, color: accent),
                                  const SizedBox(width: 6),
                                ],
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 120,
                                  ),
                                  child: Text(
                                    active ? _txFilterSummary() : 'تصفية',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: accent,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (active)
                        InkWell(
                          key: const Key('tx-filter-clear'),
                          borderRadius: BorderRadius.circular(24),
                          onTap: _clearTxFilter,
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Icon(Icons.close, size: 18, color: accent),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// شارة البنك في صف المعاملة: لوجو البنك نفسه على بلاطة.
  ///
  /// البلاطة مش زينة: أغلب لوجوهات البنوك حبر غامق أو أبيض بالكامل، وعلى صف
  /// غامق اللوجو الغامق بيختفي واللوجو الأبيض بيبان. عشان كده كل لوجو بيقعد
  /// على بلاطة لونه بتحدده `needsLightPlate` في `bank_logo.dart`، ومفيش لوجو
  /// عريان على لون الصف. والمقاس 26 لأن الـ24 هو أرضية الوضوح مش أفضله.
  ///
  /// البنك اللي مالوش لوجو في السجل (فودافون كاش مثلاً، السجل فيه 37 بنك ومفيش
  /// محافظ) بياخد الكود النصي بتاعه، فالمكان مايفضلش فاضي أبداً.
  Widget _bankMark(String? sender) {
    final String raw = (sender ?? '').trim();
    if (raw.isEmpty) return const SizedBox.shrink();
    final String letters = bankMarkLetters(raw);
    if (letters.isEmpty) return const SizedBox.shrink();
    return BankLogo(
      number: bankNumberFor(raw) ?? 0,
      height: 26,
      fallbackLetters: letters,
    );
  }

  Widget _buildHomeTab(double totalBalance, double income, double expense) {
    // مفتاح للقايمة: اختبار المصفوفة بيلفّ لحد «الكل» تحت، ومحتاج يعرف
    // يلفّ أي Scrollable بدل ما يخمّن.
    return ListView(
      key: const Key('home-list'),
      controller: _homeScroll,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        // الرقم الأول في الشاشة: تقدر تصرف كام النهاردة. إجمالي الرصيد تحته
        // لأنه الحقيقة اللي الرقم مبني عليها، مش السؤال اللي المستخدم بيسأله.
        if (_spendToday != null) ...<Widget>[
          SpendTodayCard(
            data: _spendToday!,
            monthEnd: _monthEnd,
            onExplain: _explainSpendToday,
          ),
          const SizedBox(height: 14),
        ],
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                DesignTokens.of(context).hero,
                DesignTokens.of(context).heroEnd,
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(AppRadius.hero),
            boxShadow: [
              BoxShadow(
                color: DesignTokens.of(context).hero.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              const Text(
                'إجمالي الرصيد المتاح',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 6),
              MoneyText(
                formatMoney(totalBalance),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.arrow_upward,
                            color: Color(0xFF34D399),
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.center,
                              child: MoneyText(
                                'إضافة: +${formatMoney(income, decimals: false)}',
                                style: const TextStyle(
                                  color: Color(0xFF34D399),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.arrow_downward,
                            color: Color(0xFFF87171),
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.center,
                              child: MoneyText(
                                'خصم: -${formatMoney(expense, decimals: false)}',
                                style: const TextStyle(
                                  color: Color(0xFFF87171),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'من الحسابات المربوطة فقط',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.32),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white.withOpacity(0.18)),
                    ),
                    // الشريحة دي بتقول الحقيقة ولا حاجة: لو الإذن ناقص، الرسايل مش بتتقرا
                    // فعلاً، و«نشط» ساعتها كانت هتطمن المستخدم على حاجة مش شغالة.
                    child: Text(
                      _smsAccess.isMissing
                          ? SmsAccessText.trackingPaused
                          : SmsAccessText.trackingActive,
                      style: TextStyle(
                        color: _smsAccess.isMissing
                            ? const Color(0xFFFDE68A)
                            : const Color(0xFF6EE7B7),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.32),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white.withOpacity(0.18)),
                    ),
                    // شريحة واحدة معناها واحد: الحفظ محلي. «متصل» كانت بتخلط حالة الشبكة
                    // بالخصوصية في نفس الشريحة.
                    child: Text(
                      '● حفظ محلي 100%',
                      style: TextStyle(
                        color: const Color(0xFFBFDBFE),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // صف الإذن تحت كارت الرصيد على طول: أول حاجة المستخدم يشوفها لو
        // التطبيق مش بيقرا رسايله، مش محتاجة سكرول ولا بحث في الإعدادات.
        // لما الإذن مظبوط الصف مش بيترسم خالص.
        _smsAccessRow(),
        // الكارت بيتحط تحت كارت الرصيد على طول، والـ٢٢ اللي بعده هي نفس
        // المسافة اللي كانت بين الرصيد وقسم البطاقات قبل ما الكارت يتولد.
        // لما مفيش خطط الكارت مش بيترسم، والمسافة بتفضل زي ما هي.
        // الكارت دايماً موجود: من غيره أول خطة تقسيط ماليهاش طريق من
        // الواجهة.
        InstalmentsHomeCard(plans: _plans, onTap: () => _openInstalments()),
        const SizedBox(height: 22),
        SectionHeader(title: 'بطاقاتك وحساباتك'),
        const SizedBox(height: 12),
        // المحفظة بقت جزء من الرئيسية: الكاروسيل وصفوف الحسابات وزر الإضافة
        // كلهم هنا، مش في تبويب لوحدهم.
        ..._walletSections(),
        const SizedBox(height: 22),
        _txHeader(),
        const SizedBox(height: 6),
        if (transactions.isNotEmpty && _visibleTransactions().isEmpty)
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  const Text('مفيش معاملات تطابق التصفية دي.'),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('tx-filter-empty-reset'),
                    onPressed: () => setState(() {
                      _txMonth = null;
                      _txType = 'all';
                      _txSort = 'newest';
                    }),
                    child: const Text('اعرض كل المعاملات'),
                  ),
                ],
              ),
            ),
          )
        else if (transactions.isEmpty)
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              // الفاضي وإحنا مش بنقرا مش زي الفاضي في أسبوع هادي. لو الإذن
              // ناقص، السطر بيقول كده بدل ما يعدّي الفاضي على إنه مفيش حركة.
              child: Text(
                _smsAccess.isMissing ? SmsAccessText.emptyNoPermission : 'لا توجد معاملات مسجّلة بعد. ستظهر هنا معاملاتك بعد استيراد رسائل البنك.',
              ),
            ),
          )
        else
          ..._visibleTransactions().map((tx) {
            final bool isCredit = tx['type'] == 'credit';
            final bool isTransfer = tx['type'] == 'transfer';
            final AppCategory cat = categoryFor(tx['category']?.toString());
            // التحويل بين حساباتك مش دخل ولا مصروف، فبياخد لون محايد ومن غير
            // إشارة + أو -.
            final Color amountColor = isTransfer
                ? AppColors.secondaryText(context)
                : (isCredit
                      ? AppColors.credit(context)
                      : AppColors.debit(context));
            final String title = (tx['title'] ?? '').toString();
            return GestureDetector(
              onTap: () => _showTransactionDetail(tx),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cat.color.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(cat.icon, color: cat.color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // شارة البنك جنب الاسم على نفس السطر، مش مربع تاني في
                          // أول الصف: المربع الكبير فضل لأيقونة التصنيف.
                          Row(
                            children: [
                              _bankMark(tx['source_sender']?.toString()),
                              const SizedBox(width: 6),
                              // على ٣٢٠ الاسم اللاتيني كان بيتكسر في نص الكلمة
                              // («CARREFOU / R EGYPT»)، ولما خليته LTR طلع بره
                              // مساحته فوق المبلغ لأن الكلمة الطويلة مابتقبلش
                              // تتقص. الحل زي اسم البنك على الكارت: سطر واحد
                              // بيصغر لحد ما يدخل، والاتجاه LTR للأسماء
                              // اللاتينية عشان الاسم يتقري من أوله.
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    textDirection: textDirectionFor(title),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          // السطر التاني مابيكررش العنوان: لما العنوان يكون نوع
                          // العملية («سحب ATM») مفيش تصنيف تحتيه يتقال.
                          Text(
                            isOperationTitle(title)
                                ? 'رسالة SMS'
                                : '${cat.label} • رسالة SMS',
                            style: TextStyle(
                              color: AppColors.secondaryText(context),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    MoneyText(
                      '${isTransfer ? '' : (isCredit ? '+' : '-')}${formatMoney(tx['amount'] as num, withCurrency: false)}',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: amountColor,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        // آخر القايمة: بتقول إن فيه معاملات أقدم لسه مااتحمّلتش، وبتفضل
        // موجودة طول ما فيه حاجة تحتها عشان السحب ميبقاش تخمين.
        if (_txHasMore)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 18),
            child: Center(
              child: Text(
                _txLoadingMore
                    ? 'بيحمّل معاملات أقدم…'
                    : 'لسه فيه معاملات أقدم — اسحب لتحميل المزيد',
                key: const Key('tx-load-more'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// التحليلات: الأرقام والاتجاهات مش حركة اليوم. الحلقة ومقارنة الشهور
  /// اتنقلوا هنا من الرئيسية عشان كل صفحة تبقى عن حاجة واحدة.
  Widget _buildAnalyticsTab() {
    // قسم التحليلات كله بيتكلم عن الفترة اللي المستخدم اختارها من الشريط
    // فوق، بنفس التصنيفات اللي في categories.dart. الهيدر والحلقة والترتيب
    // بيتحسبوا من نفس الفترة ونفس الإجمالي، فالرقم اللي في الهيدر هو نفسه
    // اللي في الحلقة. قبل كده الحلقة كانت بتلمّ كل تصنيف بعد التالت في
    // «أخرى»، فكانت بتقول 55% والصف تحتها يقول 51% لنفس التصنيف.
    // قواعد الصرف في spending.dart: خصومات الفترة، والتحويل بين حساباتك مش
    // منها. نفس الدالة بتغذّي الهيدر والحلقة والترتيب.
    final DateTime now = analyticsNow();
    final DateRange range = resolveAnalyticsRange(_analyticsRange, now);
    final PeriodTotals totals = periodTotals(_analyticsTransactions, range);
    // عدد الحركات بيفرّق بين فترة فاضية وفترة كلها تحويلات بين حساباتك،
    // والاتنين أرقامهم صفر. الشاشة بتقول أي واحدة فيهم.
    final int movements = countInRange(_analyticsTransactions, range);
    final List<Map<String, dynamic>> rangeDebits = spendingTransactionsIn(
      _analyticsTransactions,
      range,
    );
    final Map<String, double> spend = spendingByCategoryIn(
      _analyticsTransactions,
      range,
    );
    final List<AppCategory> slices =
        kCategories.where((AppCategory c) => (spend[c.id] ?? 0) > 0).toList()
          ..sort(
            (AppCategory a, AppCategory b) =>
                (spend[b.id] ?? 0).compareTo(spend[a.id] ?? 0),
          );
    final List<double> amounts = <double>[
      for (final AppCategory c in slices) spend[c.id] ?? 0,
    ];
    final double totalCat = amounts.fold(0.0, (double s, double v) => s + v);

    // نفس تقريب الصفوف اللي تحت: (المبلغ / الإجمالي * 100).round()، عشان
    // الرقم اللي في اللجند يطابق الرقم اللي في القائمة بالحرف.
    // النسب بتتوزّع بنفس طريقة تقريب الصفوف، فبتجمع 100 بالظبط زي ما كانت.
    final List<int> percents = roundedPercents(amounts);

    // مفتاح للقايمة: اختبار المصفوفة بيلفّ لحد كارت الميزانيات، ومحتاج
    // Scrollable معيّن يلفّه بدل ما يخمّن واحد من الشاشة.
    return ListView(
      key: const Key('analytics-list'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        PeriodSelector(
          range: _analyticsRange,
          transactions: _analyticsTransactions,
          now: now,
          onChanged: (AnalyticsRange picked) =>
              setState(() => _analyticsRange = picked),
        ),
        const SizedBox(height: 10),
        _periodSummaryCard(totals, movements),
        const SizedBox(height: 14),
        _planningCard(),
        const SizedBox(height: 14),
        CommitmentsSection(
          plans: _plans,
          subscriptions: _savedSubs,
          accounts: accounts,
          transactions: _analyticsTransactions,
          onOpenBills: _openBills,
          onOpenForecast: _openForecast,
          onOpenCalendar: _openCommitmentsCalendar,
        ),
        const SizedBox(height: 22),
        SectionHeader(title: 'تحليل المصاريف'),
        const SizedBox(height: 4),
        Text(
          '${_analyticsRange.labelAr} — توزيع إجمالي الخصومات قبل خصم الاستردادات والكاش باك',
          key: const Key('analytics-spend-subtitle'),
          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final ring = SizedBox(
                width: 100,
                height: 100,
                child: CustomPaint(
                  painter: CategoryRingPainter(
                    percentages: percents.map((int p) => p / 100).toList(),
                    colors: slices.map((AppCategory c) => c.color).toList(),
                  ),
                ),
              );
              final legend = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (var i = 0; i < slices.length; i++)
                    _buildLegendItem(
                      slices[i].nameAr,
                      totalCat > 0 ? '${percents[i]}%' : '—',
                      slices[i].color,
                      icon: slices[i].icon,
                    ),
                  if (slices.isEmpty)
                    Text(
                      'مفيش مصاريف متسجلة في الفترة دي، فمفيش توزيع يتعرض.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                ],
              );
              if (constraints.maxWidth < 250) {
                return Column(
                  children: [ring, const SizedBox(height: 14), legend],
                );
              }
              return Row(
                children: [
                  ring,
                  const SizedBox(width: 16),
                  Expanded(child: legend),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        // الترتيب التنازلي تحت الحلقة، مش بدالها.
        SectionHeader(title: 'المصاريف بالترتيب'),
        const SizedBox(height: 10),
        AnalyticsBreakdown(transactions: rangeDebits),
        const SizedBox(height: 22),
        // مقارنة الشهور بتفضل شهرية بطبيعتها: بتقارن شهور كاملة ببعض، وفيها
        // اختيار ٣ أو ٤ أو ٦ شهور. تحويلها لأسبوع محتاج قواعد جديدة (يعني
        // إيه «٣ شهور» لما الفترة أسبوع؟)، فبتفضل زي ما هي، بس بعنوان وسطر
        // بيقولوا ده بصراحة. السكوت هنا هو اللي كان بيخلي الهيدر يقول «أمس»
        // والكارت تحته يقول «صافي ديسمبر» من غير ما حد يفهم ليه.
        SectionHeader(title: 'مقارنة الشهور'),
        const SizedBox(height: 4),
        Text(
          'مقارنة شهرية كاملة، مش بتتأثر بالفترة المختارة فوق.',
          key: const Key('analytics-month-compare-note'),
          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
        ),
        const SizedBox(height: 10),
        MonthCompareCard(transactions: _analyticsTransactions, now: now),
        const SizedBox(height: 22),
      ],
    );
  }

  /// كارت الميزانيات والاشتراكات في التحليلات: الحالة بس، والتفاصيل في صفحاتها.
  Widget _planningCard() {
    // نفس قواعد شاشة الميزانيات (tracks/budgets) عشان الرقم هنا والرقم هناك
    // مايختلفوش: مصدر واحد للحساب.
    final budget_rules.BudgetHealth health = budget_rules.budgetHealth(
      _budgets,
      _analyticsTransactions,
      now: DateTime.now(),
    );
    final int over = health.over;
    final List<SubscriptionSuggestion> suggestions = detectSubscriptions(
      _analyticsTransactions,
      dismissed: _dismissedSubs,
    );
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'ميزانيات واشتراكات',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              TextButton(
                key: const Key('analytics-open-budgets'),
                onPressed: _openBudgets,
                child: Text(_budgets.isEmpty ? 'حدّد ميزانية' : 'الميزانيات'),
              ),
            ],
          ),
          // الميزانية في التطبيق متعرّفة على الشهر، والاشتراك بيتجدد شهري،
          // فالكارت ده مابيتحركش مع الفترة اللي فوق. السطر ده بيقولها بدل ما
          // حد يفكر إن الرقم غلط.
          Text(
            'شهري، مش بيتأثر بالفترة المختارة فوق.',
            key: const Key('analytics-planning-note'),
            style: TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            health.budgeted == 0
                ? 'مفيش ميزانية محددة. الميزانية لتصنيف واحد، والمصروف بيتحسب عليه هو بس.'
                : (over == 0
                      ? '${health.budgeted} ميزانية، كلها في الحد.'
                      : '$over من ${health.budgeted} ميزانية عدّت الحد.'),
            key: const Key('analytics-budget-summary'),
            style: TextStyle(
              fontSize: 12,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  suggestions.isEmpty
                      ? (_savedSubs.isEmpty
                            ? 'مفيش اشتراكات مثبتة.'
                            : '${_savedSubs.length} اشتراك مثبّت.')
                      : '${suggestions.length} اشتراك محتمل من رسايلك.',
                  key: const Key('analytics-subs-summary'),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
              TextButton(
                key: const Key('analytics-open-subscriptions'),
                onPressed: _openSubscriptions,
                child: const Text('الاشتراكات'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// صفحة الفواتير والاشتراكات: الأقساط والاشتراكات المؤكدة في قايمة واحدة
  /// بالتاريخ. مش بتعمل اشتراك ومابتأكّدش اقتراح — دي صفحة «الاشتراكات».
  Future<void> _openBills() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => BillsPage(
          plans: _plans,
          subscriptions: _savedSubs,
          onOpenSubscriptions: () {
            Navigator.of(ctx).pop();
            _openSubscriptions();
          },
        ),
      ),
    );
  }

  /// صفحة توقع الرصيد: رصيد الحسابات ناقص الالتزامات ناقص الصرف المعتاد.
  Future<void> _openForecast() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => BalanceForecastPage(
          accounts: accounts,
          transactions: _analyticsTransactions,
          plans: _plans,
          subscriptions: _savedSubs,
        ),
      ),
    );
  }

  /// تقويم الالتزامات: شهر بشهر، والأقساط والاشتراكات على أيامها.
  Future<void> _openCommitmentsCalendar() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) =>
            CommitmentsCalendarPage(plans: _plans, subscriptions: _savedSubs),
      ),
    );
  }

  /// شاشة الميزانيات: واحدة بس في التطبيق، واللي في tracks/budgets.
  Future<void> _openBudgets() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => const BudgetHomePage(),
      ),
    );
    if (!mounted) return;
    final List<budget_rules.BudgetLimit> fresh = await DatabaseService.instance
        .getCategoryBudgets();
    if (mounted) setState(() => _budgets = fresh);
  }

  /// صفحة الاشتراكات والأقساط: تابين فوق بعض، والبيانات من نفس القاعدة.
  Future<void> _openInstalments({int tab = 0}) async {
    final List<InstSubscription> subs = <InstSubscription>[
      for (int i = 0; i < _savedSubs.length; i++)
        instSubscriptionFromRow(_savedSubs[i], i),
    ];
    final List<String> providers = <String>[
      for (final Map<String, dynamic> account in accounts)
        '${account['bank_name']} — ${_accountTypeArabic('${account['account_type']}')}',
    ];
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => InstalmentsPage(
          plans: _plans,
          subscriptions: subs,
          initialTab: tab,
          providers: providers,
          onReload: DatabaseService.instance.getInstalmentPlans,
          onRecordPayment: (int id) =>
              DatabaseService.instance.recordInstalmentPayment(id),
          onSetPlanReminder: (int id, bool enabled) =>
              DatabaseService.instance.setPlanReminder(id, enabled),
          onSetSubscriptionEnabled: (int id, bool enabled) async {
            await DatabaseService.instance.setSubscriptionEnabled(id, enabled);
            // الاشتراك الموقوف مايوصلهوش تنبيه، والشغّال يتظبط تنبيهه من جديد.
            if (enabled) {
              await _reconcileSubscriptionReminders();
            } else {
              await renewalNotifier.cancel(id);
            }
          },
          onAddPlan: (NewPlanRequest request) async {
            await DatabaseService.instance.addInstalmentPlan(
              providerName: request.providerName,
              providerMark: request.providerMark,
              monthlyAmount: request.monthlyAmount,
              instalmentCount: request.instalmentCount,
              startDate: request.startDate,
              purchasePrice: request.purchasePrice,
              downPayment: request.downPayment,
              categoryId: request.categoryId,
              financedAmount: request.financedAmount,
              ratePercent: request.ratePercent,
            );
          },
          loadPayments: (int id) =>
              DatabaseService.instance.instalmentPayments(id),
          onAddSubscription: () => _openSubscriptions(),
        ),
      ),
    );
    if (!mounted) return;
    final List<InstalmentPlan> fresh = await DatabaseService.instance
        .getInstalmentPlans();
    final List<Map<String, dynamic>> saved = await DatabaseService.instance
        .savedSubscriptions();
    if (!mounted) return;
    setState(() {
      _plans = fresh;
      _savedSubs = saved;
    });
  }

  /// نوع الحساب بالعربي، للجهة اللي في شاشة «خطة جديدة».
  String _accountTypeArabic(String type) {
    switch (type) {
      case 'credit':
        return 'بطاقة ائتمان';
      case 'debit':
        return 'بطاقة خصم';
      case 'wallet':
        return 'محفظة';
      case 'bank':
        return 'حساب بنكي';
      default:
        return type;
    }
  }

  Future<void> _openSubscriptions() async {
    final Map<int, Map<String, dynamic>> charges = await DatabaseService
        .instance
        .lastSubscriptionCharges();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => SubscriptionsPage(
          suggestions: detectSubscriptions(
            _analyticsTransactions,
            dismissed: _dismissedSubs,
          ),
          saved: _savedSubs,
          lastCharges: charges,
          onConfirm: (SubscriptionSuggestion suggestion) async {
            await DatabaseService.instance.saveSubscription(suggestion);
            final List<Map<String, dynamic>> subs = await DatabaseService
                .instance
                .savedSubscriptions();
            await reconcileSubscriptionReminders(subs);
          },
          onDismiss: (String merchantKey) async {
            await DatabaseService.instance.dismissSubscription(merchantKey);
            if (mounted) {
              setState(
                () => _dismissedSubs = <String>{..._dismissedSubs, merchantKey},
              );
            }
          },
          onRemoveSaved: (int id) async {
            await DatabaseService.instance.deleteSavedSubscription(id);
            // اشتراك اتشال: تنبيهه بيتلغي فوراً، مش يستنى إعادة تشغيل.
            await renewalNotifier.cancel(id);
            if (mounted) {
              setState(
                () => _savedSubs = <Map<String, dynamic>>[
                  for (final Map<String, dynamic> row in _savedSubs)
                    if (row['id'] != id) row,
                ],
              );
            }
          },
          onUnlinkCharge: (int subscriptionId, int chargeId) async {
            await DatabaseService.instance.unlinkSubscriptionCharge(chargeId);
            final List<Map<String, dynamic>> fresh = await DatabaseService
                .instance
                .savedSubscriptions();
            if (mounted) setState(() => _savedSubs = fresh);
            // الصف الجديد بيرجع للصفحة عشان سطر «الجاي» يتصلّح مكانه.
            return _subscriptionRow(fresh, subscriptionId);
          },
          onSetReminder: _setSubscriptionReminder,
          onSetReminderDays: _setSubscriptionReminderDays,
          onOpenNotificationSettings: openAppSettings,
        ),
      ),
    );
    if (!mounted) return;
    final List<Map<String, dynamic>> saved = await DatabaseService.instance
        .savedSubscriptions();
    if (mounted) setState(() => _savedSubs = saved);
  }

  /// تشغيل/إيقاف تذكير التجديد لاشتراك.
  ///
  /// إذن الإشعارات بيتطلب هنا — أول ما المستخدم يشغّل التذكير — مش عند فتح
  /// التطبيق. والنتيجة بترجع للصفحة عشان تقول للمستخدم إيه اللي حصل بالظبط.
  Future<ReminderToggleResult> _setSubscriptionReminder(
    int id,
    bool enabled,
  ) async {
    try {
      final List<Map<String, dynamic>> subs = await DatabaseService.instance
          .savedSubscriptions();
      final Map<String, dynamic>? row = _subscriptionRow(subs, id);
      if (row == null) return ReminderToggleResult.failed;
      if (!enabled) {
        await DatabaseService.instance.setSubscriptionReminder(
          id,
          enabled: false,
        );
        await renewalNotifier.cancel(id);
        return ReminderToggleResult.disabled;
      }
      final ReminderToggleResult result = await enableSubscriptionReminder(
        subscriptionId: id,
        label: '${row['label'] ?? ''}',
        amount: (row['amount'] as num?)?.toDouble() ?? 0,
        dueAt: DateTime.tryParse('${row['next_due_at'] ?? ''}'),
        daysBefore: reminderDaysOf(row),
      );
      if (result == ReminderToggleResult.granted ||
          result == ReminderToggleResult.grantedNothingToSchedule) {
        await DatabaseService.instance.setSubscriptionReminder(
          id,
          enabled: true,
        );
      }
      return result;
    } catch (error) {
      debugPrint('REMINDER_TOGGLE_FAILED >>> $error');
      return ReminderToggleResult.failed;
    }
  }

  Future<void> _setSubscriptionReminderDays(int id, int days) async {
    await DatabaseService.instance.setSubscriptionReminder(
      id,
      daysBefore: days,
    );
    await _reconcileSubscriptionReminders();
  }

  static Map<String, dynamic>? _subscriptionRow(
    List<Map<String, dynamic>> rows,
    int id,
  ) {
    for (final Map<String, dynamic> row in rows) {
      if ((row['id'] as num?)?.toInt() == id) return row;
    }
    return null;
  }

  /// ملخص أرقام الفترة المختارة في أول صفحة التحليلات: دخل، مصروف، والصافي.
  ///
  /// [movements] عدد الحركات في الفترة. الصفر هنا رقم حقيقي مش حالة تحميل،
  /// فالكارت بيقول تحت الأرقام إيه اللي جاب الصفر ده: مفيش حركات خالص، ولا
  /// حركات كلها تحويلات بين حساباتك. من غير السطر ده الشاشة اللي ملهاش
  /// بيانات شكلها شبه الشاشة اللي لسه بتحمّل.
  Widget _periodSummaryCard(PeriodTotals totals, int movements) {
    // الاسترداد مش دخل، فبيتعرض سطر لوحده بدل ما يتخبّى جوه المصروف: الصافي
    // بيتحسب دخل − مصروف + استرداد، واللي بيجمع بنفسه على الشاشة يوصل لنفس
    // الرقم.
    // الأربعة اللي بيتعرضوا لازم يجمعوا لبعضهم: الصافي بيتقرب من قيمته
    // الحقيقية، والتلاتة التانية بتتظبط بواحد جوه أو بره لو التقريب بوّظ
    // الجمع (spending.dart، roundedTotals). من غير كده الكارت بيقول 1,596
    // والصافي اللي بيتجمع من اللي جنبه 1,595.
    final RoundedTotals shown = roundedTotals(totals);
    final int net = shown.net;
    // الصفر لونه رمادي محايد، ومكتوب «0» من غير إشارة: «+0» شكله رقم اتحسب،
    // والأخضر والأحمر بيقولوا خبر حلو أو وحش، والصفر مش أي واحد فيهم.
    final Color muted = AppColors.secondaryText(context);
    String signed(int value, String sign) => value == 0
        ? formatMoney(0, decimals: false)
        : '$sign${formatMoney(value.abs(), decimals: false)}';
    // الفاصل حوالين كل خانة مش زينة: بأربع خانات («استرداد» بيفتح رابعة)
    // الأرقام بتلزق في بعض، و«-1,305 ج.م» و«+3,000 ج.م» بيبانوا رقم واحد.
    Widget cell(String label, String value, Color color) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            Text(label, style: TextStyle(color: muted, fontSize: 11)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.center,
              child: MoneyText(
                value,
                textDirection: TextDirection.ltr,
                smallUnit: true,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final String? emptyNote = movements == 0
        ? 'مفيش حركات مسجّلة في الفترة دي، فالأرقام دي صفر حقيقي.'
        : (totals.hasNoData
              ? 'الحركات اللي في الفترة دي كلها تحويلات بين حساباتك، فمفيش دخل ولا مصروف.'
              : null);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              cell(
                'دخل',
                signed(shown.income, '+'),
                shown.income == 0 ? muted : AppColors.credit(context),
              ),
              cell(
                'مصروف',
                signed(shown.expense, '-'),
                shown.expense == 0 ? muted : AppColors.debit(context),
              ),
              if (shown.refund > 0)
                cell(
                  'استرداد',
                  signed(shown.refund, '+'),
                  AppColors.credit(context),
                ),
              cell(
                'الصافي',
                signed(net, net < 0 ? '-' : '+'),
                net == 0
                    ? muted
                    : (net < 0
                          ? AppColors.debit(context)
                          : AppColors.credit(context)),
              ),
            ],
          ),
          if (emptyNote != null) ...[
            const SizedBox(height: 10),
            Text(
              emptyNote,
              key: const Key('analytics-period-empty'),
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ],
        ],
      ),
    );
  }

  bool _accountSyncRunning = false;

  Future<void> _showAccountSync() async {
    if (_accountSyncRunning) return;
    _accountSyncRunning = true;
    try {
      final db = DatabaseService.instance;
      final preview = await db.previewAccountSync();
      if (!mounted) return;
      final mode = await showDialog<AccountSyncMode>(
        context: context,
        builder: (_) => AccountSyncDialog(preview: preview),
      );
      if (mode == null || !mounted) return;
      final applied = await db.applyAccountSync(preview, mode);
      if (applied != null) await _refreshData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            applied != null
                ? 'اتربطت ${preview.links.length} من ${preview.storedMessages} '
                      'رسالة مخزّنة بالحسابات.'
                : 'البيانات اتغيّرت. افتح المزامنة تاني وراجع المعاينة الجديدة.',
          ),
          action: applied == null
              ? null
              : SnackBarAction(
                  label: 'تراجع',
                  onPressed: () => _undoAccountSync(applied),
                ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('المزامنة ماكملتش. جرّب تاني.')),
        );
      }
    } finally {
      _accountSyncRunning = false;
    }
  }

  Future<void> _undoAccountSync(AccountSyncReceipt receipt) async {
    final bool undone;
    try {
      undone = await DatabaseService.instance.undoAccountSync(receipt);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('التراجع ماكملش. مفيش حاجة اتغيّرت.')),
        );
      }
      return;
    }
    if (undone) await _refreshData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          undone
              ? 'المزامنة اتلغت.'
              : 'مقدرناش نتراجع من غير ما نمسح تغييرات حصلت بعد المزامنة.',
        ),
      ),
    );
  }

  /// شاشة قايمة الكلمات: الكلمات الجاهزة وكلماته، والإضافة والشيل.
  Future<void> _showKeywords() async {
    final KeywordsStore store = await DatabaseService.instance.keywordsStore();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KeywordsPage(
          canEdit: true,
          load: store.entries,
          onAdd: (String word, KeywordMeaning meaning, int? accountId) =>
              store.add(word: word, meaning: meaning, accountId: accountId),
          onRemove: store.remove,
          acceptedCount: store.acceptedCount,
          loadOrphans: store.messagesWithoutTheirWord,
          loadAccounts: () async => DatabaseService.instance.getAccounts(),
        ),
      ),
    );
    if (mounted) await _refreshData();
  }

  Future<void> _showMerchantRules() async {
    final db = DatabaseService.instance;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MerchantRulesPage(
          load: db.merchantRules,
          remove: db.deleteMerchantRule,
        ),
      ),
    );
    if (mounted) await _refreshData();
  }

  /// صفحة معاملات المحاكاة: القايمة كاملة، والحذف بعد تأكيد.
  /// شاشة البطاقة كحساب: الحد والكشف والسداد اللي بيكتبهم هو، والمتاح من
  /// رصيد الحساب نفسه، والمشتريات من معاملات البطاقة.
  Future<void> _openCardAccount(Map<String, dynamic> card) async {
    final int accountId = card['id'] as int;
    final ({double? creditLimit, int? statementDay, int? dueDay}) settings =
        await DatabaseService.instance.cardSettings(accountId);
    final List<Map<String, dynamic>> rows = transactions
        .where(
          (Map<String, dynamic> t) =>
              t['account_id'] == accountId && t['type'] != 'credit',
        )
        .take(20)
        .toList();
    if (!mounted) return;
    String two(int v) => v.toString().padLeft(2, '0');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => CardAccountPage(
          dark: Theme.of(ctx).brightness == Brightness.dark,
          data: CardAccountData(
            bankName: '${card['bank_name']}',
            last4: '${card['last4']}',
            available: (card['balance'] as num?)?.toDouble(),
            creditLimit: settings.creditLimit,
            statementDay: settings.statementDay,
            dueDay: settings.dueDay,
            purchases: <CardPurchase>[
              for (final Map<String, dynamic> t in rows)
                CardPurchase(
                  title: '${t['title']}',
                  amount: (t['amount'] as num).toDouble(),
                  dateText: () {
                    final DateTime? at = DateTime.tryParse(
                      '${t['received_at'] ?? t['created_at'] ?? ''}',
                    );
                    return at == null
                        ? null
                        : '${at.day}/${at.month}/${at.year}';
                  }(),
                  timeText: () {
                    final DateTime? at = DateTime.tryParse(
                      '${t['received_at'] ?? t['created_at'] ?? ''}',
                    );
                    return at == null
                        ? null
                        : '${two(at.hour)}:${two(at.minute)}';
                  }(),
                ),
            ],
          ),
          onSaveSettings:
              ({double? creditLimit, int? statementDay, int? dueDay}) async {
                await DatabaseService.instance.saveCardSettings(
                  accountId,
                  creditLimit: creditLimit,
                  statementDay: statementDay,
                  dueDay: dueDay,
                );
                await _refreshData();
              },
        ),
      ),
    );
    if (mounted) await _refreshData();
  }

  Future<void> _openSimulatedTransactions() async {
    final SimulatedCleanupReview review = await DatabaseService.instance
        .reviewSimulatedTransactions();
    if (!mounted) return;
    if (review.total == 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('مفيش معاملات محاكاة.')));
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => SimulatedTransactionsPage(
          review: review,
          onDelete: () async {
            final SimulatedCleanupResult? result = await DatabaseService
                .instance
                .applySimulatedTransactionsCleanup(review);
            if (result != null) await _refreshData();
            return result;
          },
        ),
      ),
    );
    if (mounted) await _refreshData();
  }

  /// «مسح كل الرسائل»: بيقول العدد الأول، وبعد التأكيد بيمسح الرسايل المحفوظة
  /// بس. الحسابات والأرصدة والخطط مابتتلمسش.
  Future<void> _confirmClearMessages() async {
    if (_clearingMessages) return;
    if (isSyncing) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('فيه استيراد شغّال دلوقتي. استنى يخلص وبعدين امسح.'),
        ),
      );
      return;
    }
    _clearingMessages = true;
    final int count = await DatabaseService.instance.storedMessageCount();
    if (!mounted) {
      _clearingMessages = false;
      return;
    }
    // الصف بقى بيمسح الرسايل **وبيصفّر الأرصدة**، فحتى بصندوق فاضي بيبقى
    // ليه شغل لو فيه رصيد مش صفر. الحوار هو اللي بيقول الشغل ده إيه.
    final bool hasCash = await DatabaseService.instance.hasCashToZero();
    if (!mounted) {
      _clearingMessages = false;
      return;
    }
    if (count == 0 && !hasCash) {
      _clearingMessages = false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش رسايل محفوظة ولا أرصدة تتصفّر.')),
      );
      return;
    }
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        key: const Key('clear-messages-dialog'),
        scrollable: true,
        title: const Text('مسح كل الرسائل'),
        content: Text(
          '${count > 0 ? 'هيتحذف $count رسالة محفوظة (المعاملات وقايمة الرسايل '
                    'اللي المحلّل مارضيهاش).\n\n' : ''}'
          'وأرصدة حساباتك هترجع صفر${count > 0 ? ' معاهم' : ''} — مش هتفضل '
          'زي ما هي.\n\n'
          '${count > 0 ? 'الحذف وتصفير الأرصدة نهائيين، ومفيش تراجع. ' : 'تصفير الأرصدة نهائي، ومفيش تراجع. '}'
          'حساباتك نفسها وخططك واشتراكاتك وميزانياتك مش هتتلمس.',
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('clear-messages-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('clear-messages-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) {
      _clearingMessages = false;
      return;
    }
    final int deleted = await DatabaseService.instance.clearAllMessages();
    _clearingMessages = false;
    if (!mounted) return;
    await _refreshData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const Key('clear-messages-result'),
        content: Text(
          deleted == 0
              ? 'الأرصدة رجعت صفر.'
              : 'اتحذف $deleted رسالة، والأرصدة رجعت صفر.',
        ),
      ),
    );
  }

  /// «إعادة قراءة كل الرسائل»: بتوصف الشغل الأول (كام رسالة، كام صف هيتصلح)
  /// وبعدين بتنفّذه. آمنة لو اتشغلت تاني: التاني بيلاقي صفر تغيير.
  Future<void> _showReparseAll() async {
    final ReparsePlan plan = await DatabaseService.instance.planReparseAll();
    if (!mounted) return;
    if (plan.total == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش رسايل محفوظة تعيد قراءتها.')),
      );
      return;
    }
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        key: const Key('reparse-preview-dialog'),
        title: const Text('إعادة قراءة كل الرسائل'),
        content: Text(
          plan.changed == 0
              ? '${arabicCounted(plan.total, one: 'رسالة محفوظة', two: 'رسالتان محفوظتان', few: 'رسائل محفوظة', many: 'رسالة محفوظة')}، وكلها متقراية صح. مفيش حاجة هتتغيّر.'
              : '${arabicCounted(plan.total, one: 'رسالة محفوظة', two: 'رسالتان محفوظتان', few: 'رسائل محفوظة', many: 'رسالة محفوظة')}. ${plan.changed} صف هيتصلح '
                    '(النوع والتصنيف وآخر الأرقام والمرجع). '
                    'مفيش صف بيتزاد أو بيتمسح، والرصيد مابيتحركش.',
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('reparse-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('reparse-confirm'),
            onPressed: plan.changed == 0
                ? null
                : () => Navigator.of(ctx).pop(true),
            child: const Text('إعادة القراءة'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final int changed = await DatabaseService.instance.reparseAllMessages();
    if (!mounted) return;
    await _refreshData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const Key('reparse-result'),
        content: Text(
          changed == 0
              ? 'مفيش حاجة اتغيرت.'
              : 'اتقرأت ${plan.total} رسالة، واتصلح $changed صف. مفيش رصيد اتحرك.',
        ),
      ),
    );
  }

  Future<void> _showReviewQueue() async {
    final db = DatabaseService.instance;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewQueuePage(
          load: db.pendingReviewMessages,
          loadIgnored: db.ignoredReviewMessages,
          loadPossibleDuplicates: db.possibleDuplicateReviewMessages,
          loadDuplicateLabels: db.possibleDuplicateLabels,
          dismiss: db.dismissReviewMessage,
          createTransaction: (ReviewTransactionDraft draft) =>
              db.createTransactionFromReviewMessage(
                reviewId: draft.reviewId,
                title: draft.title,
                type: draft.type,
                amount: draft.amount,
                category: draft.category,
                date: draft.date,
                accountId: draft.accountId,
              ),
          createTransactionOnAccounts: (ReviewTransactionDraft draft) async {
            final List<int> rows = await db
                .createTransactionFromReviewMessageOnAccounts(
                  reviewId: draft.reviewId,
                  accountIds: draft.accountIds,
                  title: draft.title,
                  type: draft.type,
                  amount: draft.amount,
                  category: draft.category,
                  date: draft.date,
                );
            return rows.length;
          },
          loadAccounts: db.getAccounts,
          matchAccounts: (String sender, String body) async {
            final List<Map<String, Object?>> matches =
                await DatabaseService.matchingAccountsForSms(sender, body);
            return <Map<String, dynamic>>[
              for (final Map<String, Object?> account in matches)
                <String, dynamic>{...account},
            ];
          },
        ),
      ),
    );
    if (mounted) await _refreshData();
  }

  Future<void> _showUnlinkedTransactions() async {
    final db = DatabaseService.instance;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => UnlinkedTransactionsPage(
          load: db.loadUnlinkedTransactions,
          assign: db.assignUnlinkedTransactions,
          undo: db.undoManualAssignment,
          effect: DatabaseService.balanceEffectOf,
        ),
      ),
    );
    if (mounted) await _refreshData();
  }

  /// النسخة التلقائية: نفس المخزن اللي القفل بيستخدمه (app_meta).
  late final AutoBackupStore _autoBackupStore = AutoBackupStore(
    DatabaseService.instance,
  );
  final AutoBackupScheduler _autoBackupScheduler =
      const WorkManagerAutoBackupScheduler();

  /// بيعمل نسخة واحدة دلوقتي ويرجّع مسارها **بره** التطبيق. بيرجّع null لو
  /// فشلت.
  Future<String?> _runAutoBackupNow() async {
    try {
      return await AutoBackupRunner(
        store: _autoBackupStore,
        storage: const DownloadsBackupStorage(),
        exportArchive: DatabaseService.instance.exportBackupArchive,
      ).run();
    } catch (e) {
      debugPrint('AUTO_BACKUP_FAILED >>> $e');
      return null;
    }
  }

  /// بتنفّذ النسخة لو عدّى موعدها الأسبوعي. بتتنادى مع الفتح والرجوع من
  /// الخلفية — مفيش تنفيذ في الخلفية من غير ما التطبيق يتفتح، وده مكتوب في
  /// صف الإعدادات.
  /// بترجّع الإعدادات اللي قارتها، عشان اللي جاي في نفس السلسلة يستخدمها من
  /// غير قراءة تانية.
  Future<AutoBackupSettings?> _maybeRunAutoBackup() async {
    if (!mounted) return null;
    try {
      final AutoBackupSettings settings = await _autoBackupStore.read();
      if (!mounted) return null;
      if (isAutoBackupDue(now: DateTime.now(), settings: settings)) {
        await _runAutoBackupNow();
      }
      return settings;
    } catch (e) {
      debugPrint('AUTO_BACKUP_CHECK_FAILED >>> $e');
      return null;
    }
  }

  void _openMonthlyReport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MonthlyReportPage(
          load: () => DatabaseService.instance.getTransactions(),
          now: debugMonthlyReportNow,
        ),
      ),
    );
  }

  /// Connects Settings to the dashboard actions.
  Widget _buildSettingsTab() {
    return SettingsPage(
      isDarkMode: widget.isDarkMode,
      navySkin: widget.navySkin,
      onToggleNavySkin: widget.onToggleNavySkin,
      coolSkin: widget.coolSkin,
      onToggleCoolSkin: widget.onToggleCoolSkin,
      userName: _userName,
      onEditUserName: _editUserName,
      paydayDay: _paydayDay,
      onEditPayday: _editPayday,
      onToggleTheme: widget.onToggleTheme,
      onBackupRestore: _showBackupRestoreModal,
      onInstalments: () => _openInstalments(),
      onImportOldSms: _importOldSmsInbox,
      onSyncAccounts: _showAccountSync,
      unlinkedCount: _unlinkedCount,
      onUnlinkedTransactions: _showUnlinkedTransactions,
      reviewCount: reviewCount,
      onReviewMessages: _showReviewQueue,
      onReparseAll: _showReparseAll,
      onClearMessages: _confirmClearMessages,
      showTestTools: kShowTestMenu,
      onManualTests: _openManualTests,
      onSmsSimulator: _showSmsSimulatorModal,
      onBenchmark: _runMandatory1000MessagesTest,
      simulatedCount: _simulatedCount,
      onSimulatedTransactions: _openSimulatedTransactions,
      rulesCount: rulesCount,
      onCategoryRules: _showMerchantRules,
      keywordsCount: keywordsCount,
      onKeywords: _showKeywords,
      lock: widget.lock,
      onContact: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const ContactScreen())),
      onCrashLog: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const CrashLogScreen())),
      onExportRawMessages: _exportRawMessages,
      onWhatsNew: _showWhatsNewFromSettings,
      onMonthlyReport: _openMonthlyReport,
      autoBackup: _autoBackupStore,
      onRunAutoBackup: _runAutoBackupNow,
      autoBackupScheduler: _autoBackupScheduler,
    );
  }

  Widget _buildLegendItem(
    String title,
    String percent,
    Color color, {
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null)
                  Icon(icon, size: 13, color: color)
                else
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(title, style: const TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            percent,
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  /// تأكيد حذف حساب: بيقول للمستخدم إيه اللي بيروح وإيه اللي بيفضل قبل ما يوافق.
  ///
  /// الرسايل مابتتمسحش مع الحساب — بتفصل عنه وتبقى «من غير حساب» وبتفضل في
  /// المجاميع — فالجملة لازم تقول ده، وإلا المستخدم يتفاجئ بمصروف فضل بعد ما
  /// مسح الحساب.
  Future<void> _confirmDeleteAccount(Map<String, dynamic> account) async {
    final int accountId = account['id'] as int;
    final int linked = await DatabaseService.instance
        .countTransactionsForAccount(accountId);
    if (!mounted) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AccountDeleteDialog(
        bankName: account['bank_name'] as String,
        last4: account['last4'] as String,
        transactionCount: linked,
      ),
    );
    if (confirmed != true) return;
    final int detached = await DatabaseService.instance.deleteAccountCascade(
      accountId,
    );
    await _refreshData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            detached == 0
                ? 'اتحذف الحساب.'
                : 'اتحذف الحساب. $detached معاملة بقت من غير حساب '
                      'ولسه محسوبة في المجاميع.',
          ),
        ),
      );
    }
  }

  /// فتح قائمة الاختبار اليدوي. الحراسة جوه الدالة نفسها، وkShowTestMenu
  /// ثابت وقت الترجمة، فالكود ده بيتشال من نسخة release بالكامل.
  void _openManualTests() {
    if (!kShowTestMenu) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ManualTestsScreen()));
  }

  /// لون/اسم البنك اللي بيتعرض في بطاقة المعاملة، من مُرسل الرسالة.
  /// لو المُرسل مش معروف بنستخدم اسم الحساب نفسه، وما بنخترعش هوية بنك.
  BankCardTheme _bankThemeForTransaction(
    Map<String, dynamic> tx,
    Map<String, dynamic>? account,
  ) {
    final String sender = (tx['source_sender'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    String? id;
    if (sender.contains('cib')) {
      id = 'cib';
    } else if (sender.contains('nbe')) {
      id = 'nbe';
    } else if (sender.contains('bm') ||
        sender.contains('misr') ||
        sender.contains('مصر')) {
      id = 'banque_misr';
    } else if (sender.contains('qnb')) {
      id = 'qnb';
    } else if (sender.contains('instapay') || sender.contains('ipn')) {
      id = 'instapay';
    } else if (sender.contains('vf') || sender.contains('vodafone')) {
      id = 'vodafone_cash';
    } else if (sender.contains('alex')) {
      id = 'alex_bank';
    }
    final BankCardTheme? known = id == null ? null : kBankCardThemes[id];
    if (known != null) return known;
    final String label =
        (account?['bank_name'] ?? tx['source_sender'] ?? 'غير معروف')
            .toString();
    return BankCardTheme(
      id: 'unknown',
      nameAr: label,
      nameEn: label,
      primary: const Color(0xFF37474F),
      secondary: const Color(0xFF263238),
      pattern: CardPattern.diagonalLines,
      logoLetters: label.length <= 3 ? label : label.substring(0, 3),
      source: ThemeSource.estimate,
      sourceNote: 'مفيش هوية محفوظة للمُرسل ده، فاستخدمنا لون محايد.',
    );
  }

  /// تفاصيل المعاملة: البطاقة الكاملة زي ما البنك بعتها، وتحتها التحكم اللي
  /// بيخلي الصف في القائمة يتغيّر فوراً: النوع، الحساب، اسم المتجر، والتصنيف.
  Future<void> _showTransactionDetail(Map<String, dynamic> tx) async {
    Map<String, dynamic> current = Map<String, dynamic>.from(tx);
    final TextEditingController merchantController = TextEditingController(
      text: current['title']?.toString() ?? '',
    );

    final double cardWidth = MediaQuery.sizeOf(context).width - 32;

    // سجل آخر تغيير عشان «تراجع». الشريط بيظهر جوه الورقة: أي SnackBar على
    // الشاشة اللي وراها بيختفي تحت الورقة، فالتراجع لازم يبقى في نفس المكان
    // اللي حصل فيه التغيير.
    Map<String, dynamic>? undoBefore;

    // القاعدة اللي اتعلّمت من آخر تعديل تصنيف، والتصنيف اللي كان محفوظ قبلها،
    // عشان «تراجع» يرجّع الاتنين مع بعض: الصف والقاعدة.
    String? learnedRuleKey;
    String? learnedRulePrevious;

    Map<String, dynamic>? accountFor(Map<String, dynamic> row) {
      for (final Map<String, dynamic> a in accounts) {
        if (a['id'] == row['account_id']) return a;
      }
      return null;
    }

    /// بيحفظ التغيير، وبعدين بيقرا الصف من جديد ويعيد بناء الورقة والقائمة،
    /// فالصف والمجاميع بيتغيّروا قبل ما الورقة تتقفل.
    Future<void> apply(
      StateSetter setSheetState, {
      String? type,
      int? accountId,
      bool clearAccount = false,
      String? title,
      String? category,
      String? label,
    }) async {
      final Map<String, dynamic> before = Map<String, dynamic>.from(current);
      if (category != null &&
          category != (current['category'] ?? '').toString()) {
        final String? key = ruleKeyFor(current['title']?.toString());
        if (key != null) {
          learnedRulePrevious = await DatabaseService.instance
              .learnMerchantRule(
                merchant: current['title']?.toString() ?? '',
                category: category,
              );
          learnedRuleKey = key;
        }
      }
      await DatabaseService.instance.updateTransactionFields(
        current['id'] as int,
        type: type,
        accountId: accountId,
        clearAccount: clearAccount,
        title: title,
        category: category,
      );
      await _refreshData();
      final Map<String, dynamic> updated = transactions.firstWhere(
        (Map<String, dynamic> t) => t['id'] == current['id'],
        orElse: () => current,
      );
      if (!mounted) return;
      undoBefore = before;
      setSheetState(() => current = Map<String, dynamic>.from(updated));
    }

    /// بترجّع الصف لحالته قبل آخر تغيير — النوع والاسم والتصنيف والحساب —
    /// وبعدها بتقرا القائمة من جديد فالمجاميع بترجع زي ما كانت.
    Future<void> undo(StateSetter setSheetState) async {
      final Map<String, dynamic>? before = undoBefore;
      if (before == null) return;
      final String? learnedKey = learnedRuleKey;
      if (learnedKey != null) {
        // التراجع بيرجّع اللي اتعلم كمان، مش الصف بس: قاعدة اتكتبت من
        // تعديل اترجع كانت هتفضل شغالة من غير ما حد يشوفها.
        await DatabaseService.instance.restoreMerchantRule(
          learnedKey,
          learnedRulePrevious,
        );
        learnedRuleKey = null;
        learnedRulePrevious = null;
      }
      await DatabaseService.instance.restoreTransactionFields(
        current['id'] as int,
        type: (before['type'] ?? 'debit').toString(),
        title: (before['title'] ?? '').toString(),
        category: (before['category'] ?? '').toString(),
        accountId: before['account_id'] as int?,
        manualAccountChoice: before['manual_account_choice'] as int?,
      );
      await _refreshData();
      final Map<String, dynamic> restored = transactions.firstWhere(
        (Map<String, dynamic> t) => t['id'] == current['id'],
        orElse: () => before,
      );
      if (!mounted) return;
      undoBefore = null;
      setSheetState(() => current = Map<String, dynamic>.from(restored));
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) {
          final Map<String, dynamic>? account = accountFor(current);
          final AppCategory cat = categoryFor(current['category']?.toString());
          final String type = (current['type'] ?? 'debit').toString();
          final DateTime? when = DateTime.tryParse(
            (current['received_at'] ?? current['created_at'] ?? '').toString(),
          );
          String two(int v) => v.toString().padLeft(2, '0');
          // آخر الأرقام اللي الرسالة كتبتها. الصفوف القديمة (قبل عمود
          // account_tail) بتتحسب بإعادة قراءة نصها، عشان ما نسمّيهاش
          // «الرسالة مافهاش رقم» وهي فيها.
          final String? messageTail =
              (current['account_tail'] ??
                      EgyptSmsParser.parse(
                        '${current['source_sender'] ?? ''}',
                        '${current['raw_sms'] ?? ''}',
                      )?.last4Digits)
                  ?.toString();
          // اقتراح ربط بلمسة واحدة: الذيل بيطابق حساب واحد مفتوح. التطبيق
          // ما بيربطش لوحده — اسم المرسل مش دليل — بس بيقترح، والمستخدم هو
          // اللي بيقرر. لو أكتر من حساب طابق، مفيش اقتراح.
          Map<String, dynamic>? suggestedAccount() {
            if (current['account_id'] != null) return null;
            final String? tail = messageTail;
            if (tail == null) return null;
            final bool maskedTail = !RegExp(r'^\d+$').hasMatch(tail);
            final String visible =
                RegExp(r'\d+').firstMatch(tail)?.group(0) ?? '';
            final List<Map<String, dynamic>> candidates = accounts.where((a) {
              if (a['closed_at'] != null) return false;
              final String stored = normalizeLast4('${a['last4']}');
              if (!maskedTail) return stored == tail;
              return visible.length >= 3 && stored.endsWith(visible);
            }).toList();
            return candidates.length == 1 ? candidates.single : null;
          }

          final TransactionCardData data = TransactionCardData(
            bankTheme: _bankThemeForTransaction(current, account),
            amount: (current['amount'] as num).toDouble(),
            direction: type == 'credit'
                ? TxDirection.income
                : (type == 'transfer'
                      ? TxDirection.transfer
                      : TxDirection.expense),
            merchant: current['title']?.toString(),
            dateText: when == null
                ? null
                : '${two(when.day)}/${two(when.month)}/${when.year}',
            timeText: when == null
                ? null
                : '${two(when.hour)}:${two(when.minute)}',
            // ذيل المحفظة هو رقم الطرف التاني، وبيتعرض بدل «مش مقروء» لأن
            // الرسالة فيها رقم فعلاً.
            last4:
                messageTail ??
                walletTailFromRow(current) ??
                account?['last4']?.toString(),
            noAccountNumber:
                messageTail == null &&
                walletTailFromRow(current) == null &&
                account == null,
            rawText: (current['raw_sms'] ?? '').toString(),
            // رقم البنك من السجل، و«كارت ائتمان» من نوع الحساب نفسه: نفس
            // الرقم على حساب جاري رصيد، وعلى كارت ائتمان حد متاح.
            bankNumber: bankNumberFor('${current['source_sender'] ?? ''}'),
            isCreditCard: '${account?['account_type'] ?? ''}' == 'credit_card',
            // الرسالة نفسها بتقول الحد المتاح على كارت الائتمان، والكارت
            // بيعرضه بالاسم الصح بدل ما يسيبه مخفي.
            availableLimit: '${account?['account_type'] ?? ''}' == 'credit_card'
                ? EgyptSmsParser.parse(
                    '${current['source_sender'] ?? ''}',
                    '${current['raw_sms'] ?? ''}',
                  )?.newAvailableCredit
                : null,
          );

          return Directionality(
            textDirection: TextDirection.rtl,
            child: ConstrainedBox(
              // الورقة ليها سقف ارتفاع، فالتحكم بيسكرول وشريط «تراجع» بيفضل
              // مثبّت في القاع ومش بيحتاج سكرول.
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.9,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(
                        left: 16,
                        right: 16,
                        top: 16,
                        bottom: MediaQuery.of(context).viewInsets.bottom + 12,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'تفاصيل المعاملة',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TransactionCard(data: data, width: cardWidth),
                          const SizedBox(height: 18),

                          // الاتجاه C: البطاقة فوق، وتحتها تحكم له وزن حقيقي — كبسولة
                          // مجمّعة للنوع بارتفاع لمس 44، وصفوف بارتفاع 52 بقيم واضحة.
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              children: <Widget>[
                                _typeSegment(
                                  context,
                                  'debit',
                                  'مصروف',
                                  Icons.arrow_upward,
                                  type,
                                  () => apply(
                                    setSheetState,
                                    type: 'debit',
                                    label: 'مصروف',
                                  ),
                                ),
                                _typeSegment(
                                  context,
                                  'credit',
                                  'دخل',
                                  Icons.arrow_downward,
                                  type,
                                  () => apply(
                                    setSheetState,
                                    type: 'credit',
                                    label: 'دخل',
                                  ),
                                ),
                                _typeSegment(
                                  context,
                                  'transfer',
                                  'تحويل',
                                  Icons.swap_horiz,
                                  type,
                                  () => apply(
                                    setSheetState,
                                    type: 'transfer',
                                    label: 'تحويل',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // الحساب.
                          InkWell(
                            key: const Key('tx-account-row'),
                            onTap: () async {
                              final int? picked =
                                  await _pickAccountForTransaction(
                                    account?['id'] as int?,
                                  );
                              if (picked == null) return;
                              await apply(
                                setSheetState,
                                accountId: picked == -1 ? null : picked,
                                clearAccount: picked == -1,
                                label: 'الحساب',
                              );
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: _sheetValueRow(
                              context,
                              icon: Icons.account_balance,
                              iconColor: AppColors.secondaryText(context),
                              label: 'الحساب',
                              value: account == null
                                  ? 'مش مرتبط بحساب'
                                  : '${account['bank_name']} • ***${account['last4']}',
                              hint: account == null,
                            ),
                          ),
                          if (suggestedAccount() != null) ...<Widget>[
                            const SizedBox(height: 8),
                            InkWell(
                              key: const Key('tx-suggest-account'),
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => apply(
                                setSheetState,
                                accountId: suggestedAccount()!['id'] as int,
                                label: 'الحساب',
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary
                                      .withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Icon(
                                      Icons.link,
                                      size: 18,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'اربط بـ '
                                        '${bankDisplayName('${suggestedAccount()!['bank_name']}')}'
                                        ' • ${suggestedAccount()!['last4']}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'بلمسة',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.secondaryText(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),

                          // التصنيف: أيقونة السجل في حبة ملوّنة.
                          InkWell(
                            key: const Key('tx-category-row'),
                            onTap: () async {
                              final AppCategory? picked =
                                  await _pickCategoryForTransaction(cat.id);
                              if (picked == null) return;
                              await apply(
                                setSheetState,
                                category: picked.id,
                                label: picked.nameAr,
                              );
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: _sheetValueRow(
                              context,
                              icon: cat.icon,
                              iconColor: cat.color,
                              label: 'التصنيف',
                              value: cat.nameAr,
                              pill: cat,
                            ),
                          ),
                          if (current['category_rule'] != null) ...<Widget>[
                            const SizedBox(height: 6),
                            Container(
                              key: const Key('tx-category-rule-note'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context).scaffoldBackgroundColor
                                    .withOpacity(0.6),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.auto_awesome,
                                    size: 16,
                                    color: AppColors.secondaryText(context),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'التصنيف ده جاي من قاعدة اتعلمتها من تعديلك '
                                      'على «${current['category_rule']}».',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.secondaryText(context),
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    key: const Key('tx-category-rule-delete'),
                                    onPressed: () async {
                                      await DatabaseService.instance
                                          .deleteMerchantRule(
                                            current['category_rule'].toString(),
                                          );
                                      await DatabaseService.instance
                                          .updateTransactionFields(
                                            current['id'] as int,
                                            clearCategoryRule: true,
                                          );
                                      await _refreshData();
                                      final Map<String, dynamic> updated =
                                          transactions.firstWhere(
                                            (Map<String, dynamic> t) =>
                                                t['id'] == current['id'],
                                            orElse: () => current,
                                          );
                                      if (!mounted) return;
                                      setSheetState(
                                        () => current =
                                            Map<String, dynamic>.from(updated),
                                      );
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'القاعدة اتشالت. الرسايل الجديدة هترجع للتصنيف التلقائي.',
                                            ),
                                          ),
                                        );
                                    },
                                    child: const Text('امسح القاعدة'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),

                          // اسم المتجر: نفس ارتفاع الصفوف، والقيمة قابلة للتعديل.
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.storefront,
                                  size: 20,
                                  color: AppColors.secondaryText(context),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    key: const Key('tx-merchant-field'),
                                    controller: merchantController,
                                    textInputAction: TextInputAction.done,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    decoration: InputDecoration(
                                      labelText: 'اسم المتجر',
                                      labelStyle: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.secondaryText(context),
                                      ),
                                      border: InputBorder.none,
                                      isDense: true,
                                    ),
                                    onSubmitted: (String value) => apply(
                                      setSheetState,
                                      title: value,
                                      label: 'اسم المتجر',
                                    ),
                                  ),
                                ),
                                IconButton(
                                  key: const Key('tx-merchant-save'),
                                  tooltip: 'حفظ الاسم',
                                  icon: const Icon(
                                    Icons.check,
                                    color: Color(0xFF10B981),
                                    size: 20,
                                  ),
                                  onPressed: () => apply(
                                    setSheetState,
                                    title: merchantController.text,
                                    label: 'اسم المتجر',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (undoBefore != null)
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.check_circle,
                                size: 16,
                                color: Color(0xFF10B981),
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'اتحفظ التغيير',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                              TextButton(
                                key: const Key('tx-undo'),
                                onPressed: () => undo(setSheetState),
                                child: const Text('تراجع'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    merchantController.dispose();
  }

  /// قطعة واحدة من كبسولة النوع: ارتفاع لمس كامل وحالة اختيار واضحة.
  Widget _typeSegment(
    BuildContext context,
    String value,
    String label,
    IconData icon,
    String current,
    VoidCallback onTap,
  ) {
    final bool selected = current == value;
    return Expanded(
      child: GestureDetector(
        key: Key('tx-type-$value'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF10B981) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: selected
                    ? Colors.white
                    : AppColors.secondaryText(context),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : AppColors.secondaryText(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// صف قيمة في ورقة التفاصيل: أيقونة، تسمية صغيرة باهتة، القيمة تقيلة على
  /// الطرف، وسهم. التصنيف بياخد حبّة ملوّنة بأيقونة السجل.
  Widget _sheetValueRow(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    bool hint = false,
    AppCategory? pill,
  }) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.secondaryText(context),
            ),
          ),
          const Spacer(),
          if (pill != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: pill.color.withOpacity(0.16),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(pill.icon, size: 14, color: pill.color),
                  const SizedBox(width: 5),
                  Text(
                    pill.nameAr,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: pill.color,
                    ),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: hint
                      ? AppColors.debit(context)
                      : Theme.of(context).textTheme.bodyMedium?.color,
                ),
              ),
            ),
          const SizedBox(width: 6),
          Icon(
            AppIcons.caretLeft,
            size: 18,
            color: AppColors.secondaryText(context),
          ),
        ],
      ),
    );
  }

  /// اختيار حساب للمعاملة. بترجع `-1` لـ«من غير حساب»، و`null` لو المستخدم
  /// قفل الورقة من غير ما يختار.
  Future<int?> _pickAccountForTransaction(int? currentId) async {
    final List<Map<String, dynamic>> open = accounts
        .where((Map<String, dynamic> a) => a['closed_at'] == null)
        .toList();
    return showModalBottomSheet<int>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text(
                  'اربط المعاملة بحساب',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              if (open.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Text(
                    'مفيش حسابات مضافة. ضيف حساب من الرئيسية الأول، وبعدين اربط المعاملة بيه.',
                  ),
                ),
              for (final Map<String, dynamic> a in open)
                ListTile(
                  key: Key('tx-account-${a['id']}'),
                  leading: Icon(
                    Icons.account_balance,
                    color: a['id'] == currentId
                        ? const Color(0xFF10B981)
                        : AppColors.secondaryText(context),
                  ),
                  title: Text(
                    a['bank_name'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text('***${a['last4']}'),
                  trailing: a['id'] == currentId
                      ? const Icon(Icons.check, color: Color(0xFF10B981))
                      : null,
                  onTap: () => Navigator.pop(context, a['id'] as int),
                ),
              ListTile(
                key: const Key('tx-account-none'),
                leading: Icon(
                  Icons.link_off,
                  color: AppColors.secondaryText(context),
                ),
                title: const Text('من غير حساب'),
                onTap: () => Navigator.pop(context, -1),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  /// اختيار تصنيف من السجل نفسه.
  Future<AppCategory?> _pickCategoryForTransaction(String currentId) async {
    return showModalBottomSheet<AppCategory>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text(
                  'اختار التصنيف',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              for (final AppCategory c in kAllCategories)
                ListTile(
                  key: Key('tx-category-${c.id}'),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(c.icon, size: 18, color: c.color),
                  ),
                  title: Text(c.nameAr),
                  // التصنيف المخصص اسمه الإنجليزي هو نفسه العربي، فالسطر
                  // التاني بيبقى تكرار. بيظهر بس لما يضيف حاجة.
                  subtitle: c.nameEn.trim() == c.nameAr.trim()
                      ? null
                      : Text(
                          c.nameEn,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.secondaryText(context),
                          ),
                        ),
                  trailing: c.id == currentId
                      ? const Icon(Icons.check, color: Color(0xFF10B981))
                      : null,
                  onTap: () => Navigator.pop(context, c),
                ),
              ListTile(
                key: const Key('new-category-row'),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.add,
                    size: 18,
                    color: Color(0xFF10B981),
                  ),
                ),
                title: const Text('+ تصنيف جديد'),
                subtitle: Text(
                  'بيتحفظ في حسابك',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.secondaryText(context),
                  ),
                ),
                onTap: () async {
                  final AppCategory? created =
                      await _createCategoryFromPicker();
                  if (created != null && context.mounted) {
                    Navigator.pop(context, created);
                  }
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  /// شيت الحساب: بيتفتح بالضغط على صف المحفظة أو الحساب في الرئيسية.
  /// «كشف الحساب» بقي هنا بدل أيقونة تالتة في الصف: على 320dp الأيقونة كانت
  /// بتزنق اسم المحفظة، والبند ٦٢ طالب الوصول من الضغط على الحساب.
  Future<void> _showAccountSheet(Map<String, dynamic> account) async {
    final String name = bankDisplayName(account['bank_name'].toString());
    final String last4 = account['last4'].toString();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '•••• $last4',
                            style: TextStyle(
                              color: AppColors.secondaryText(context),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    MoneyText(
                      formatMoney(account['balance'] as num),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                key: const Key('account-sheet-statement'),
                leading: Icon(
                  Icons.receipt_long_outlined,
                  color: AppColors.brand(context),
                ),
                title: const Text('كشف الحساب'),
                subtitle: const Text('حركات الحساب شهر بشهر'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext _) => StatementPage(
                        accountId: account['id'] as int,
                        accountName: account['bank_name'].toString(),
                        bankName: account['bank_name'].toString(),
                        // يوم المرتب من الإعدادات: الكشف بس هو اللي بيستخدمه،
                        // وباقي الشاشات بتفضل على الشهر الميلادي.
                        paydayDay: _paydayDay,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                key: const Key('account-sheet-edit'),
                leading: Icon(
                  Icons.edit_outlined,
                  color: AppColors.secondaryText(context),
                ),
                title: const Text('تعديل الحساب'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _showEditAccountDialog(account);
                },
              ),
              ListTile(
                key: const Key('account-sheet-delete'),
                leading: Icon(
                  Icons.delete_outline,
                  color: AppColors.debit(context),
                ),
                title: const Text('حذف الحساب'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _confirmDeleteAccount(account);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  /// تعديل حساب: لو الأرقام زي ما هي بنعدّل في مكانه، ولو اتغيرت بنقفل القديم
  /// ونفتح واحد جديد — بعد ما نقول للمستخدم بالحرف إيه اللي هيحصل.
  /// تعديل حساب موجود: الرصيد، الحد الائتماني للكارت، وكتابات الحساب.
  ///
  /// الكتابات نفس قواعد شاشة الإضافة: بتتوحّد قبل الحفظ، أول كتابة بتفضل في
  /// `accounts.last4`، وأي كتابة تتشال بتسيب رسايلها مربوطة بالحساب — بس
  /// المستخدم بيشوف عددها قبل ما يشيلها.
  Future<void> _showEditAccountDialog(
    Map<String, dynamic> account, {
    bool focusCreditLimit = false,
  }) async {
    final int accountId = account['id'] as int;
    final bool isCredit = isCreditCard('${account['account_type'] ?? ''}');
    final bool legacyAvailable =
        ((account['legacy_available'] as num?)?.toInt() ?? 0) == 1;
    final TextEditingController last4Controller = TextEditingController(
      text: account['last4'].toString(),
    );
    final TextEditingController balanceController = TextEditingController(
      text: (account['balance'] as num).toDouble().toStringAsFixed(2),
    );
    final TextEditingController limitController = TextEditingController(
      text: account['credit_limit'] == null
          ? ''
          : (account['credit_limit'] as num).toDouble().toStringAsFixed(2),
    );
    final TextEditingController tailController = TextEditingController();
    // رقم المحفظة الكامل: بيتعرض زي ما هو، وبيتعدّل من هنا. شيت الإضافة كان
    // بيسأل عنه وبعد كده مفيش مكان تصلّحه فيه.
    final TextEditingController walletNumberController = TextEditingController(
      text: '${account['wallet_number'] ?? ''}',
    );
    final bool isWallet = '${account['account_type'] ?? ''}' == 'wallet';
    final List<String> writings = <String>[
      ...await DatabaseService.instance.accountWritings(accountId),
    ];
    final String primary = writings.isEmpty ? '' : writings.first;
    final List<String> removedWritings = <String>[];
    String? tailError;
    String? limitError;

    if (!mounted) return;
    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            void addWriting() {
              final String raw = tailController.text.trim();
              final TailIssue? issue = tailIssue(raw);
              if (issue != null) {
                setDialogState(() => tailError = tailIssueMessage(issue));
                return;
              }
              final String normalized = normalizeAccountTail(raw);
              if (writings.contains(normalized)) {
                setDialogState(() => tailError = 'الكتابة دي مضافة فوق');
                return;
              }
              if (writings.length >= kMaxAccountTails) {
                setDialogState(
                  () => tailError = 'الحد $kMaxAccountTails كتابات للحساب',
                );
                return;
              }
              setDialogState(() {
                writings.add(normalized);
                removedWritings.remove(normalized);
                tailController.clear();
                tailError = null;
              });
            }

            return AlertDialog(
              key: const Key('edit-account-dialog'),
              scrollable: true,
              title: const Text('تعديل الحساب'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextField(
                    key: const Key('edit-account-last4'),
                    controller: last4Controller,
                    keyboardType: TextInputType.text,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 4,
                    decoration: const InputDecoration(
                      labelText: 'آخر 4 (أرقام أو حروف)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (isWallet) ...<Widget>[
                    const SizedBox(height: 8),
                    // العنوان بيقول الرقم كامل، والسطر اللي تحته بيفرّق بينه
                    // وبين خانة آخر الأربع فوقه.
                    TextField(
                      key: const Key('edit-account-wallet-number'),
                      controller: walletNumberController,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'رقم المحفظة (الرقم كامل)',
                        helperText: 'الرقم كامل زي ما بييجي في الرسايل — بيتطابق بيه كامل، وآخر أربع أرقام فوق مش بديل عنه.',
                        helperMaxLines: 3,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  // الخانة دي بتخزن `accounts.balance` وبس: للكارت هي
                  // المديونية، ولغيره الرصيد. «الحد المتاح» حاجة تانية وله
                  // خانته تحت، فمينفعش يتكتبوا في نفس العنوان.
                  TextField(
                    key: const Key('edit-account-balance'),
                    controller: balanceController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: accountBalanceLabel(
                        '${account['account_type'] ?? ''}',
                      ),
                      helperText: legacyAvailable
                          ? 'الحد مش مسجل، والرقم ده الحد المتاح اللي الرسالة كتبته — أول ما تسجل الحد بيتحول لمديونية.'
                          : accountBalanceHelper(
                              '${account['account_type'] ?? ''}',
                            ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (isCredit) ...<Widget>[
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('edit-account-credit-limit'),
                      controller: limitController,
                      autofocus: focusCreditLimit,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'الحد الائتماني',
                        helperText: 'الحد اللي البنك حدده للكارت',
                        errorText: limitError,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    'كتابات الحساب',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'كل شكل الحساب بييجي بيه في رسايل البنك. الأساسي بيفضل زي '
                    'ما هو، والباقي بيتضاف أو يتشال.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final String writing in writings)
                        InputChip(
                          key: Key('edit-account-writing-$writing'),
                          label: Text(
                            writing == primary ? '$writing (الأساسي)' : writing,
                          ),
                          onDeleted: writing == primary
                              ? null
                              : () => setDialogState(() {
                                  writings.remove(writing);
                                  removedWritings.add(writing);
                                }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('edit-account-writing-input'),
                          controller: tailController,
                          textCapitalization: TextCapitalization.characters,
                          maxLength: kMaxTailLength,
                          decoration: InputDecoration(
                            labelText: 'كتابة جديدة',
                            errorText: tailError,
                            counterText: '',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        key: const Key('edit-account-writing-add'),
                        onPressed: addWriting,
                        child: const Text('ضيف'),
                      ),
                    ],
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  key: const Key('edit-account-cancel'),
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('إلغاء'),
                ),
                TextButton(
                  key: const Key('edit-account-save'),
                  onPressed: () {
                    // الرصيد بيتفحص هنا مش بعد ما الورقة تتقفل: لو النص مش
                    // رقم، الورقة تفضل مفتوحة واللي كتبه ما يضيعش.
                    if (parseMoneyInput(balanceController.text) == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'الرصيد لازم يكون رقم، زي 12500 أو 12,500.00.',
                          ),
                        ),
                      );
                      return;
                    }
                    if (isCredit &&
                        limitController.text.trim().isNotEmpty &&
                        parseMoneyInput(limitController.text) == null) {
                      setDialogState(
                        () => limitError = 'الحد لازم يكون رقم، زي 30000',
                      );
                      return;
                    }
                    Navigator.pop(context, true);
                  },
                  child: const Text('حفظ'),
                ),
              ],
            );
          },
        ),
      ),
    );
    if (proceed != true) return;

    final String oldLast4 = normalizeLast4(account['last4'].toString());
    final String newLast4 = trailingLast4(last4Controller.text);
    final double balance = parseMoneyInput(balanceController.text)!;
    if (!isValidLast4(newLast4)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('آخر 4 لازم تكون 4 خانات: أرقام أو حروف.'),
          ),
        );
      }
      return;
    }

    // الحد الائتماني بيتحفظ في الحالتين: تغيير الأرقام بيفتح حساب جديد،
    // والحد لازم يروح معاه.
    final double? limit = !isCredit
        ? null
        : (limitController.text.trim().isEmpty
              ? null
              : parseMoneyInput(limitController.text));

    if (newLast4 == oldLast4) {
      await DatabaseService.instance.updateAccountDetails(
        accountId: accountId,
        bankName: account['bank_name'].toString(),
        balance: balance,
      );
      if (isCredit) {
        await DatabaseService.instance.saveAccountCreditLimit(accountId, limit);
      }
      await DatabaseService.instance.saveAccountWritings(accountId, writings);
      if (isWallet) {
        await DatabaseService.instance.saveAccountWalletNumber(
          accountId,
          walletNumberController.text,
        );
      }
      // عدد الرسايل اللي كانت الكتابات المشالة بتطابقها — بيتقال، مابيتشالش.
      var affected = 0;
      for (final String removed in removedWritings) {
        affected += await DatabaseService.instance.messagesMatchedByWriting(
          accountId,
          removed,
        );
      }
      await _refreshData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            key: const Key('edit-account-result'),
            content: Text(
              removedWritings.isEmpty
                  ? 'اتحدث الحساب.'
                  : 'اتحدث الحساب. شلت ${removedWritings.length} كتابة، و$affected رسالة كانت بتطابقها وفضلت على الحساب زي ما هي.',
            ),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تغيير أرقام الحساب'),
          content: Text(
            'هيتقفل «${account['bank_name']} — ***$oldLast4» ومعاملاته القديمة '
            'تفضل عليه زي ما هي، وهيتفتح حساب جديد بـ***$newLast4 بنفس الرصيد '
            '— يعني عدد الحسابات هيزيد واحد.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('تمام'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    await DatabaseService.instance.replaceAccountWithNewIdentity(
      accountId: accountId,
      bankName: account['bank_name'].toString(),
      accountType: account['account_type'].toString(),
      last4: newLast4,
      balance: balance,
      creditLimit: limit,
      walletNumber: isWallet ? walletNumberController.text.trim() : null,
    );
    await _refreshData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('اتقفل الحساب القديم واتفتح حساب جديد بـ***$newLast4.'),
        ),
      );
    }
  }

  /// محتوى المحفظة كقائمة عناصر، عشان الرئيسية تحطه تحت كارت الإجمالي مباشرة
  /// بدل ما يبقى تبويب لوحده.
  List<Widget> _walletSections() {
    final openAccounts = accounts.where((a) => a['closed_at'] == null).toList();
    final closedAccounts = accounts
        .where((a) => a['closed_at'] != null)
        .toList();
    final cards = openAccounts
        .where((a) => a['account_type'].toString().contains('card'))
        .toList();
    final otherAccounts = openAccounts
        .where((a) => !a['account_type'].toString().contains('card'))
        .toList();

    return <Widget>[
      // شريط ممتلئ زي المرجع، مش إطار.
      SizedBox(
        height: 46,
        child: ElevatedButton.icon(
          key: const Key('home-add-account'),
          // اللون من الثيم: أخضر الهوية في الفاتح بيبقى #0B7C56 مع نص
          // أبيض (7.05:1)، وفي الغامق والكحلي الثيم بيدي النص الغامق
          // المناسب. الزرار نفسه (الارتفاع والحواف والظل) زي ما هو.
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _showAddCardDialog,
          icon: const Icon(Icons.add_card, size: 20),
          label: const Text(
            'إضافة حساب أو بطاقة بنكية',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ),
      ),
      const SizedBox(height: 20),

      if (cards.isNotEmpty) ...[
        _buildCardsCarousel(cards),
        const SizedBox(height: 18),
      ],

      if (accounts.isEmpty)
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'اضغط على "+ إضافة حساب أو بطاقة بنكية" بالأعلى لربط بطاقاتك.',
            ),
          ),
        )
      else if (otherAccounts.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            'كل حساباتك بطاقات بنكية، ومعروضة فوق.',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 12,
            ),
          ),
        )
      else ...[
        SectionHeader(title: 'الحسابات والمحافظ المرتبطة'),
        const SizedBox(height: 12),
      ],
      // البطاقات معروضة في الكاروسيل فوق، فمينفعش تتكرر هنا؛ القائمة للمحافظ والحسابات بس.
      ...otherAccounts.map((acc) {
        final String name = acc['bank_name'].toString();
        final String display = bankDisplayName(name);
        final String last4 = acc['last4'].toString();
        return GestureDetector(
          key: Key('account-row-${acc['id']}'),
          // الصف كله بيفتح شيت الحساب، و«كشف الحساب» جواه — مش أيقونة تالتة
          // في الصف: على 320dp كانت بتزنق اسم المحفظة، والبند ٦٢ أصلاً
          // طالب الوصول من الضغط على الحساب.
          onTap: () => _showAccountSheet(acc),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                _bankLogoTile(name),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // على ٣٢٠ اسم المحفظة كان بيتقص («فودافون ...»)
                      // ونوعها كمان («محفظة إلكترون...»). الاتنين بيصغروا
                      // بدل ما يتقصوا، زي اسم البنك على الكارت.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          display,
                          maxLines: 1,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          '${_accountKindLabel('${acc['account_type']}')} •••• $last4',
                          maxLines: 1,
                          style: TextStyle(
                            color: AppColors.secondaryText(context),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(
                      formatMoney(acc['balance'] as num),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: Key('account-edit-${acc['id']}'),
                          tooltip: 'تعديل الحساب',
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(
                            width: 30,
                            height: 30,
                          ),
                          icon: Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: AppColors.secondaryText(context),
                          ),
                          onPressed: () => _showEditAccountDialog(acc),
                        ),
                        IconButton(
                          key: Key('account-delete-${acc['id']}'),
                          tooltip: 'حذف الحساب',
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(
                            width: 30,
                            height: 30,
                          ),
                          icon: Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: AppColors.debit(context),
                          ),
                          onPressed: () => _confirmDeleteAccount(acc),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }),

      if (closedAccounts.isNotEmpty) ...[
        const SizedBox(height: 10),
        SectionHeader(title: 'حسابات مقفولة'),
        const SizedBox(height: 4),
        Text(
          'أرقامها اتغيرت، ومعاملاتها القديمة محفوظة عليها.',
          style: TextStyle(
            color: AppColors.secondaryText(context),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 10),
        ...closedAccounts.map((acc) {
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.secondaryText(context).withOpacity(0.25),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${acc['bank_name']} — ***${acc['last4']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'مقفول — معاملاته محفوظة',
                        style: TextStyle(
                          color: AppColors.secondaryText(context),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'حذف الحساب ومعاملاته',
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  icon: Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: AppColors.debit(context),
                  ),
                  onPressed: () => _confirmDeleteAccount(acc),
                ),
              ],
            ),
          );
        }),
      ],
    ];
  }

  /// وجه البطاقة: شريحة مرسومة، علامة الاتصال اللاتلامسي، لوجو البنك في مربع،
  /// والاسم والمبلغ على هرمية واضحة (تصنيف صغير باهت فوق رقم كبير تقيل).
  Widget _buildCardSurface(
    Map<String, dynamic> card,
    BankCardTheme theme, {
    bool shadow = true,
    bool bare = false,
  }) {
    final String bankName = card['bank_name'].toString();
    final bool isCredit = card['account_type'] == 'credit_card';
    // كارت جاي من 1.7.1 لسه مالوش حد: الرقم المخزّن هو «الحد المتاح» اللي
    // الرسالة كتبته، مش المديونية. ما ينفعش يتعرض تحت اسم «المستحق».
    final bool legacyAvailable =
        ((card['legacy_available'] as num?)?.toInt() ?? 0) == 1;
    final double cardBalance = (card['balance'] as num).toDouble();
    final List<Color> gradientColors = <Color>[theme.primary, theme.secondary];
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: gradientColors[0].withOpacity(0.45),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      // الـpattern جزء من هوية البنك في الثيم، ومكانه سطح الكارت مش الأيقونة.
      // الـClipRRect عشان الرسم ما يطلعش بره الاستدارة، والـIgnorePointer عشان
      // ما يبلعش أي لمسة موجّهة للكارت. الكارت اللي ورا (bare) بياخده كمان:
      // طرفه اللي بيبان جزء من كارت.
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: CardPatternPainter(theme.pattern)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: bare
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            // اللوجو في ركن البطاقة، والاسم جنبه، والشريحة على الطرف التاني.
                            _bankLogoSquare(bankName, size: 34),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // الاسم الطويل بيصغر بدل ما يتقص: «البنك التجاري الدولي»
                                  // بياخد 194dp على 320dp وكارت معاه بلاطة ولوجو، فالقص
                                  // كان بيخلّي الاسم «البنك التجا…». FittedBox بيحافظ على
                                  // سطر واحد وبيمنع القص في أي مقاس خط.
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      bankDisplayName(bankName),
                                      maxLines: 1,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  // «محفظة إلكترونية» كانت بتتقص على ٣٢٠ لأن جنبها لوجو
                                  // وشريحة الاتصال. بتصغر بدل ما تتقص، زي اسم البنك فوقها.
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      _getCardTypeLabel(
                                        '${card['account_type']}',
                                      ),
                                      maxLines: 1,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            // الشريحة اتشالت: تفاصيلها (سبع خطوط تلامس) مش بتترسم صح على
                            // 2x، وكتلة ذهبية تانية جانب المبلغ بتزاحمه. الاتصال اللاتلامسي
                            // لوحده على الطرف، واللوجو على اليمين، والاسم في النص.
                            const ContactlessGlyph(size: 22),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // الكارت كان بيكتب الرصيد «الحد الائتماني المتاح»، وده كان
                            // بيناقض تنبيه «حدد الحد الائتماني» فوقه: سطر بيقول الحد مش
                            // مسجّل، وسطر تاني بيسمّي رقم الحد. الرقم اللي على الكارت هو
                            // الرصيد (المديونية)، فبيتسمّى باسمه، والحد بيتكتب في سطر
                            // لوحده لما يكون مسجّل فعلاً.
                            Text(
                              // رصيد سالب على الكارت مش خطأ: المتاح بقى أكتر من الحد، يعني
                              // عليه فلوس له هو. بيتسمّى باسمه بدل «المستحق» بالسالب.
                              !isCredit
                                  ? 'رصيد الحساب'
                                  : (legacyAvailable
                                        ? 'الحد الائتماني المتاح'
                                        : (cardBalance < 0
                                              ? 'رصيد دائن على الكارت'
                                              : 'المستحق على الكارت')),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              // أبيض صريح مش 70%: على خطوط النقشة الأبيض70 بينزل لـ3.86:1،
                              // والأبيض الصريح 5.98:1 — والاتنين على 11px.
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: MoneyText(
                                formatMoney(card['balance'] as num),
                                textDirection: TextDirection.ltr,
                                maxLines: 1,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 26,
                                  height: 1.1,
                                ),
                              ),
                            ),
                            // الحد الائتماني المسجّل بيظهر في سطر لوحده تحت الرصيد، عشان
                            // يبان الفرق بين «المستحق» و«الحد».
                            if (isCredit &&
                                card['credit_limit'] != null) ...<Widget>[
                              const SizedBox(height: 2),
                              Text(
                                'الحد الائتماني ${formatMoney(card['credit_limit'] as num)}',
                                key: const Key('card-credit-limit-line'),
                                textDirection: TextDirection.rtl,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ],
                        ),
                        Row(
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  '****  ****  ****  ${card['last4']}',
                                  textDirection: TextDirection.ltr,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    letterSpacing: 2,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'صالحة حتى',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              '12/28',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// مربع اللوجو في صف الحساب: أبيض على الغامق، رمادي فاتح على الفاتح، عشان
  /// يفضل واضح في الثيمين. نفس المقاس في الحالتين، فملف اللوجو لما يوصل
  /// بيدخل من غير ما الصف يتحرك.
  Widget _bankLogoTile(String bankName, {double size = 42}) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final int? number = bankNumberFor(bankName);
    // العلامة العريضة (wideMark في السجل) بتاخد بلاطة بعرض الضعف. البادج كان
    // بيطلب ٢×size من جوه، بس المربع الثابت ٤٢ كان بيقصّه لـ٣٤، فاللوك-أب
    // كان بيترسم صغير (فودافون كاش ٣٤×١٣). والبلاطة بقت بلون العلامة نفسه،
    // فمفيش بلاطة بيضا ورا بلاطة غامقة.
    final bool wide = bankLogoIsWide(number);
    return Container(
      width: wide ? size * 2 : size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bankLogoPlateColor(number, dark: isDark),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: AppColors.secondaryText(context).withOpacity(0.18),
        ),
      ),
      child: BankLogoBadge(
        number: number,
        monogram: bankMonogram(bankName),
        arabicName: bankName,
        size: size - 8,
        dark: isDark,
      ),
    );
  }

  String _accountKindLabel(String type) {
    switch (type) {
      case 'credit_card':
        return 'بطاقة ائتمان';
      case 'debit_card':
        return 'حساب جاري';
      case 'wallet':
        return 'محفظة إلكترونية';
      default:
        return 'حساب بنكي';
    }
  }

  /// لوجو البنك في مربع أبيض بحدود مدوّرة. البادج نفسه بيتعامل مع التلات حالات
  /// (لوجو، لودينج، مونوجرام)، فلما ملف اللوجو يوصل بيتغيّر من غير أي تغيير
  /// في المقاس.
  Widget _bankLogoSquare(String bankName, {double size = 34}) {
    // البادّة كانت 3dp ونصف قطر الاستدارة 0.28×34 = 9.5dp، فقوس الزاوية
    // (9.5×(1-1/√2) ≈ 2.8dp) كان بياكل البادّة كلها في الأربع أركان: شريط
    // CIB الأزرق كان بيلزق في الحد وحيطة الحرف C كانت بتتقص. البادّة بقت
    // 4dp والاستدارة 0.22×34 = 7.5dp، فالقوس 2.2dp وبيفضل 1.8dp فاضي.
    // والأبيض بقى 92% بدل 100% عشان ما يبقاش بلوك أبيض بيزاحم المبلغ.
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bankLogoPlateColor(
          bankNumberFor(bankName),
          dark: Theme.of(context).brightness == Brightness.dark,
        ),
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      child: BankLogoBadge(
        number: bankNumberFor(bankName),
        monogram: bankMonogram(bankName),
        arabicName: bankName,
        size: size - 8,
      ),
    );
  }

  /// كاروسيل مكدّس: البطاقة الحالية في المقدمة، واللي بعدها بتطل من وراها
  /// من ناحية واحدة بس. السحب بيغيّر البطاقة، والنقط تحت بتقول فين أنت.
  Widget _buildCardsCarousel(List<Map<String, dynamic>> cards) {
    final int index = _cardIndex.clamp(0, cards.length - 1);
    final Map<String, dynamic> card = cards[index];
    final Map<String, dynamic>? next = index + 1 < cards.length
        ? cards[index + 1]
        : null;
    void go(int delta) {
      final int target = (index + delta).clamp(0, cards.length - 1);
      if (target != index) setState(() => _cardIndex = target);
    }

    return Column(
      children: <Widget>[
        // الكارت اللي لسه مالهوش حد ائتماني بيقول كده هنا، والضغط بيفتح
        // التعديل على الخانة دي بالظبط. السطر بيختفي أول ما الحد يتسجل.
        if (needsCreditLimit(card))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: TextButton.icon(
              key: const Key('card-needs-limit'),
              onPressed: () =>
                  _showEditAccountDialog(card, focusCreditLimit: true),
              icon: const Icon(Icons.error_outline, size: 16),
              label: const Text('حدد الحد الائتماني'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.debit(context),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        SizedBox(
          height: 218,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // كارت الائتمان بيفتح شاشة البطاقة كحساب. البطاقات المدينة
            // والمحافظ مالهاش الشاشة دي، فالنقرة عليهم مابتفتحش حاجة.
            onTap: () {
              if (card['account_type'].toString() == 'credit_card') {
                _openCardAccount(card);
              }
            },
            onHorizontalDragEnd: (DragEndDetails details) {
              final double v = details.primaryVelocity ?? 0;
              if (v < -120) {
                go(1);
              } else if (v > 120) {
                go(-1);
              }
            },
            child: Stack(
              children: <Widget>[
                // اللي بعدها ورا الكارت بالكامل، والكارت الحالي بيتزحزح
                // 34px فبيبان منها طرف واحد نضيف.
                if (next != null)
                  Positioned.fill(
                    child: _buildCardSurface(
                      next,
                      _cardThemeFor(next),
                      shadow: false,
                      bare: true,
                    ),
                  ),
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: next == null ? 0 : 34,
                  right: 0,
                  // الضغط المطوّل على الكارت بيفتح نفس تأكيد الحذف اللي أيقونة
                  // الحذف في قائمة الحسابات بتفتحه. الجيستشر ده جوه واحد تاني
                  // بيسحب أفقي: الضغط المطوّل بيكسب الـarena بعد ما الـ500ms
                  // يعدّوا والصباع ساكن، والسحب بيكسب لما الصباع يتحرك، فالاتنين
                  // بيعيشوا مع بعض. (الاختبار في test/home_card_long_press_test.dart
                  // بيثبت الاتنين.)
                  child: GestureDetector(
                    key: const Key('home-card-front'),
                    behavior: HitTestBehavior.opaque,
                    onLongPress: () => _confirmDeleteAccount(card),
                    child: _buildCardSurface(card, _cardThemeFor(card)),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (cards.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (var i = 0; i < cards.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _cardIndex = i),
                    child: Container(
                      width: i == index ? 18 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i == index
                            ? const Color(0xFF10B981)
                            : AppColors.secondaryText(context)
                                  .withOpacity(0.35),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        // التلميح عايش جنب اللي بيعمله. كان قبل كده بره الكاروسيل، والهاندلر
        // اللي بيتكلم عنه كان في كارت مش مستخدم — فالوعد فضل على الشاشة
        // والضغط المطوّل مش موجود.
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'اضغط مطوّل على البطاقة لحذفها، أو على أيقونة الحذف في قائمة الحسابات.',
            key: const Key('home-card-hint'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }
}
