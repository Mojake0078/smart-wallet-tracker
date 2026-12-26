// إشعارات تطبيقات البنوك: أنهي حزمة إشعارها بيتقري، وبنكها مين.
//
// القايمة مكتوبة بإيد وسطر لكل تطبيق — مش «أي حزمة». التطبيق بيقرا **نص**
// الإشعار، فلو قبلنا أي حزمة يبقى بيقرا إشعارات كل تطبيق على الموبايل، وده
// مش قراءة إشعارات بنك، ده مفتوح على الجهاز كله. الحزمة اللي مش هنا نصّها
// مايتقريش خالص.
//
// ونفس المنطق على التطبيقات نفسها: تطبيق الشركة اللي فيه محفظة (فودافون،
// اتصالات، أورنج) بيبعت فواتير وعروض كمان، فمابيدخلش. اللي بيدخل تطبيق بنك
// أو تطبيق محفظة لوحده، عشان اللي بيتقري يبقى إشعار معاملة مش أي رقم.
//
// إضافة بنك جديد = سطر واحد هنا، وبس: مسار الإشعار بيقرا من الخريطة دي، مفيش
// قايمة تانية في مكان تاني.
//
// المصدر: صفحة كل تطبيق على Google Play (اسم التطبيق والمطوّر، `hl=en&gl=EG`)،
// مقروءة في 17 ديسمبر 2026. الجدول كامل بالروابط والبنوك اللي ملهاش تطبيق
// مؤكد في `docs/NOTIFICATION-BANK-APPS.md`، ومعاه الحزم اللي هويتها هشّة
// ومحتاجة مراجعة كل إصدار.
import 'bank_directory.dart';

/// تطبيق واحد بيعمل إشعار معاملة، والبنك اللي الإشعار بيتحسب عليه.
class BankNotificationSource {
  const BankNotificationSource({
    required this.bankNumber,
    required this.appName,
  });

  /// رقم البنك في سجل البنك المركزي (`kEgyptDirectory`). الرقم هو الهوية،
  /// مش الاسم: الاسم اللي بيتعرض بيتغيّر، والرقم بيفضل.
  final int bankNumber;

  /// اسم التطبيق على المتجر وقت التوثيق — للتوثيق ومراجعة القايمة، مش للعرض.
  final String appName;
}

/// الحزمة ← البنك. مفتاح مكرر هنا غلطة وقت الترجمة (خريطة ثابتة)، مش صف
/// بيتغطى على اللي قبله.
const Map<String, BankNotificationSource>
kBankNotificationSources = <String, BankNotificationSource>{
  // البنوك على سجل البنك المركزي، بالترتيب.
  'com.BanqueMisr.MobileBanking': BankNotificationSource(
    bankNumber: 1,
    appName: 'BM Online',
  ),
  'com.ofss.obdx.and.nbe.com.eg': BankNotificationSource(
    bankNumber: 2,
    appName: 'NBE Mobile',
  ),
  'com.pcnc.ealb.mobilebanking': BankNotificationSource(
    bankNumber: 3,
    appName: 'EALB PAL',
  ),
  'paymob.abe.wallet': BankNotificationSource(
    bankNumber: 4,
    appName: 'Agri-Wallet',
  ),
  'com.icsfs.mobile.idb': BankNotificationSource(
    bankNumber: 5,
    appName: 'IDB Egypt Mobile Banking',
  ),
  'com.bdc.eg.mobile': BankNotificationSource(
    bankNumber: 6,
    appName: 'BDC Digital Banking',
  ),
  'eg.intercom.banknet.tub': BankNotificationSource(
    bankNumber: 7,
    appName: 'UB Mobile Banking',
  ),
  'hr.asseco.android.intesa.isbd.mbanking.alex': BankNotificationSource(
    bankNumber: 8,
    appName: 'ALEXBANK Mobile Banking',
  ),
  'com.midbank.internetbanking': BankNotificationSource(
    bankNumber: 9,
    appName: 'MIDBANK Mobile Banking',
  ),
  'com.cibeg.ddc1.digitalbanking.live': BankNotificationSource(
    bankNumber: 10,
    appName: 'CIB Mobile Banking App',
  ),
  'adria.com.awb.egypt.entreprises': BankNotificationSource(
    bankNumber: 11,
    appName: 'Attijari Mobile Egypt',
  ),
  'com.mbanking.saib': BankNotificationSource(
    bankNumber: 12,
    appName: 'saib Mobile Banking',
  ),
  'com.CA.Push': BankNotificationSource(
    bankNumber: 13,
    appName: 'banki Mobile',
  ),
  'enbd.mobilebanking.egyptmobile': BankNotificationSource(
    bankNumber: 14,
    appName: 'Emirates NBD Egypt',
  ),
  'com.SCP.Not': BankNotificationSource(bankNumber: 15, appName: 'SCB Mobile'),
  'eg.com.qnb.eazymobile': BankNotificationSource(
    bankNumber: 16,
    appName: 'QNB Egypt Mobile Banking',
  ),
  'com.aiBank.RetailMobile': BankNotificationSource(
    bankNumber: 17,
    appName: 'Bank NXT Mobile',
  ),
  'com.live.abke.direct': BankNotificationSource(
    bankNumber: 18,
    appName: 'ABK-Egypt',
  ),
  'com.bankaudi.eg': BankNotificationSource(
    bankNumber: 19,
    appName: 'FABMISR Mobile',
  ),
  'com.aub.mobilebanking.phone.eg': BankNotificationSource(
    bankNumber: 20,
    appName: 'KFH Egypt Mobile Banking',
  ),
  'com.fibe.mobile': BankNotificationSource(
    bankNumber: 21,
    appName: 'FIBE ONLINE',
  ),
  'com.hdb.mobilebanking': BankNotificationSource(
    bankNumber: 22,
    appName: 'HDB Mobile Banking',
  ),
  'com.albarakaeg.retNew': BankNotificationSource(
    bankNumber: 23,
    appName: 'alBaraka Bank Egypt Mobile',
  ),
  'com.nbk.mobilegateway.egy': BankNotificationSource(
    bankNumber: 24,
    appName: 'NBK Egypt Mobile Banking',
  ),
  'com.ADIBEgyptPhone': BankNotificationSource(
    bankNumber: 25,
    appName: 'ADIB Egypt Mobile Banking',
  ),
  'com.adcb.mobileapp': BankNotificationSource(
    bankNumber: 26,
    appName: 'ADCB-Egypt Mobile',
  ),
  'com.egbank.mobile.banking': BankNotificationSource(
    bankNumber: 27,
    appName: 'EGBANK Mobile Banking',
  ),
  'com.aaib': BankNotificationSource(bankNumber: 28, appName: 'AAIB Mobile'),
  'com.htsu.hsbcpersonalbanking': BankNotificationSource(
    bankNumber: 29,
    appName: 'HSBC EG',
  ),
  'com.bankabc.egyapp': BankNotificationSource(
    bankNumber: 30,
    appName: 'ABC Egypt Mobile Banking',
  ),
  'com.ebe.mobilebanking': BankNotificationSource(
    bankNumber: 31,
    appName: 'EBank Mobile Banking',
  ),
  'eg.com.aib.mobilebanking': BankNotificationSource(
    bankNumber: 32,
    appName: 'AIB Mobile App',
  ),
  'com.vipera.ts.starter.MashreqEG': BankNotificationSource(
    bankNumber: 35,
    appName: 'Mashreq Egypt',
  ),
  // المحافظ اللي ليها تطبيق **لوحدها**: أرقامها فوق سجل البنك المركزي (101+).
  // فودافون كاش وأورنج كاش واتصالات كاش مش هنا: محفظتهم جوه تطبيق الشركة
  // اللي بيبعت فواتير وعروض وإعلانات كمان، مش تطبيق محفظة. قراءة إشعاراته
  // مش قراءة إشعارات بنك، وأي رقم في إعلان ممكن يتقري كمعاملة.
  'com.TE.WEWallet': BankNotificationSource(
    bankNumber: 104,
    appName: 'WE Pay EG',
  ),
  'com.emeint.android.mwallet': BankNotificationSource(
    bankNumber: 107,
    appName: 'NBE-PhoneCash',
  ),
};

/// حزم بتتقرا، بس الحزمة مابتقولش بنك — النص هو اللي بيقول.
///
/// إنستاباي شبكة مدفوعات بين البنوك: إشعاره بيقول المُرسل والمستقبل، والحزمة
/// نفسها مابتقولش بنك. نسبة إشعار لبنك من دليل البنوك هنا تخمين، والتخمين
/// ممكن يربط تحويل ببنك غلط — فالمُرسل بيفضل زي ما العنوان بيقوله.
const Set<String> kUnattributedNotificationPackages = <String>{
  'com.egyptianbanks.instapay',
};

/// تطبيقات الرسايل: إشعارها نسخة تانية من الرسالة نفسها اللي التطبيق بيقراها
/// من صندوق النظام. مش بنوك، ومش في الخريطة فوق.
const List<String> kMessageNotificationPackages = <String>[
  'com.google.android.apps.messaging',
  'com.samsung.android.messaging',
  'com.android.mms',
];

/// البنك اللي الحزمة دي بتاعته، أو null لو الحزمة مش في القايمة.
BankNotificationSource? bankNotificationSource(String packageName) =>
    kBankNotificationSources[packageName];

bool isMessageNotificationPackage(String packageName) =>
    kMessageNotificationPackages.contains(packageName);

/// حزمة بتتقرا من غير ما ننسبها لبنك من الحزمة نفسها.
bool isUnattributedNotificationPackage(String packageName) =>
    kUnattributedNotificationPackages.contains(packageName);

/// اسم المُرسل اللي التحليل بيعرف منه البنك.
///
/// عنوان الإشعار من تطبيق بنك ساعات بيكون اسم البنك، وساعات جملة زي «تنبيه»
/// أو «معاملة جديدة» — والجملة دي مش هوية. لو العنوان بيعرّف بنك بنسيبه زي ما
/// هو (التطبيق صاحب الحزمة هو اللي بيتكلم، فمش بنغيّر كلامه)، ولو مابيعرّفش
/// بنك بنستخدم كود البنك من السجل: الحزمة نفسها بتقول البنك.
String notificationSenderName(BankNotificationSource source, String? title) {
  final String heading = (title ?? '').trim();
  if (heading.isNotEmpty && bankEntryFor(heading) != null) return heading;
  final BankEntry? bank = bankEntryByNumber(source.bankNumber);
  if (bank == null) return heading;
  return _senderCodeFor(bank);
}

/// أقصر كود للبنك بيرجع لنفس البنك لما التحليل يقراه.
///
/// المونوجرام مش دايمًا كود: المصرف المتحد مونوجرامه «UB» والسجل مافيهوش الكود
/// ده، فلو استخدمناه المُرسل مايتعرّفش على بنكه. بنجرّب أكواد السجل وناخد أقصر
/// واحد بيرجع لنفس الرقم — «CIB» و«NBE» و«ABK» بتفضل قصيرة، والبنك اللي
/// ملهوش كود قصير بياخد اسمه الكامل زي ما هو في السجل.
String _senderCodeFor(BankEntry bank) {
  String best = '';
  for (final String code in bank.codes) {
    if (bankEntryFor(code)?.number != bank.number) continue;
    if (best.isEmpty || code.length < best.length) best = code;
  }
  return best.isEmpty ? bank.codes.first : best;
}
