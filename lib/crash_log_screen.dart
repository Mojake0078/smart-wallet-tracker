// شاشة سجل الأعطال: تعرض اللي اتسجل بالحرف، وتدّي المستخدم طريق يطلّعه أو
// يمسحه. مفيش إرسال تلقائي ولا صلاحية جديدة — التوصيل بيحصل بضغطة منه.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'crash_log.dart';

class CrashLogScreen extends StatefulWidget {
  const CrashLogScreen({
    super.key,
    this.transport = const ShareSheetCrashLogTransport(),
  });

  final CrashLogTransport transport;

  @override
  State<CrashLogScreen> createState() => _CrashLogScreenState();
}

class _CrashLogScreenState extends State<CrashLogScreen> {
  String? _log;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    CrashLogger.instance.setScreen('سجل الأعطال');
    _load();
  }

  Future<void> _load() async {
    final String log = await CrashLogger.instance.read();
    if (mounted) setState(() => _log = log);
  }

  Future<void> _share() async {
    final String log = (_log ?? '').trim();
    if (log.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش أعطال مسجلة — ده خبر حلو.')),
      );
      return;
    }
    setState(() => _busy = true);
    final bool done = await widget.transport.deliver(context, log);
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${widget.transport.label}: تم. ابعت الملف في رسالة.'),
        ),
      );
    }
  }

  Future<void> _clear() async {
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('مسح سجل الأعطال'),
          content: const Text(
            'هيتشال كل اللي اتسجل. لو هتبعت السجل لفريق التطوير، خد نسخة منه الأول.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('امسح'),
            ),
          ],
        ),
      ),
    );
    if (yes != true) return;
    await CrashLogger.instance.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final String log = (_log ?? '').trim();
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'سجل الأعطال',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'إيه اللي بيتسجل؟',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Text(
                  'الشاشة اللي حصل فيها العطل والخطأ نفسه. مفيش أرقام حسابات، '
                  'ولا مبالغ، ولا نص رسائل، ولا إيميلات ولا أرقام تليفونات.',
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (log.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text('مفيش أعطال مسجلة — ده خبر حلو.'),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                log,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ),
          const SizedBox(height: 16),
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
              ),
              onPressed: _busy ? null : _share,
              icon: const Icon(Icons.ios_share),
              label: Text(_busy ? 'بيتجهّز...' : 'طلّع السجل وابعته'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppColors.debit(context)),
                foregroundColor: AppColors.debit(context),
              ),
              onPressed: log.isEmpty ? null : _clear,
              icon: const Icon(Icons.delete_outline),
              label: const Text('امسح السجل'),
            ),
          ),
        ],
      ),
    );
  }
}
