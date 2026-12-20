// أسئلة المساعد: القايمة المكتوبة اللي بيفهمها، وصياغتها اللي بتظهر للمستخدم.
//
// القايمة دي هي كل اللي المساعد بيعرفه. مفيش نموذج لغوي ومفيش إنترنت: السؤال
// اللي بره القايمة بيرجع «مش بفهم السؤال ده» مع أقرب سؤالين، مش تخمين نية.
//
// كل سؤال ليه صياغة واحدة بتظهر في الشرائح اللي فوق الشات، ومجموعة كلمات
// بيعرف بيها السؤال لما يتكتب بالإيد. الصياغة والكلمات الاتنين بيتنضّفوا بنفس
// دالة التطبيع قبل المقارنة، فالهمزة والتاء المربوطة والأرقام الهندية ما
// بيفرقوش.
library;

import '../../digits.dart';

/// الأسئلة اللي المساعد بيفهمها. المعرّف داخلي بس ومابيظهرش على أي شاشة.
enum AssistantQuestionId {
  spentToday,
  spentThisMonth,
  leftToSpend,
  biggestCategory,
  dueBeforePayday,
  spentAtMerchant,
  categoryVsLastMonth,
}

/// سؤال واحد في القايمة.
class AssistantQuestion {
  const AssistantQuestion({
    required this.id,
    required this.chip,
    required this.keywords,
    this.needsSlot = false,
  });

  final AssistantQuestionId id;

  /// الصياغة اللي المستخدم بيشوفها، في الشريحة وفي عنوان الجواب.
  final String chip;

  /// كلمات بتدل على السؤال. بتستخدم في ترتيب أقرب سؤالين لما السؤال يترفض.
  final List<String> keywords;

  /// السؤال محتاج اسم تاجر أو تصنيف قبل ما يتحسب، فالمساعد بيسأل عن الاسم
  /// بدل ما يخمّنه.
  final bool needsSlot;
}

/// القايمة بترتيب ظهور الشرائح، وهو نفسه ترتيب أقرب سؤالين عند الرفض.
const List<AssistantQuestion> kAssistantQuestions = <AssistantQuestion>[
  AssistantQuestion(
    id: AssistantQuestionId.spentToday,
    chip: 'صرفت كام النهاردة؟',
    keywords: <String>['النهاردة', 'اليوم', 'صرفت', 'كام'],
  ),
  AssistantQuestion(
    id: AssistantQuestionId.spentThisMonth,
    chip: 'صرفت كام الشهر ده؟',
    keywords: <String>['الشهر', 'ده', 'صرفت', 'كام'],
  ),
  AssistantQuestion(
    id: AssistantQuestionId.leftToSpend,
    chip: 'فاضل لي كام من الميزانية؟',
    keywords: <String>['فاضل', 'الباقي', 'ميزانية', 'ميزانيات', 'كام'],
  ),
  AssistantQuestion(
    id: AssistantQuestionId.biggestCategory,
    chip: 'إيه أكبر تصنيف صرفت فيه الشهر ده؟',
    keywords: <String>['أكبر', 'تصنيف', 'الشهر', 'صرفت'],
  ),
  AssistantQuestion(
    id: AssistantQuestionId.dueBeforePayday,
    chip: 'إيه المستحق قبل الراتب؟',
    keywords: <String>['المستحق', 'مستحق', 'الراتب', 'قسط', 'اشتراك'],
  ),
  AssistantQuestion(
    id: AssistantQuestionId.spentAtMerchant,
    chip: 'صرفت كام عند تاجر؟',
    keywords: <String>['تاجر', 'متجر', 'صرفت', 'كام', 'عند'],
    needsSlot: true,
  ),
  AssistantQuestion(
    id: AssistantQuestionId.categoryVsLastMonth,
    chip: 'قارن مع الشهر اللي فات',
    keywords: <String>['قارن', 'تصنيف', 'الشهر', 'فات', 'الماضي'],
    needsSlot: true,
  ),
];

/// السؤال من معرّفه. المعرّفات دي ثابتة، فالاستثناء هنا مستحيل يحصل.
AssistantQuestion questionById(AssistantQuestionId id) =>
    kAssistantQuestions.firstWhere(
      (AssistantQuestion question) => question.id == id,
    );

/// تطبيع نص عربي للمقارنة.
///
/// التشكيل والتطويل بيتشالوا، والهمزات والألف المقصورة والتاء المربوطة
/// بتتوحّد، والأرقام الهندية بتبقى 123، وكل علامة ترقيم بتبقى مسافة. النتيجة
/// إن «صرفتِ كام النهاردة؟» و«صرفت كام النهارده» نص واحد للمقارنة.
String normalizeArabic(String input) {
  var out = normalizeDigits(input.toLowerCase());
  out = out.replaceAll(RegExp('[\u064B-\u0652\u0670\u0640]'), '');
  out = out
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ٱ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  out = out.replaceAll(RegExp(r'[^\w\u0600-\u06FF]+'), ' ');
  return out.replaceAll(RegExp(r'\s+'), ' ').trim();
}
