// قواعد التصنيف اللي التطبيق بيتعلمها من تعديلات المستخدم.
//
// الفكرة: لو المستخدم غيّر تصنيف معاملة من متجر معيّن، التصنيف ده بيتحفظ
// كقاعدة على مفتاح المتجر (`merchantKey`)، والرسايل الجديدة من نفس المتجر
// بتتسجل بالتصنيف ده من أول لحظة.
//
// شرطين اتحددوا عشان الحاجة دي ما تبقاش صندوق أسود:
//  - القاعدة ما بتغيّرش صف قديم خالص: المعاملات اللي اتسجلت قبل القاعدة
//    بتفضل بتصنيفها، لأن تعديل التاريخ من غير ما يطلبه حاجة مفاجئة.
//  - كل صف اتسجل بقاعدة بيحمل مفتاحها في `category_rule`، فالورقة بتقدر
//    تقول «التصنيف ده جاي من قاعدة» وتمسحها، والإعدادات فيها قايمة القواعد
//    كلها بزرار مسح لكل واحدة.
import 'merchant_alias.dart';
import 'operation_label.dart';

/// قاعدة واحدة كما هي محفوظة.
class MerchantRule {
  const MerchantRule({
    required this.id,
    required this.key,
    required this.category,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;

  /// مفتاح المتجر بعد التنضيف (`merchantKey`)، وهو اللي بيتخزن على الصف.
  final String key;

  /// معرّف التصنيف اللي المستخدم اختاره.
  final String category;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  static MerchantRule fromRow(Map<String, Object?> row) => MerchantRule(
        id: row['id'] as int,
        key: (row['merchant_key'] ?? '').toString(),
        category: (row['category'] ?? '').toString(),
        createdAt: DateTime.tryParse((row['created_at'] ?? '').toString()),
        updatedAt: DateTime.tryParse((row['updated_at'] ?? '').toString()),
      );
}

/// المفتاح اللي القاعدة بتتخزن عليه، أو null لو الاسم مش صالح.
///
/// بيستخدم نفس `merchantKey` اللي التحليلات بتجمّع بيه، فالاسم اللي بيتجمّع
/// في التحليلات هو نفسه اللي القاعدة بتشتغل عليه.
///
/// اسم نوع العملية («خصم من الحساب»، «إيداع»، «سحب ATM») مش اسم متجر: القاعدة
/// عليه بتمسك كل رسالة بالعنوان ده من أي بنك، مش رسايل متجر واحد. علّمنا قاعدة
/// من صف CIB «خصم من الحساب» فنزلت على رسالة NBE بنص مختلف، فبقى مفيش مفتاح
/// لنوع العملية: مفيش تعلّم منه، ومفيش قاعدة قديمة عليه بتتطبّق.
String? ruleKeyFor(String? merchant) {
  if (merchant == null) return null;
  if (isOperationTitle(merchant)) return null;
  final String key = merchantKey(merchant);
  return key.isEmpty ? null : key;
}
