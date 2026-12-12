// صفحة الإعدادات: المظهر واللغة، النسخ الاحتياطي، المساعدة، وعن التطبيق.
//
// كل صف هنا بيعمل حاجة فعلية. مفيش مفتاح بيدّي إحساس إنه شغال وهو مش موصول
// بحاجة — اللغة الإنجليزية لسه مش موجودة، فالصف بيقول كده بدل ما يبقى سويتش
// ميت.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_info.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    required this.onBackupRestore,
    required this.onImportOldSms,
    required this.onSyncAccounts,
    this.unlinkedCount = 0,
    this.onUnlinkedTransactions,
    this.reviewCount = 0,
    this.onReviewMessages,
    required this.onContact,
    required this.onCrashLog,
  });

  final bool isDarkMode;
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

  final VoidCallback onContact;
  final VoidCallback onCrashLog;

  Future<void> _showLanguageSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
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
                leading: const Icon(Icons.check_circle, color: Color(0xFF10B981)),
                title: const Text('العربية'),
                subtitle: const Text('لغة التطبيق الحالية'),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: Icon(Icons.translate,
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

  void _showChangelog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('سجل التغييرات'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final AppChange change in kAppChangelog) ...<Widget>[
                  Text('${change.version} — ${change.date}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  for (final String line in change.lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $line',
                          style: const TextStyle(fontSize: 12)),
                    ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('تمام'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(children: children),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(right: 4, bottom: 8, top: 4),
        child: Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        _sectionTitle(context, 'المظهر واللغة'),
        _card(context, <Widget>[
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
            leading: const Icon(Icons.translate),
            title: const Text('اللغة'),
            subtitle: Text('العربية',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => _showLanguageSheet(context),
          ),
        ]),
        _sectionTitle(context, 'بياناتك'),
        _card(context, <Widget>[
          ListTile(
            key: const Key('settings-backup'),
            leading: const Icon(Icons.cloud_sync_outlined,
                color: Color(0xFF10B981)),
            title: const Text('النسخ الاحتياطي والاسترداد'),
            subtitle: Text('حفظ نسخة في ملف، أو استعادة من ملف',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(Icons.chevron_left),
            onTap: onBackupRestore,
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-import-old-sms'),
            leading: const Icon(Icons.mark_email_unread_outlined,
                color: Color(0xFF10B981)),
            title: const Text('استيراد من الرسايل القديمة'),
            subtitle: Text(
                'الرسائل البنكية القديمة من صندوق الرسائل. مسح تخزين أندرويد بيتعامل كتثبيت جديد.',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(Icons.chevron_left),
            onTap: onImportOldSms,
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-sync-accounts'),
            leading: const Icon(Icons.sync, color: Color(0xFF10B981)),
            title: const Text('مزامنة الحسابات'),
            subtitle: const Text('راجع المعاملات اللي ممكن تتربط بحساباتك'),
            trailing: const Icon(Icons.chevron_left),
            onTap: onSyncAccounts,
          ),
          if (onUnlinkedTransactions != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-unlinked-transactions'),
              leading: const Icon(Icons.link_off, color: Color(0xFF10B981)),
              title: const Text('معاملات من غير حساب'),
              subtitle: Text('$unlinkedCount معاملة'),
              trailing: const Icon(Icons.chevron_left),
              onTap: onUnlinkedTransactions,
            ),
          ],
          if (onReviewMessages != null) ...[
            const Divider(height: 1),
            ListTile(
              key: const Key('settings-review-queue'),
              leading: const Icon(Icons.mark_chat_unread_outlined,
                  color: Color(0xFF10B981)),
              title: const Text('رسايل محتاجة مراجعة'),
              subtitle: Text(reviewCount == 0
                  ? 'مفيش رسايل محتاجة مراجعة'
                  : '$reviewCount رسالة المحلّل ما قدرش يقراها'),
              trailing: const Icon(Icons.chevron_left),
              onTap: onReviewMessages,
            ),
          ],
        ]),
        _sectionTitle(context, 'المساعدة'),
        _card(context, <Widget>[
          ListTile(
            key: const Key('settings-contact'),
            leading: const Icon(Icons.support_agent,
                color: Color(0xFF10B981)),
            title: const Text('اتصل بينا'),
            subtitle: Text('مشكلة أو اقتراح — على GitHub Issues',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(Icons.chevron_left),
            onTap: onContact,
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-crash-log'),
            leading: const Icon(Icons.bug_report_outlined),
            title: const Text('سجل الأعطال'),
            subtitle: Text('من غير أرقام حسابات ولا مبالغ ولا نص رسائل',
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
            trailing: const Icon(Icons.chevron_left),
            onTap: onCrashLog,
          ),
        ]),
        _sectionTitle(context, 'عن التطبيق'),
        _card(context, <Widget>[
          ListTile(
            key: const Key('settings-version'),
            leading: const Icon(Icons.info_outline),
            title: const Text('الإصدار'),
            subtitle: Text('$kAppVersion ($kAppBuild)',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    color: AppColors.secondaryText(context), fontSize: 11)),
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('settings-changelog'),
            leading: const Icon(Icons.history),
            title: const Text('سجل التغييرات'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => _showChangelog(context),
          ),
        ]),
      ],
    );
  }
}
