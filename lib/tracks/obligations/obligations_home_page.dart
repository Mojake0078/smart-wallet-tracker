// صفحة المسار: الخمس بنود في مكان واحد، وكل واحد بشاشته.
//
// الصفحة دي هي اللي صف الإعدادات بيفتحها. الشاشات كلها بتاخد المخزن من فوق،
// فالاختبار بيدّيها نسخة مزيفة وبيختبر الشاشة نفسها.
import 'package:flutter/material.dart';

import '../../app_icons.dart';
import 'card_due_page.dart';
import 'gameya_page.dart';
import 'loans_page.dart';
import 'paid_marks_page.dart';
import 'reminders.dart';
import 'split_bill.dart';
import 'split_bill_page.dart';
import 'store.dart';
import 'ui.dart';

class ObligationsHomePage extends StatelessWidget {
  const ObligationsHomePage({
    super.key,
    required this.repository,
    this.now,
    this.scheduler,
    this.shareLauncher = const SystemShareLauncher(),
  });

  final ObligationsRepository repository;
  final DateTime? now;
  final ObligationReminderScheduler? scheduler;
  final ShareLauncher shareLauncher;

  @override
  Widget build(BuildContext context) {
    final List<_Entry> entries = <_Entry>[
      _Entry(
        title: 'علّم مدفوع',
        subtitle: 'لمسة واحدة تعلّم القسط أو الاشتراك مدفوع، من غير خصم مزدوج',
        icon: AppIcons.checkCircle,
        builder: (BuildContext context) =>
            PaidMarksPage(repository: repository, now: now),
      ),
      _Entry(
        title: 'مواعيد سداد الكروت',
        subtitle: 'موعد السداد والحد الأدنى والتذكير قبل الموعد',
        icon: AppIcons.creditCard,
        builder: (BuildContext context) => CardDuePage(
          repository: repository,
          now: now,
          scheduler: scheduler,
        ),
      ),
      _Entry(
        title: 'الجمعية',
        subtitle: 'أسهم وأدوار ومدير، والقبض مربوط بالتقويم',
        icon: AppIcons.usersThree,
        builder: (BuildContext context) =>
            GameyaPage(repository: repository, now: now),
      ),
      _Entry(
        title: 'السلف',
        subtitle: 'سلف لأشخاص بدفعات، ومصروفك بنصيبك انت بس',
        icon: AppIcons.handHeart,
        builder: (BuildContext context) =>
            LoansPage(repository: repository, now: now),
      ),
      _Entry(
        title: 'تقسيم فاتورة',
        subtitle: 'اقسم فاتورة وتابع مين دفع، ورسالة بتتبعت بموافقتك',
        icon: AppIcons.fileText,
        builder: (BuildContext context) => SplitBillPage(
          repository: repository,
          now: now,
          launcher: shareLauncher,
        ),
      ),
    ];

    return OraScreen(
      title: 'الالتزامات والأشخاص',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: <Widget>[
          const OraNote(
            'البنود دي مابتحركش فلوس لوحدها: مفيش مصروف بيتسجل من هنا، ومفيش '
            'رسالة بتتبعت من غير موافقتك على نصها.',
          ),
          const SizedBox(height: 14),
          for (final _Entry entry in entries) ...<Widget>[
            OraCard(
              padding: EdgeInsets.zero,
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                key: Key('obligations-entry-${entry.title}'),
                leading: Icon(entry.icon, color: const Color(0xFF10B981)),
                title: Text(entry.title),
                subtitle: Text(
                  entry.subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                trailing: const Icon(AppIcons.caretLeft),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(kOraCardRadius),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: entry.builder),
                ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _Entry {
  const _Entry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.builder,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder builder;
}
