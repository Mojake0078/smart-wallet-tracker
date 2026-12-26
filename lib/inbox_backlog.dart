// مين بيتستورد لوحده ومين مستني المستخدم يطلبه.
//
// قبل كده كل فتح للتطبيق كان بياخد آخر 200 رسالة من صندوق النظام ويستوردهم،
// فاللي يمسح بياناته يلاقي معاملاته القديمة رجعت لوحدها. دلوقتي الفتح محدود
// بالرسايل اللي وصلت بعد آخر استيراد، والأرشيف كله ورا زر واحد:
// «استيراد من الرسايل القديمة».
//
// المنطق هنا بره main.dart عشان الاختبار يشغّله بمصدر رسائل مزيّف ومن غير
// جهاز: القرار (جديدة ولا قديمة) والحساب (كام اتسجل) هو اللي بيتحاسب، مش
// الـwidget.
import 'sms_inbox.dart';
import 'arabic_plural.dart';

/// عدد الرسايل اللي الفتح العادي بيبص عليها. الفتح بيتشغّل كل مرة، فحدوده
/// صغيرة ومحدودة؛ أي أرشيف أقدم من كده مكانه الزر.
const int kStartupInboxScanLimit = 200;

/// عدد الرسايل اللي زر الاستيراد القديم بيقراها. ده الأرشيف كله تقريباً.
const int kBacklogInboxScanLimit = 5000;

/// رسالة واحدة كما بيقراها صندوق الرسائل في النظام.
class InboxMessage {
  const InboxMessage({
    required this.sender,
    required this.body,
    this.receivedAt,
  });

  final String sender;
  final String body;

  /// وقت وصول الرسالة عند النظام. null معناها رسالة ملهاش تاريخ معروف،
  /// ودي بتتعامل كقديمة: مش بتستورد لوحدها.
  final DateTime? receivedAt;
}

/// الجزء اللي الاستيراد محتاجه من قاعدة البيانات.
abstract class InboxImportStore {
  Future<InboxImportOutcome> importSms(
    String sender,
    String body, {
    DateTime? receivedAt,
    bool? isHistoricalImport,
  });

  /// آخر مرة التطبيق استورد فيها من الصندوق. null يعني أول تشغيل على
  /// التثبيت ده (أو بعد مسح البيانات).
  Future<DateTime?> lastInboxImportAt();

  Future<void> setLastInboxImportAt(DateTime value);
}

/// صندوق الرسائل في النظام. بيتحقن عشان الاختبار يشتغل من غير جهاز.
abstract class InboxMessageSource {
  Future<List<InboxMessage>> recent({required int limit});
}

/// نتيجة محاولة استيراد واحدة، بالأرقام اللي المستخدم بيشوفها.
class InboxImportSummary {
  const InboxImportSummary({
    this.scanned = 0,
    this.saved = 0,
    this.duplicates = 0,
    this.notBank = 0,
    this.skippedOld = 0,
    this.firstRun = false,
  });

  /// كام رسالة اتقرأت من الصندوق.
  final int scanned;

  /// كام معاملة جديدة اتسجلت.
  final int saved;

  /// كام رسالة كانت متسجلة قبل كده.
  final int duplicates;

  /// كام رسالة مش رسالة بنكية (OTP، مرفوضة، أو نص مش مفهوم).
  final int notBank;

  /// كام رسالة أقدم من آخر استيراد، فاتسابت للأرشيف.
  final int skippedOld;

  /// أول فتح على تثبيت جديد (مفيش علامة). الأرضية وقت التثبيت، فالرسايل اللي
  /// بعده بتستورد واللي قبله لأ.
  final bool firstRun;

  @override
  String toString() =>
      'InboxImportSummary(scanned: $scanned, saved: $saved, '
      'duplicates: $duplicates, notBank: $notBank, skippedOld: $skippedOld, '
      'firstRun: $firstRun)';
}

class InboxBacklogImporter {
  InboxBacklogImporter({
    required this.store,
    required this.source,
    this.firstInstallTime,
  });

  final InboxImportStore store;
  final InboxMessageSource source;

  /// وقت أول تثبيت التطبيق على الجهاز (من PackageManager). بيتسأل مرة واحدة
  /// عند أول فتح بس. null معناها إن النظام ماعرفش يدّيه، ووقتها الفتح الأول
  /// بيسيب الصندوق كله أرشيف بدل ما يخمّن.
  final Future<DateTime?> Function()? firstInstallTime;

  /// الفتح العادي: الرسايل اللي وصلت بعد آخر استيراد بس.
  ///
  /// مفيش علامة معناها أول فتح على تثبيت جديد، والأرضية وقت التثبيت نفسه:
  /// رسالة وصلت بين التثبيت وأول فتح جديدة ومابتضيعش، وكل اللي قبل التثبيت
  /// أرشيف. لو النظام ماعطاش وقت التثبيت، الأرضية بتتحط على دلوقتي والصندوق
  /// كله يفضل أرشيف — أسلم من إننا نخمّن ونرجّع أرشيف المستخدم.
  ///
  /// المسح من جوه التطبيق مسار تاني: بيسيب علامة على وقت المسح (مش بيمسحها)،
  /// فالرسايل اللي قبل المسح ماترجعش، واللي بعده بتتسجل عادي.
  Future<InboxImportSummary> importNewSinceLastRun({DateTime? now}) async {
    final DateTime startedAt = now ?? DateTime.now();
    DateTime? since = await store.lastInboxImportAt();
    bool firstRun = false;
    if (since == null) {
      firstRun = true;
      since = await firstInstallTime?.call() ?? startedAt;
      // الأرضية بتتحفظ قبل الفحص: لو التطبيق اتقفل في نصه، الفتح اللي بعده
      // مايعاملش الصندوق القديم كأنه جديد.
      await store.setLastInboxImportAt(since);
    }

    final List<InboxMessage> messages = await source.recent(
      limit: kStartupInboxScanLimit,
    );
    int saved = 0;
    int duplicates = 0;
    int notBank = 0;
    int skippedOld = 0;
    for (final InboxMessage message in messages) {
      final DateTime? arrivedAt = message.receivedAt;
      if (arrivedAt == null || !arrivedAt.isAfter(since)) {
        skippedOld++;
        continue;
      }
      final InboxImportOutcome outcome = await store.importSms(
        message.sender,
        message.body,
        receivedAt: arrivedAt,
        // مش استيراد تاريخي: الرسالة دي وصلت بعد آخر استيراد، وأثرها في الرصيد
        // مااتحسبش ولا مرة. لو اتسابت على إنها تاريخية، المعاملة بتتسجل على
        // الحساب ورصيده ما بيتحرّكش — وده بالظبط اللي المستخدم بيشوفه: الرسالة
        // في القائمة والحساب زي ما هو. زر الأرشيف لوحده هو اللي بيسيب الرصيد.
        isHistoricalImport: false,
      );
      switch (outcome) {
        case InboxImportOutcome.saved:
          saved++;
        case InboxImportOutcome.duplicate:
          duplicates++;
        case InboxImportOutcome.rejected:
          notBank++;
      }
    }
    // العلامة بتتقدّم لوقت بداية الفحص مش لنهايته: رسالة توصل أثناء الفحص
    // تفضل "جديدة" في الفتح اللي بعده بدل ما تضيع بين الاتنين.
    await store.setLastInboxImportAt(startedAt);
    return InboxImportSummary(
      scanned: messages.length,
      saved: saved,
      duplicates: duplicates,
      notBank: notBank,
      skippedOld: skippedOld,
      firstRun: firstRun,
    );
  }

  /// زر «استيراد من الرسايل القديمة»: الصندوق كله، مهما كان قديم.
  ///
  /// مابيغيّرش علامة آخر استيراد: العلامة ملك الفتح العادي، والاستيراد
  /// اليدوي مش عايز يخلي رسالة وصلت في نصه تتخطى بعدين.
  Future<InboxImportSummary> importBacklog() async {
    final List<InboxMessage> messages = await source.recent(
      limit: kBacklogInboxScanLimit,
    );
    int saved = 0;
    int duplicates = 0;
    int notBank = 0;
    for (final InboxMessage message in messages) {
      final InboxImportOutcome outcome = await store.importSms(
        message.sender,
        message.body,
        receivedAt: message.receivedAt,
        isHistoricalImport: true,
      );
      switch (outcome) {
        case InboxImportOutcome.saved:
          saved++;
        case InboxImportOutcome.duplicate:
          duplicates++;
        case InboxImportOutcome.rejected:
          notBank++;
      }
    }
    return InboxImportSummary(
      scanned: messages.length,
      saved: saved,
      duplicates: duplicates,
      notBank: notBank,
    );
  }
}

/// النص اللي بيقول للمستخدم إيه اللي حصل بالظبط، بأرقام حقيقية.
String oldSmsImportMessage(InboxImportSummary summary) {
  if (summary.scanned == 0) {
    return 'مفيش رسائل في صندوق الرسائل.';
  }
  if (summary.saved == 0) {
    if (summary.duplicates > 0) {
      return 'مفيش جديد: ${summary.duplicates} رسالة من صندوق الرسائل '
          'متسجلة قبل كده.';
    }
    return 'مفيش رسائل بنكية جديدة في صندوق الرسائل.';
  }
  final String duplicates = summary.duplicates > 0
      ? ' (${summary.duplicates} كانت متسجلة قبل كده)'
      : '';
  return 'تم استيراد ${arabicTransactionsCount(summary.saved)} جديدة من الرسائل القديمة'
      '$duplicates.';
}
