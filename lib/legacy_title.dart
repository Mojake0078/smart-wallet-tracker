// بصمة القاعدة القديمة لاسم التاجر — مجمّدة، ومش بتتعدّل.
//
// Museum piece: this file is a copy of the rule that wrote the titles already on
// his phone. Never modernise it, never "clean it up", never make it share code
// with the current parser. Its only job is to answer one question exactly: would
// the old rule have written this string from this message? If someone improves
// it, the comparison starts lying in the direction that overwrites a person's
// words.
//
// الترحيل بيغيّر عنوان صف قديم بس لما العنوان اللي محفوظ يكون بالظبط اللي
// القاعدة القديمة كانت هتكتبه لنفس نص الرسالة. لو مختلف، يبقى واحد كتبه بإيده،
// ويفضل زي ما هو. عشان المقارنة دي تبقى دليل، الكود اللي بيحسب العنوان القديم
// لازم يفضل نسخة حرفية من اللي كان شغال، مش نسخة منظّفة منه. أي تعديل هنا
// بيوسّع أو بيضيّق المقارنة، وعشان كده `test/label_backfill_test.dart` بيثبّت
// المخرجات القديمة المعروفة في الريبو.
//
// القاعدة القديمة كانت: اسم المرسل هو الاسم الافتراضي، وبعدين إيميل أو اسم
// تاجر من نص الرسالة، وبعدين رقم موبايل، وبعد كده بنشيل أي جملة رصيد لازقة في
// الاسم. المرسل بيتخزن في قاعدة البيانات بحروف صغيرة، فالمقارنة في الترحيل
// بتتجاهل حالة الحروف.
import 'package:flutter/foundation.dart';

@immutable
class LegacyTitle {
  const LegacyTitle({required this.title, required this.namedParty});

  /// العنوان اللي القاعدة القديمة كانت بتكتبه.
  final String title;

  /// الاسم اللي نص الرسالة نفسه سمّاه، أو null لما ما كانش فيه اسم.
  /// الترحيل بيستخدمه عشان يحسب العنوان الجديد من نفس النص.
  final String? namedParty;
}

final RegExp _ipaPattern = RegExp(r'([a-zA-Z0-9._-]+@[a-zA-Z0-9]+)');
final RegExp _phonePattern = RegExp(r'(01[0125]\d{8})');
final RegExp _merchantPattern = RegExp(
  r'(?:لدى|عند|للشراء من|سداد فاتورة|إلى المستفيد|من التاجر|محفظة|من|إلى|على|at|from|to|by|\bin|with|merchant\s*:|التاجر\s*:|من متجر|في)\s+(?!حسابك|حسابكم|بطاقتك|بطاقتكم|بطاقة|شبكة|رقم)(?=[^\s]*[A-Za-z\u0600-\u06FF])([A-Za-z0-9\u0600-\u06FF\s._-]+?)(?=\s+بتاريخ|\s+عبر|\s+بمبلغ|\s+باستخدام|\s+برقم|\s+رقم|\s+في\s|\s+يوم|\s+الساعة|\s+on|\s+via|\s+for|\.\s|\s*\(|$)',
  caseSensitive: false,
);
final RegExp _balanceTail = RegExp(
  r'\s*(?:رصيدك|رصيد|الرصيد|المتاح|Available|Avl|Balance|Limit).*$',
  caseSensitive: false,
);

/// العنوان القديم لنص رسالة ومرسل، أو null لما يكون المرسل مش محفوظ.
///
/// المرسل مش محفوظ في الصفوف اللي اتكتبت قبل الإصدار التاني من قاعدة البيانات،
/// والقاعدة القديمة كانت بتستخدمه كاسم افتراضي. من غير المرسل مفيش طريقة نعرف
/// بيها العنوان القديم، فبنرجع null والصف بيفضل زي ما هو بدل ما نخمّن.
LegacyTitle? legacyTitleFor(String rawSms, String? sender) {
  final String senderKey = (sender ?? '').trim();
  if (senderKey.isEmpty) return null;

  String merchant = senderKey;
  String? namedParty;
  final RegExpMatch? ipa = _ipaPattern.firstMatch(rawSms);
  final RegExpMatch? merchantMatch = _merchantPattern.firstMatch(rawSms);
  final RegExpMatch? phone = _phonePattern.firstMatch(rawSms);
  if (ipa != null) {
    namedParty = ipa.group(1)!;
  } else if (merchantMatch != null &&
      merchantMatch.group(1)!.trim().length > 1) {
    namedParty = merchantMatch
        .group(1)!
        .trim()
        .replaceAll(RegExp(r'[.,،؛]+$'), '');
  } else if (phone != null) {
    // الرقم مش اسم: القاعدة القديمة كانت بتحطه كعنوان، بس العنوان الجديد بيقول
    // «إيداع من الرقم» أو «تحويل إلى الرقم» بنفسه. فبنرجّع الاسم null هنا عشان
    // الترحيل ما يعدّهوش اسم تاجر.
    merchant = phone.group(1)!;
    return LegacyTitle(title: merchant, namedParty: null);
  }
  merchant = namedParty ?? merchant;
  merchant = merchant
      .replaceAll(_balanceTail, '')
      .replaceAll(RegExp(r'[.,،؛:\s]+$'), '')
      .trim();
  return LegacyTitle(title: merchant, namedParty: namedParty);
}
