// شاشة «اتصل بينا» + إرسال سجل الأعطال.
//
// وجهة التواصل ثابت واحد تحت (kContactDestination) ومتسابة فاضية لحد ما صاحب المشروع
// يقرر: بريد ولا GitHub Issues. مستحيل يتحط بريده الشخصي في تطبيق هيتنشر،
// فالشاشة بتتعامل مع «لسه مش متحدد» كحالة عادية مش كخطأ.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'crash_log.dart';

/// نوع الوجهة: بريد أو رابط.
enum ContactKind { email, url, unset }

/// وجهة التواصل. غيّر السطر ده بس لما القرار يتحدد:
///   const ContactDestination kContactDestination =
///       ContactDestination.email('support@example.com');
///   const ContactDestination kContactDestination =
///       ContactDestination.url('https://github.com/OWNER/REPO/issues');
@immutable
class ContactDestination {
  const ContactDestination._(this.kind, this.value);

  const ContactDestination.unset() : this._(ContactKind.unset, '');
  const ContactDestination.email(String address)
    : this._(ContactKind.email, address);
  const ContactDestination.url(String link) : this._(ContactKind.url, link);

  final ContactKind kind;
  final String value;

  bool get isSet => kind != ContactKind.unset && value.trim().isNotEmpty;
}

/// وجهة التواصل: صفحة إنشاء Issue جديدة في ريبو المشروع العام.
/// صاحب المشروع اختار GitHub Issues مش بريد. اتأكدت إن Issues مفعّلة على الريبو
/// (`has_issues: true` من GitHub API) وإن المسار `issues/new` موجود — الزائر
/// غير المسجل بيتحوّل لتسجيل الدخول مع `return_to` للمسار ده، مش 404.
const ContactDestination kContactDestination = ContactDestination.url(
  'https://github.com/Mojake0078/smart-wallet-tracker/issues/new',
);

class ContactScreen extends StatefulWidget {
  const ContactScreen({
    super.key,
    this.transport = const ShareSheetCrashLogTransport(),
  });

  /// طريقة توصيل السجل — قابلة للتبديل (ملف / حافظة / mailto بعدين).
  final CrashLogTransport transport;

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    CrashLogger.instance.setScreen('اتصل بينا');
  }

  Future<void> _prepareLog() async {
    setState(() => _busy = true);
    final String log = await CrashLogger.instance.read();
    if (!mounted) return;
    setState(() => _busy = false);
    if (log.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش أعطال مسجلة — ده خبر حلو.')),
      );
      return;
    }
    final bool done = await widget.transport.deliver(context, log);
    if (!mounted || !done) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${widget.transport.label}: تم. ابعت الملف في رسالة.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ContactDestination destination = kContactDestination;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'اتصل بينا',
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
                  'عايز تكلمنا؟',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  'أي مشكلة أو اقتراح: افتح Issue جديدة على GitHub واكتب اللي '
                  'حصل. ولو التطبيق عمل حاجة غريبة، ارفق سجل الأعطال معاك — '
                  'بيخلينا نلاقي السبب أسرع بكتير.',
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                _destinationRow(destination),
              ],
            ),
          ),
          const SizedBox(height: 14),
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
                  'سجل الأعطال',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  'بيتسجل محلياً على تليفونك: وقت العطل، إصدار التطبيق، الخطأ، '
                  'وآخر شاشة كنت فيها. مفيش فيه أي رسالة أو رقم حساب أو مبلغ — '
                  'الأرقام كلها بتتشال قبل ما يتكتب. الزرار بجهّز الملف ويفتح '
                  'شيت المشاركة، وإنت اللي بتختار تبعته فين.',
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _busy ? null : _prepareLog,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.bug_report_outlined),
                    label: Text(widget.transport.label),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'مفيش حاجة بتتبعت لوحدها: بنجهّز الملف بس، والمشاركة بإيدك.',
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _destinationRow(ContactDestination destination) {
    if (!destination.isSet) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.secondaryText(context).withOpacity(0.10),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.info_outline,
              size: 18,
              color: AppColors.secondaryText(context),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'طريقة التواصل لسه مش متحددة — جاية في تحديث قريب.',
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final bool isEmail = destination.kind == ContactKind.email;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.credit(context).withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isEmail ? Icons.alternate_email : Icons.link,
            size: 18,
            color: AppColors.credit(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              destination.value,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: AppColors.credit(context),
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
