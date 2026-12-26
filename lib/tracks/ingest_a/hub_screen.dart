// شاشة استقبال المدخلات: المكان اللي بيتجمع فيه التلات مداخل.
//
// صف الإعدادات بيفتح الشاشة دي، وهي بتفتح: إضافة حركة، استيراد كشف،
// والإدخالات المنتظرة.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import 'add_entry_screen.dart';
import 'import_screen.dart';
import 'ingest_a_ui.dart';
import 'ledger_writer.dart';
import 'offline_queue.dart';
import 'queue_screen.dart';

class OraIngestHubScreen extends StatelessWidget {
  const OraIngestHubScreen({
    super.key,
    this.ledger,
    this.queue,
    this.now,
    this.isOnline,
    this.pickFile,
    this.loadAccounts,
  });

  final OraLedger? ledger;
  final OfflineEntryQueue? queue;
  final DateTime Function()? now;
  final Future<bool> Function()? isOnline;
  final Future<OraPickedFile?> Function()? pickFile;
  final Future<List<Map<String, dynamic>>> Function()? loadAccounts;

  Future<void> _open(BuildContext context, Widget screen) => Navigator.of(
    context,
  ).push<void>(MaterialPageRoute<void>(builder: (BuildContext _) => screen));

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('استقبال المدخلات'),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: <Widget>[
            Text(
              'سجّل حركة بإيدك، أو الصق رسالة بنك وسيب التطبيق يقراها، أو استورد كشف '
              'حساب. كل حاجة بتتشاف قبل ما تتسجل.',
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 12),
            _tile(
              context,
              key: const Key('ora-hub-add'),
              icon: AppIcons.receipt,
              title: 'إضافة حركة',
              subtitle: 'خانة مبلغ فيها آلة حاسبة، أو رسالة بنك تلزقها',
              onTap: () => _open(
                context,
                OraAddEntryScreen(
                  ledger: ledger,
                  queue: queue,
                  now: now,
                  isOnline: isOnline,
                  loadAccounts: loadAccounts,
                ),
              ),
            ),
            const SizedBox(height: 10),
            _tile(
              context,
              key: const Key('ora-hub-import'),
              icon: AppIcons.fileText,
              title: 'استيراد كشف حساب',
              subtitle: 'ملف CSV، بمعاينة كل سطر قبل التسجيل',
              onTap: () => _open(
                context,
                OraStatementImportScreen(
                  pickFile: pickFile,
                  ledger: ledger,
                  queue: queue,
                  now: now,
                  isOnline: isOnline,
                ),
              ),
            ),
            const SizedBox(height: 10),
            _tile(
              context,
              key: const Key('ora-hub-queue'),
              icon: AppIcons.timer,
              title: 'الإدخالات المنتظرة',
              subtitle: 'اللي اتسجل والشبكة مش موجودة، وبيتشال بعد ٧ أيام',
              onTap: () => _open(
                context,
                OraQueueScreen(queue: queue, ledger: ledger, now: now),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return OraCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: ListTile(
        key: key,
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)),
        trailing: const Icon(AppIcons.caretLeft),
        onTap: onTap,
      ),
    );
  }
}
