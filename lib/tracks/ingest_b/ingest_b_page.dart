/// شاشة «سجّل مصروف»: صوت، صورة فاتورة، أو جملة واحدة.
///
/// الشاشة بتدخل من صف واحد في الإعدادات (المسار مسجّل في `track_registry`)،
/// وكل مدخل فيها بيمر على نفس الحاجز: تحليل، ثم تأكيد المستخدم، ثم نفس مسار
/// التسجيل اللي التطبيق بيستخدمه. المدخل اللي التحليل مش واثق فيه بيروح
/// قايمة المراجعة `pending`، مش بيتحفظ كحقيقة.
library;

import 'package:flutter/material.dart';
import 'package:smart_bank_tracker_egypt/main.dart' show DatabaseService;

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../review_queue_page.dart';
import 'draft.dart';
import 'ingest_draft_page.dart';
import 'ingest_store.dart';
import 'invoice_image.dart';
import 'invoice_parser.dart';
import 'sentence_parser.dart';
import 'voice_intake.dart';
import 'voice_quota.dart';

class IngestBPage extends StatefulWidget {
  const IngestBPage({
    super.key,
    this.sink,
    this.metaStore,
    this.quotaStore,
    this.speech,
    this.imagePicker,
    this.textReader,
    this.clock,
    this.reviewPageBuilder,
  });

  /// الاختبار بيحط بدائل هنا. في التطبيق كله فاضي، وبيتبني من قاعدة التطبيق
  /// وخدمات الجهاز.
  final IngestSink? sink;
  final MetaStore? metaStore;
  final VoiceQuotaStore? quotaStore;
  final SpeechRecognizer? speech;
  final InvoiceImagePicker? imagePicker;
  final InvoiceTextReader? textReader;
  final DateTime Function()? clock;
  final WidgetBuilder? reviewPageBuilder;

  @override
  State<IngestBPage> createState() => _IngestBPageState();
}

class _IngestBPageState extends State<IngestBPage> {
  late final IngestSink _sink = widget.sink ?? ReviewQueueSink();
  late final MetaStore _meta = widget.metaStore ?? DatabaseMetaStore();
  late final VoiceQuotaStore _quota =
      widget.quotaStore ?? const VoiceQuotaStore();
  late final SpeechRecognizer _speech =
      widget.speech ?? const PlatformSpeechRecognizer();
  late final InvoiceImagePicker _picker =
      widget.imagePicker ?? const FilePickerInvoiceImagePicker();
  late final InvoiceTextReader _reader =
      widget.textReader ?? const MissingInvoiceTextReader();

  VoiceQuota? _quotaState;
  int _pending = 0;
  bool _busy = false;
  String? _notice;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final VoiceQuota quota = await _quota.read(_meta, now: _now);
      final int pending = await _sink.pendingCount();
      if (!mounted) return;
      setState(() {
        _quotaState = quota;
        _pending = pending;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _notice = 'ما قدرناش نقرا الحصة. جرّب تاني.');
    }
  }

  void _say(String message) {
    setState(() => _notice = message);
  }

  Future<void> _openDraft(IngestDraft draft) async {
    final DateTime capturedAt = _now;
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) =>
            IngestDraftPage(draft: draft, sink: _sink, capturedAt: capturedAt),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _recordByVoice() async {
    if (_busy) return;
    final VoiceQuota current = await _quota.read(_meta, now: _now);
    if (current.exhausted) {
      _say(
        'خلصت حصة الصوت الشهر ده (${current.limit} تسجيل). تقدر تكتب الجملة بدل الصوت.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final SpeechOutcome outcome = await _speech.listenOnce();
      if (!outcome.hasText) {
        _say(outcome.error ?? 'ما سمعتش حاجة. جرّب تاني.');
        return;
      }
      // الحصة بتتحسب على التسجيل اللي اتسمع فعلاً، مش على محاولة فشلت.
      await _quota.consume(_meta, now: _now);
      await _load();
      if (!mounted) return;
      await _openDraft(
        parseExpenseSentence(
          outcome.text!,
          now: _now,
          source: IngestSource.voice,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recordBySentence() async {
    if (_busy) return;
    final String? sentence = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _SentenceSheet(),
    );
    if (sentence == null || sentence.trim().isEmpty || !mounted) return;
    await _openDraft(parseExpenseSentence(sentence, now: _now));
  }

  Future<void> _recordByInvoice() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final PickedInvoiceImage? image = await _picker.pick();
      if (image == null) return;
      final InvoiceOcrOutcome ocr = await _reader.readText(image.path);
      if (!ocr.hasText) {
        _say(ocr.error ?? kInvoiceReaderMissing);
        return;
      }
      if (!mounted) return;
      await _openDraft(parseInvoiceText(ocr.text!, now: _now));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openReview() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: widget.reviewPageBuilder ?? _defaultReviewPage,
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final VoiceQuota? quota = _quotaState;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('سجّل مصروف')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            _card(<Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Text(
                  'سجّل مصروفك بصوتك، أو بصورة فاتورة، أو بجملة واحدة. '
                  'كل حاجة بتتحل على الجهاز من غير إنترنت.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.6,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
              if (quota != null)
                ListTile(
                  key: const Key('ora-ingest-b-quota'),
                  leading: const Icon(AppIcons.headset, size: 20),
                  title: Text(
                    quota.arabicSummary,
                    style: const TextStyle(fontSize: 13),
                  ),
                  subtitle: Text(
                    quota.exhausted ? 'الحصة خلصت، والكتابة شغالة زي ما هي.' : 'الحصة بتتحسب على الجهاز، والشهر الجديد بيبدأ من صفر.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                ),
            ]),
            if (_notice != null) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                key: const Key('ora-ingest-b-notice'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _notice!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _card(<Widget>[
              ListTile(
                key: const Key('ora-ingest-b-voice'),
                leading: const Icon(AppIcons.headset, color: Color(0xFF10B981)),
                title: const Text('سجّل بصوتك'),
                subtitle: const Text('قول المصروف، وأنا أسمعه على الجهاز'),
                trailing: const Icon(AppIcons.caretLeft),
                onTap: _busy ? null : _recordByVoice,
              ),
              ListTile(
                key: const Key('ora-ingest-b-invoice'),
                leading: const Icon(AppIcons.receipt, color: Color(0xFF3B82F6)),
                title: const Text('صوّر فاتورة'),
                subtitle: const Text(
                  'اختار صورة الفاتورة، وأنا أقرا الإجمالي والمتجر',
                ),
                trailing: const Icon(AppIcons.caretLeft),
                onTap: _busy ? null : _recordByInvoice,
              ),
              ListTile(
                key: const Key('ora-ingest-b-sentence'),
                leading: const Icon(
                  AppIcons.chatCircleText,
                  color: Color(0xFFF97316),
                ),
                title: const Text('جملة واحدة'),
                subtitle: const Text('اكتب «صرفت 50 على القهوة» وأنا أفهمها'),
                trailing: const Icon(AppIcons.caretLeft),
                onTap: _busy ? null : _recordBySentence,
              ),
            ]),
            const SizedBox(height: 12),
            _card(<Widget>[
              ListTile(
                key: const Key('ora-ingest-b-review'),
                leading: const Icon(AppIcons.listChecks),
                title: const Text('مدخلات مستنية مراجعة'),
                subtitle: Text(
                  _pending == 0
                      ? 'مفيش مدخل مستني مراجعة.'
                      : '$_pending مستني مراجعة',
                ),
                trailing: const Icon(AppIcons.caretLeft),
                onTap: _openReview,
              ),
            ]),
          ],
        ),
      ),
    );
  }

  /// Material مش Container: الـListTile بيرسم خلفيته وموجة الضغط على أقرب
  /// Material فوقه، فحاوية بلون بتخفي اللمسة (ونفس الدرس مكتوب في
  /// `settings_page.dart`).
  Widget _card(List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );
}

/// كتابة جملة واحدة. بترجع النص للمستخدم، والتحليل بيحصل بره.
class _SentenceSheet extends StatefulWidget {
  const _SentenceSheet();

  @override
  State<_SentenceSheet> createState() => _SentenceSheetState();
}

class _SentenceSheetState extends State<_SentenceSheet> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'اكتب المصروف في جملة واحدة',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('ora-ingest-b-sentence-field'),
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  hintText: 'صرفت ٥٠ على القهوة امبارح',
                ),
                onSubmitted: (String value) => Navigator.of(context).pop(value),
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('ora-ingest-b-sentence-read'),
                onPressed: () => Navigator.of(context).pop(_controller.text),
                child: const Text('اقرا الجملة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شاشة المراجعة نفسها اللي التطبيق بيفتحها من الإعدادات: نفس القايمة، نفس
/// الأزرار، ونفس دالة التسجيل. المسار ده بيعيد استخدام الشاشة بدل ما يعمل
/// واحدة تانية بتعمل نفس الحاجة.
Widget _defaultReviewPage(BuildContext context) {
  final DatabaseService db = DatabaseService.instance;
  return ReviewQueuePage(
    load: db.pendingReviewMessages,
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
    // مطابقة الحساب من نص رسالة بنك مش موجودة هنا: المدخل جه من صوت أو صورة
    // أو جملة كتبها المستخدم، فمفيش مُرسل يتطابق معاه. المستخدم بيختار
    // الحساب بنفسه من المنتقي، وده أوضح من تخمين.
    matchAccounts: (String sender, String body) async =>
        <Map<String, dynamic>>[],
  );
}
