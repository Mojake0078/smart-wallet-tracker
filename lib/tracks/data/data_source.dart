/// مصدر بيانات مسار البيانات: الحركات والحسابات من قاعدة التطبيق.
///
/// الشاشات بتاخد دالة تحميل (`load`) في المُنشئ، فالشاشة في الاختبار بتاخد
/// بيانات جاهزة من غير قاعدة، وفي التطبيق بتاخد من `DatabaseService`.
library;

import '../../main.dart' show DatabaseService;

/// اللي الشاشات محتاجاه من قاعدة البيانات.
class OraData {
  const OraData({required this.transactions, required this.accounts});

  const OraData.empty()
      : transactions = const <Map<String, dynamic>>[],
        accounts = const <Map<String, dynamic>>[];

  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> accounts;
}

/// قراءة الحركات والحسابات من التطبيق.
///
/// **جوّه طابور الكتابة** (`serializedWrite`): التقرير بيقرا مجموعتين
/// (حركات + حسابات) وبيتبني عليهم رقم. قراءة بره الطابور وسط استيراد ١٢٠
/// رسالة بتشوف الحركات اللي وصلت لحد اللحظة والحسابات اللي قبلها، فالتقرير
/// بيطلع برقم مش بتاع أي حالة حقيقية — نفس اللي حصل في نسخة الاحتياطي
/// (صفّين من ١٢٠). الطابور بيخلي القراءة تستنى دفعة الكتابة تخلص.
Future<OraData> loadOraData({DatabaseService? db}) async {
  final DatabaseService service = db ?? DatabaseService.instance;
  return service.serializedWrite(() async {
    final List<Map<String, dynamic>> transactions =
        await service.getTransactions();
    final List<Map<String, dynamic>> accounts = await service.getAccounts();
    return OraData(transactions: transactions, accounts: accounts);
  });
}
