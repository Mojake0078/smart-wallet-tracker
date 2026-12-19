/// مسودة مدخل: اللي اتفهم من صوت أو صورة فاتورة أو جملة، قبل ما يبقى معاملة.
///
/// المسودة مش معاملة. مفيش حاجة بتتحفظ كحقيقة من غير ما المستخدم يشوفها
/// ويأكدها، والمسودة اللي مش مكتملة بتروح قايمة المراجعة وهي `pending` —
/// نفس القايمة اللي التطبيق بيراجع فيها رسايل البنك اللي محلّله ما قدرش
/// يقراها، ونفس مسار التسجيل اللي بيحرّك الرصيد.
library;

/// من فين المدخل جه. الاسم الداخلي بالإنجليزي بيتكتب في السجل بس،
/// والعنوان العربي هو اللي بيظهر للمستخدم.
enum IngestSource { voice, invoice, sentence }

extension IngestSourceLabel on IngestSource {
  /// العنوان اللي المستخدم بيشوفه. عربي دايماً.
  String get arabicLabel => switch (this) {
        IngestSource.voice => 'تسجيل صوتي',
        IngestSource.invoice => 'صورة فاتورة',
        IngestSource.sentence => 'جملة مكتوبة',
      };
}

/// أقل ثقة نقبلها عشان زرار «سجّل المعاملة» يتفتح.
///
/// أقل من كده المدخل بيفضل في قايمة المراجعة لحد ما المستخدم يراجعه: التخمين
/// اللي بيتحفظ كحقيقة أسوأ من صف مستني مراجعة.
const double kReadyConfidence = 0.75;

/// مدخل واحد بعد التحليل، وكل خانة فيه ممكن تكون فاضية.
///
/// الفاضي مش عيب: الجملة اللي ما قالش فيها المتجر بتسيب خانة المتجر فاضية
/// بدل ما تخترع اسم، والقيمة الناقصة هي اللي بتبعت الصف للمراجعة.
class IngestDraft {
  const IngestDraft({
    required this.source,
    required this.rawText,
    this.amount,
    this.title,
    this.categoryId,
    this.date,
    this.type = 'debit',
    this.confidence = 0,
    this.problems = const <String>[],
  });

  final IngestSource source;

  /// النص اللي اتقرا زي ما هو: الجملة اللي اتقالت، أو نص الفاتورة.
  final String rawText;

  final double? amount;
  final String? title;

  /// معرّف التصنيف من `categories.dart`، مش اسمه المعروض.
  final String? categoryId;
  final DateTime? date;

  /// `debit` مصروف أو `credit` دخل. الافتراضي مصروف زي باقي التطبيق.
  final String type;

  /// من 0 لـ1: قد إيه التحليل واثق في اللي طلعه.
  final double confidence;

  /// اللي ناقص، بلغة المستخدم، عشان يعرف يراجع إيه.
  final List<String> problems;

  /// هل المدخل كامل للأمان؟ المبلغ والمتجر لازم يكونوا موجودين، والثقة فوق
  /// الحد. التصنيف مش شرط: للمستخدم يغيّره في النموذج.
  bool get ready {
    final double? value = amount;
    final String name = (title ?? '').trim();
    return value != null &&
        value > 0 &&
        name.isNotEmpty &&
        confidence >= kReadyConfidence &&
        problems.isEmpty;
  }

  IngestDraft copyWith({
    double? amount,
    String? title,
    String? categoryId,
    DateTime? date,
    String? type,
  }) {
    return IngestDraft(
      source: source,
      rawText: rawText,
      amount: amount ?? this.amount,
      title: title ?? this.title,
      categoryId: categoryId ?? this.categoryId,
      date: date ?? this.date,
      type: type ?? this.type,
      confidence: confidence,
      problems: problems,
    );
  }
}
