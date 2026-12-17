// صفحة الإعدادات: المظهر واللغة، النسخ الاحتياطي، المساعدة، وعن التطبيق.
//
// كل صف هنا بيعمل حاجة فعلية. مفيش مفتاح بيدّي إحساس إنه شغال وهو مش موصول
// بحاجة — اللغة الإنجليزية لسه مش موجودة، فالصف بيقول كده بدل ما يبقى سويتش
// ميت.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'home_layout.dart';
import 'app_icons.dart';
import 'app_info.dart';
import 'app_lock.dart';
import 'auto_backup.dart';
import 'auto_backup_scheduler.dart';
import 'user_name.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.isDarkMode,
    this.userName = '',
    this.onEditUserName,
    required this.onToggleTheme,
    required this.onBackupRestore,
    required this.onImportOldSms,
    required this.onSyncAccounts,
    this.unlinkedCount = 0,
    this.onUnlinkedTransactions,
    this.reviewCount = 0,
    this.onReviewMessages,
    this.onReparseAll,
    this.onClearMessages,
    this.showTestTools = false,
    this.onManualTests,
    this.onSmsSimulator,
    this.onBenchmark,
    this.simulatedCount = 0,
    this.onSimulatedTransactions,
    this.rulesCount = 0,
    this.onCategoryRules,
    this.keywordsCount = 0,
    this.onKeywords,
    this.lock,
    required this.onContact,
    required this.onCrashLog,
    this.onExportRawMessages,
    this.onWhatsNew,
    this.onMonthlyReport,
    this.autoBackup,
    this.onRunAutoBackup,
    this.autoBackupScheduler,
    this.homeLayout = HomeLayout.defaults,
    this.onHomeLayoutChanged,
  });

  final bool isDarkMode;

  /// ترتيب أقسام الرئيسية والستايل، واللي بيتحفظ لما يتغيّروا.
  final HomeLayout homeLayout;
  final ValueChanged<HomeLayout>? onHomeLayoutChanged;

  /// الاسم المحفوظ، فاضي لو مفيش. الصف بيعرضه، والحوار بيفتح منه.
  final String userName;
  final VoidCallback? onEditUserName;
  final VoidCallback onToggleTheme;
  final VoidCallback onBackupRestore;
  final VoidCallback onImportOldSms;
  final VoidCallback onSyncAccounts;
  final int unlinkedCount;
  final VoidCallback? onUnlinkedTransactions;

  /// عدد الرسايل اللي المحلّل رفضها — بيتعرض على صفها زي صف المعاملات
  /// اللي من غير حساب.
  final int reviewCount;
  final VoidCallback? onReviewMessages;

  /// «إعادة قراءة كل الرسائل»: بتعيد تحليل النص الخام المحفوظ بالبارسر الحالي.
  final VoidCallback? onReparseAll;

  /// «مسح كل الرسائل»: بيمسح الرسايل المحفوظة (المعاملات وقايمة المراجعة)
  /// **وبيصفّر أرصدة الحسابات المفتوحة** معاها.
  final VoidCallback? onClearMessages;

  /// أدوات الاختبار (القائمة اليدوية والمُحاكي واختبار الـ1000 رسالة). كانت في
  /// قائمة ⋮ اللي اتشالت، وبقت صفوف هنا في بناء الاختبار بس.
  final bool showTestTools;
  final VoidCallback? onManualTests;
  final VoidCallback? onSmsSimulator;
  final VoidCallback? onBenchmark;

  /// عدد صفوف المحاكاة اللي زرعها مسار الاختبار في السجل الحقيقي. الصف مش
  /// بيظهر أصلاً لو صفر، فالمستخدم العادي مايشوفهوش.
  final int simulatedCount;
  final VoidCallback? onSimulatedTransactions;

  /// عدد قواعد التصنيف اللي التطبيق اتعلمها من تعديلاته.
  final int rulesCount;

  /// عدد كلمات المستخدم في قايمة الكلمات.
  final int keywordsCount;

  /// فتح شاشة قايمة الكلمات.
  final VoidCallback? onKeywords;
  final VoidCallback? onCategoryRules;

  /// حالة القفل: الصفوف بتتغيّر معاها، فالصفحة بتسمع عليها. null في
  /// الاختبارات اللي بتفتح الصفحة لوحدها من غير التطبيق.
  final AppLockController? lock;
  final VoidCallback onContact;
  final VoidCallback onCrashLog;

  /// تصدير الرسايل الخام: بيكتب ملف المستخدم بيخرجه بنفسه.
  final VoidCallback? onExportRawMessages;

  /// «التقرير الشهري»: شاشة فيها أرقام الشهر جاهزة للمشاركة كصورة أو نص.
  final VoidCallback? onMonthlyReport;

  /// النسخة الاحتياطية التلقائية: المخزن اللي بيقرا ويكتب موعدها، والوظيفة
  /// اللي بتعمل النسخة فعلاً. الصف بيدير حالته بنفسه.
  final AutoBackupStore? autoBackup;
  final Future<String?> Function()? onRunAutoBackup;

  /// جدولة الشغل الأسبوعي عند النظام: بتتسجّل وتتلغي مع السويتش.
  final AutoBackupScheduler? autoBackupScheduler;

  /// «الجديد في هذا الإصدار»: نفس شاشة ما بعد التحديث، بتفتح في أي وقت.
  final VoidCallback? onWhatsNew;

  String _lockSubtitle() {
    final AppLockController? lock = this.lock;
    if (lock == null) return '';
    if (!lock.settings.enabled) {
      return lock.notice ??
          'مقفول: البصمة أو رقم سر الجهاز بيمنع حد يشوف أرقامك';
    }
    return lock.biometricsAvailable
        ? 'مفعّل — بصمة، ورقم سر الجهاز بديل'
        : 'مفعّل — رقم سر الجهاز بس (مفيش بصمة على الجهاز)';
  }

  Future<void> _toggleLock(BuildContext context, bool value) async {
    final AppLockController? lock = this.lock;
    if (lock == null) return;
    if (!value) {
      await lock.disable();
      return;
    }
    final bool ok = await lock.enable();
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(lock.notice ?? 'القفل ما اتشغّلش.')));
    }
  }

  Future<void> _showLockTimeout(BuildContext context) async {
    final AppLockController? lock = this.lock;
    if (lock == null) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 6),
                child: Text('يقفل بعد ما تسيب التطبيق',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text('ده وقت الرجوع للتطبيق، مش وقت القفل نفسه.',
                    style: TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText(context))),
              ),
              for (final LockTimeout timeout in LockTimeout.values)
                ListTile(
                  key: Key('lock-timeout-${timeout.minutes}'),
                  title: Text(timeout.label),
                  trailing: lock.settings.timeout == timeout
                      ? const Icon(AppIcons.checkCircle,
                          color: Color(0xFF10B981))
                      : null,
                  onTap: () {
                    lock.setTimeout(timeout);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showLanguageSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 6),
                child: Text('اللغة',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              ListTile(
                leading: const Icon(AppIcons.checkCircle, color: Color(0xFF10B981)),
                title: const Text('العربية'),
                subtitle: const Text('لغة التطبيق الحالية'),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: Icon(AppIcons.translate,
                    color: AppColors.secondaryText(context)),
                title: const Text('English'),
                subtitle: const Text(
                    'لسه مش متاحة — التطبيق كله عربي دلوقتي. لو عايزها، ده شغل ترجمة منفصل.'),
                enabled: false,
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  /// سجل التغييرات كامل: كل إصدار بعنوانه وتاريخه، وتحته أقسام مرقّمة، كل
  /// قسم بعنوان قصير وبنود قصيرة تحته.
  ///
  /// الإصدار الواحد ممكن يطلع من البارسر كذا `AppChange` (واحد لكل مجموعة
  /// `###` في CHANGELOG)، فبنجمّعهم بنفس الإصدار والتاريخ قبل الرسم — وإلا
  /// العنوان كان هيتكرر مرة لكل مجموعة. الإصدار القديم اللي ملهوش عناوين
  /// بيفضل بنود مسطّحة زي ما كان.
  void _showChangelog(BuildContext context) {
    final List<List<AppChange>> versions = <List<AppChange>>[];
    for (final AppChange change in appChangelog) {
      if (versions.isNotEmpty &&
          versions.last.first.version == change.version &&
          versions.last.first.date == change.date) {
        versions.last.add(change);
      } else {
        versions.add(<AppChange>[change]);
      }
    }
    final Color primary = Theme.of(context).primaryColor;
    final Color muted = AppColors.secondaryText(context);
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('سجل التغييرات'),
          contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          content: SingleChildScrollView(
            key: const Key('changelog-scroll'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (int v = 0; v < versions.length; v++) ...<Widget>[
                  if (v > 0) const Divider(height: 30),
                  _changelogVersionHeader(versions[v].first, primary, muted),
                  for (final AppChange group in versions[v])
                    if (group.title.isNotEmpty)
                      _changelogSection(
                        number: _sectionNumber(versions[v], group),
                        title: group.title,
                        lines: group.lines,
                        primary: primary,
                        muted: muted,
                      )
                    else
                      _changelogPlainLines(group.lines, muted),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('تمام'),
            ),
          ],
        ),
      ),
    );
  }

  /// رقم القسم جوه الإصدار: بيعدّ المجموعات اللي ليها عنوان بس.
  int _sectionNumber(List<AppChange> version, AppChange group) {
    var n = 0;
    for (final AppChange entry in version) {
      if (entry.title.isEmpty) continue;
      n++;
      if (identical(entry, group)) return n;
    }
    return n;
  }

  /// رأس الإصدار: الرقم على اليمين والتاريخ على الشمال، أوضح من سطر واحد
  /// مختلط بيتقلب ترتيبه في العربية.
  Widget _changelogVersionHeader(AppChange first, Color primary, Color muted) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          Text(first.version,
              key: Key('changelog-version-${first.version}'),
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: primary)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(first.date,
                style: TextStyle(fontSize: 11, color: muted),
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left),
          ),
        ],
      ),
    );
  }

  /// قسم مرقّم: دايرة فيها الرقم، وجنبها العنوان، وتحتهم البنود.
  Widget _changelogSection({
    required int number,
    required String title,
    required List<String> lines,
    required Color primary,
    required Color muted,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // خط رفيع بين الأقسام: الفصل يبان من غير ما نضيف عنوان تاني.
          if (number > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Divider(height: 1, thickness: 0.6, color: muted.withOpacity(0.35)),
            ),
          Row(
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: primary.withOpacity(0.16)),
                child: Text(_arabicDigits(number),
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: primary)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title,
                    key: Key('changelog-heading-$title'),
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: primary)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final String line in lines)
            Padding(
              padding: const EdgeInsets.only(right: 36),
              child: _changelogLine(line, muted),
            ),
        ],
      ),
    );
  }

  /// البنود المسطّحة لإصدار قديم ملهوش عناوين: نفس شكل الملف قبل الأقسام.
  Widget _changelogPlainLines(List<String> lines, Color muted) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final String line in lines) _changelogLine(line, muted),
        const SizedBox(height: 6),
      ],
    );
  }

  /// بند واحد: نقطة صغيرة، والكلام جنبها، والملفوف بيتحاذى تحت أول حرف مش
  /// تحت النقطة. والسطر الإنجليزي بيتكتب من الشمال لليمين، وإلا النقطة
  /// والقفلة بيتقلبوا في سياق عربي.
  Widget _changelogLine(String line, Color muted) {
    final bool arabic = _arabicLetters.hasMatch(line);
    return Directionality(
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.only(top: 3, bottom: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: muted.withOpacity(0.75)),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(line,
                  style: const TextStyle(fontSize: 12.5, height: 1.45)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, List<Widget> children) {
    // Material مش Container: الـListTile بيرسم خلفيته وموجة الضغط على أقرب
    // Material فوقه، فلو الحاوية DecoratedBox بلون، الموجة بتترسم تحت الكارت
    // ومابتتشافش (وفلاتر 3.47+ بتشتكي منها في وضع الديبج). نفس اللون ونفس
    // الاستدارة بالظبط، بس اللمسة بقت شغالة.
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      ),
    );
  }

  /// اختيار الستايل: لونين موجودين في التطبيق بالفعل.
  Future<void> _showHomeStyleSheet(BuildContext context) async {
    final HomeLayout layout = homeLayout;
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Padding(
              padding: EdgeInsetsDirectional.fromSTEB(16, 0, 16, 6),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('ستايل الرئيسية',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            for (final MapEntry<String, String> entry in kHomeStyles.entries)
              ListTile(
                key: Key('home-style-${entry.key}'),
                title: Text(entry.value),
                trailing: entry.key == layout.style
                    ? const Icon(AppIcons.checkCircle,
                        color: Color(0xFF10B981))
                    : null,
                onTap: () => Navigator.of(sheet).pop(entry.key),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || picked == layout.style) return;
    onHomeLayoutChanged?.call(layout.copyWith(style: picked));
  }

  /// ترتيب الأقسام بالسحب. الترتيب بيتحفظ لما «حفظ الترتيب» تتكبس، مش مع
  /// كل سحبة — عشان السحب الغلط ما يتسجلش.
  Future<void> _showHomeOrderSheet(BuildContext context) async {
    List<HomeSection> order = List<HomeSection>.of(homeLayout.order);
    final List<HomeSection>? result =
        await showModalBottomSheet<List<HomeSection>>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheet) => StatefulBuilder(
        builder: (BuildContext sheet, StateSetter setSheetState) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Padding(
                padding: EdgeInsetsDirectional.fromSTEB(16, 0, 16, 6),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('ترتيب أقسام الرئيسية',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    'اسحب القسم من مكانه، والترتيب بيتحفظ لما تكبس حفظ.',
                    style: TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText(context)),
                  ),
                ),
              ),
              SizedBox(
                height: order.length * 56,
                child: ReorderableListView.builder(
                  buildDefaultDragHandles: true,
                  itemCount: order.length,
                  onReorder: (int oldIndex, int newIndex) {
                    setSheetState(() {
                      order = HomeLayout.moveTo(
                        order,
                        oldIndex,
                        newIndex > oldIndex ? newIndex - 1 : newIndex,
                      );
                    });
                  },
                  itemBuilder: (BuildContext rowContext, int index) =>
                      ListTile(
                    key: ValueKey<String>('home-order-${order[index].name}'),
                    leading: const Icon(AppIcons.arrowsDownUp, size: 18),
                    title: Text(kHomeSectionTitles[order[index]]!),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('home-order-save'),
                    onPressed: () => Navigator.of(sheet).pop(order),
                    child: const Text('حفظ الترتيب'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (result == null) return;
    onHomeLayoutChanged?.call(homeLayout.copyWith(order: result));
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(right: 4, bottom: 8, top: 4),
        child: Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    // القفل بيتغيّر من جوه الصفحة نفسها (سويتش، مهلة)، والصفحة لازم تعرض
    // الحالة الجديدة من غير ما حد يعمل setState من بره.
    final AppLockController? lock = this.lock;
    if (lock == null) return _buildList(context);
    return AnimatedBuilder(
      animation: lock,
      builder: (BuildContext context, Widget? _) => _buildList(context),
    );
  }

  Widget _buildList(BuildContext context) {
    // متغيّر محلي عشان التحليل يعرف إنه مش null جوّه القسم.
    final AppLockController? lock = this.lock;
    // آخر صف لازم يطلع كامل فوق شريط التبويبات: مسافة سفلية بتساوي الـsafe
    // area + ارتفاع الشريط، عشان «سجل التغييرات» مايفضلش مقصوص على أي شاشة.
    final double bottomInset =
        16 + MediaQuery.viewPaddingOf(context).bottom + 72;
    return ListView(
      // مفتاح للقايمة نفسها: اختبار الجهاز بيلفّ لحد صفوف «الاختبار» اللي
      // تحت الشاشة، ومحتاج Scrollable معيّن يلفّه بدل ما يخمّن.
      key: const Key('settings-list'),
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset),
      children: <Widget>[
        _sectionTitle(context, 'المظهر واللغة'),
        _card(context, <Widget>[
          ListTile(
            key: const Key('settings-user-name'),
            title: const Text(UserNameText.settingsTitle),
            subtitle: Text(
              userName.isEmpty ? UserNameText.settingsEmpty : userName,
              style: TextStyle(
                  color: AppColors.secondaryText(context), fontSize: 11),
            ),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: onEditUserName,
          ),
          const Divider(height: 1),
          SwitchListTile(
            key: const Key('settings-dark-mode'),
            value: isDarkMode,
            activeColor: const Color(0xFF10B981),
            title: const Text('الوضع الليلي'),
            subtitle: Text(
              isDarkMode ? 'غامق دلوقتي' : 'فاتح دلوقتي',
              style: TextStyle(
                  color: AppColors.secondaryText(context), fontSize: 11),
            ),
            onChanged: (_) => onToggleTheme(),
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-language'),
            leading: const Icon(AppIcons.translate),
            title: const Text('اللغة'),
            subtitle: Text('العربية',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: () => _showLanguageSheet(context),
          ),
        ]),
        _sectionTitle(context, 'الرئيسية'),
        _card(context, <Widget>[
          ListTile(
            key: const Key('settings-home-style'),
            leading: const Icon(AppIcons.squaresFour,
                color: Color(0xFF10B981)),
            title: const Text('ستايل الرئيسية'),
            subtitle: Text(
              kHomeStyles[homeLayout.style] ?? '',
              style: TextStyle(
                  color: AppColors.secondaryText(context), fontSize: 11),
            ),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: () => _showHomeStyleSheet(context),
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-home-order'),
            leading: const Icon(AppIcons.listChecks,
                color: Color(0xFF10B981)),
            title: const Text('ترتيب أقسام الرئيسية'),
            subtitle: Text(
              <String>[
                for (final HomeSection section in homeLayout.order)
                  kHomeSectionTitles[section]!,
              ].join(' ← '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: AppColors.secondaryText(context), fontSize: 11),
            ),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: () => _showHomeOrderSheet(context),
          ),
        ]),
        _sectionTitle(context, 'بياناتك'),
        _card(context, <Widget>[
          ListTile(
            key: const Key('settings-backup'),
            leading: const Icon(AppIcons.cloudArrowUp,
                color: Color(0xFF10B981)),
            title: const Text('النسخ الاحتياطي والاسترداد'),
            subtitle: Text('حفظ نسخة في ملف، أو استعادة من ملف',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: onBackupRestore,
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-import-old-sms'),
            leading: const Icon(AppIcons.envelopeSimple,
                color: Color(0xFF10B981)),
            title: const Text('استيراد من الرسايل القديمة'),
            subtitle: Text(
                'الرسائل البنكية القديمة من صندوق الرسائل. مسح تخزين أندرويد بيتعامل كتثبيت جديد.',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: onImportOldSms,
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-sync-accounts'),
            leading: const Icon(AppIcons.arrowsClockwise, color: Color(0xFF10B981)),
            title: const Text('مزامنة الحسابات'),
            subtitle: const Text('راجع المعاملات اللي ممكن تتربط بحساباتك'),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: onSyncAccounts,
          ),
          if (onUnlinkedTransactions != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-unlinked-transactions'),
              leading: const Icon(AppIcons.linkBreak, color: Color(0xFF10B981)),
              title: const Text('معاملات من غير حساب'),
              subtitle: Text('$unlinkedCount معاملة'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onUnlinkedTransactions,
            ),
          ],
          if (onCategoryRules != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-category-rules'),
              leading: const Icon(AppIcons.sparkle, color: Color(0xFF10B981)),
              title: const Text('قواعد التصنيف'),
              subtitle: Text(rulesCount == 0
                  ? 'مفيش قواعد لسه — بتتعلم لما تغيّر تصنيف معاملة'
                  : '$rulesCount قاعدة اتعلمتها من تعديلاتك'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onCategoryRules,
            ),
          ],
          if (onKeywords != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-keywords'),
              leading: const Icon(AppIcons.chatCircleText,
                  color: Color(0xFF10B981)),
              title: const Text('قايمة الكلمات'),
              subtitle: Text(keywordsCount == 0
                  ? 'الكلمات اللي بتقرر الرسالة دي حركة مالية ولا لأ'
                  : '$keywordsCount كلمة بتقرر إيه اللي بيتسجّل'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onKeywords,
            ),
          ],
          if (onReviewMessages != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-review-queue'),
              leading: const Icon(AppIcons.chatCircleText,
                  color: Color(0xFF10B981)),
              title: const Text('رسايل محتاجة مراجعة'),
              subtitle: Text(reviewCount == 0
                  ? 'مفيش رسايل محتاجة مراجعة'
                  : '$reviewCount رسالة المحلّل ما قدرش يقراها'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onReviewMessages,
            ),
          ],
          if (simulatedCount > 0 && onSimulatedTransactions != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-simulated-transactions'),
              leading: const Icon(AppIcons.warning,
                  color: Color(0xFFB45309)),
              title: const Text('معاملات المحاكاة'),
              subtitle: Text(
                  '$simulatedCount صف اتزرعوا من شاشة الاختبار — اضغط تشيلهم'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onSimulatedTransactions,
            ),
          ],
          if (onExportRawMessages != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-export-raw'),
              leading: const Icon(AppIcons.export, color: Color(0xFF10B981)),
              title: const Text('تصدير الرسايل الخام'),
              subtitle: const Text(
                  'ملف فيه كل رسالة محفوظة بنصّها ومرسلها ووقتها — التطبيق مابيرفعوش، إنت اللي تبعته'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onExportRawMessages,
            ),
          ],
          if (onMonthlyReport != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-monthly-report'),
              leading: const Icon(AppIcons.fileText, color: Color(0xFF10B981)),
              title: const Text('التقرير الشهري'),
              subtitle: const Text(
                  'دخل الشهر ومصروفه وأكبر ٥ مصارف — جاهز تبعته صورة أو نص'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onMonthlyReport,
            ),
          ],
          if (onReparseAll != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-reparse-all'),
              leading: const Icon(AppIcons.arrowClockwise, color: Color(0xFF10B981)),
              title: const Text('إعادة قراءة كل الرسائل'),
              subtitle: const Text(
                  'بتقرا الرسايل المحفوظة بالبارسر الحالي وتصلّح اللي بقى يتقرا أحسن'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onReparseAll,
            ),
          ],
          // مسح الرسايل: نفس شكل الصفوف، واللون الخطر على الأيقونة بس.
          if (onClearMessages != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-clear-messages'),
              leading: Icon(Icons.delete_forever_outlined,
                  color: Theme.of(context).colorScheme.error),
              title: const Text('مسح كل الرسائل'),
              subtitle: const Text(
                  'بيمسح الرسايل المحفوظة ويصفّر أرصدة الحسابات معاها'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onClearMessages,
            ),
          ],
          if (autoBackup != null && onRunAutoBackup != null) ...[
            const Divider(height: 1),
            AutoBackupTile(
              store: autoBackup!,
              onRunNow: onRunAutoBackup!,
              scheduler: autoBackupScheduler,
            ),
          ],
        ]),
        if (lock != null) ...<Widget>[
        _sectionTitle(context, 'القفل والخصوصية'),
        _card(context, <Widget>[
          SwitchListTile(
            key: const Key('settings-app-lock'),
            value: lock.settings.enabled,
            activeColor: const Color(0xFF10B981),
            title: const Text('قفل التطبيق'),
            subtitle: Text(
              _lockSubtitle(),
              style: TextStyle(
                  color: AppColors.secondaryText(context), fontSize: 11),
            ),
            onChanged: (bool value) => _toggleLock(context, value),
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-lock-timeout'),
            enabled: lock.settings.enabled,
            leading: const Icon(AppIcons.timer),
            title: const Text('يقفل بعد'),
            subtitle: Text(lock.settings.timeout.label,
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: lock.settings.enabled
                ? () => _showLockTimeout(context)
                : null,
          ),
        ]),
        ],
        _sectionTitle(context, 'المساعدة'),
        _card(context, <Widget>[
          ListTile(
            key: const Key('settings-contact'),
            leading: const Icon(AppIcons.headset,
                color: Color(0xFF10B981)),
            title: const Text('اتصل بينا'),
            subtitle: Text('مشكلة أو اقتراح — على GitHub Issues',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: onContact,
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-crash-log'),
            leading: const Icon(AppIcons.bug),
            title: const Text('سجل الأعطال'),
            subtitle: Text('من غير أرقام حسابات ولا مبالغ ولا نص رسائل',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: onCrashLog,
          ),
        ]),
        _sectionTitle(context, 'عن التطبيق'),
        _card(context, <Widget>[
          ListTile(
            key: const Key('settings-version'),
            leading: const Icon(AppIcons.info),
            title: const Text('الإصدار'),
            subtitle: Text(appVersion.label,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-whats-new'),
            leading: const Icon(Icons.auto_awesome, color: Color(0xFF10B981)),
            title: const Text('الجديد في هذا الإصدار'),
            subtitle: Text('آخر اللي اتغيّر في ${appVersion.label}',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: onWhatsNew,
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-changelog'),
            leading: const Icon(AppIcons.clockCounterClockwise),
            title: const Text('سجل التغييرات'),
            trailing: const Icon(AppIcons.caretLeft),
            onTap: () => _showChangelog(context),
          ),
        ]),
        if (showTestTools) ...<Widget>[
          _sectionTitle(context, 'الاختبار'),
          _card(context, <Widget>[
            ListTile(
              key: const Key('settings-test-list'),
              leading: const Icon(AppIcons.listChecks, color: Color(0xFF10B981)),
              title: const Text('قائمة الاختبار اليدوي'),
              subtitle: const Text('السيناريوهات اللي بنجرّبها على الجهاز'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onManualTests,
            ),
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-simulator'),
              leading:
                  const Icon(AppIcons.flask, color: Color(0xFF10B981)),
              title: const Text('مُحاكي الرسائل البنكية'),
              subtitle: const Text('رسالة تجريبية واحدة أو الـ14 سيناريو'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onSmsSimulator,
            ),
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-benchmark'),
              leading: const Icon(AppIcons.gauge, color: Color(0xFF10B981)),
              title: const Text('اختبار إلزامي لـ1000 رسالة'),
              subtitle: const Text('بيقرا 1000 رسالة مولّدة ويقول النتيجة'),
              trailing: const Icon(AppIcons.caretLeft),
              onTap: onBenchmark,
            ),
          ]),
        ],
      ],
    );
  }
}

/// أرقام عربي للعرض: ١ ٢ ٣ ٤ بدل 1 2 3 4 وسط نص عربي.
String _arabicDigits(int n) {
  const List<String> digits = <String>[
    '٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩',
  ];
  return '$n'.split('').map((String d) => digits[int.parse(d)]).join();
}

/// أي سطر فيه حروف عربي بيتكتب من اليمين؛ الإنجليزي من الشمال.
final RegExp _arabicLetters = RegExp(r'[\u0600-\u06FF]');
