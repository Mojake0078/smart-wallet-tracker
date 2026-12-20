import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'main.dart' show DatabaseService;
import 'sms_inbox.dart';

/// مدخل المحرّك اللي بيشتغل من غير واجهة لما رسالة تيجي والتطبيق مقفول.
///
/// المستقبل بيحط الرسالة في الطابور الدائم (files/sms_inbox.jsonl) وبيشغّل
/// المحرّك ده. الشغل هنا هو نفس الشغل اللي التطبيق بيعمله وقت الفتح:
/// `drainInbox` بتاخد الدفعة، تستورد كل رسالة بـ`importSms` (نفس المحلّل
/// ونفس قواعد التكرار)، وتأكّد الدفعة بعد ما تخلص. مفيش محلّل تاني ولا نسخة
/// تانية من القواعد.
///
/// `takeInbox` بتنقل الملف لـprocessing، فمستحيل التطبيق والمحرّك ياخدوا نفس
/// الدفعة مرتين.
@pragma('vm:entry-point')
Future<void> smsBackgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel('smart_wallet/sms_inbox');
  await drainInbox(
    take: () => channel.invokeMethod<String>('takeInbox'),
    acknowledge: () async =>
        await channel.invokeMethod<bool>('ackInbox') == true,
    importSms: (InboxSms message) => DatabaseService.instance.importSms(
      message.sender,
      message.body,
      receivedAt: DateTime.tryParse(message.receivedAt),
    ),
    quarantine: (List<InboxSms> rejected) =>
        DatabaseService.instance.quarantineRejectedMessages(rejected),
  );
}
