// إذن قراءة الرسايل: حالته، والقرار إن كان التطبيق يسأل دلوقتي ولا لأ.
//
// المشكلة اللي الملف ده بيحلها: التطبيق ماكانش بيطلب الإذن غير جوه «استيراد من
// الرسايل القديمة». على أي تثبيت الإذن مش متفعّل فيه، مستقبل الرسايل مابيشتغلش
// والاستيراد عند الفتح بيسكت — والمستخدم بيشوف «المزامنة مش شغالة» ومفيش حاجة
// بتسأله. فبقى في مسارين: سؤال مرة واحدة عند أول فتح، وصف ظاهر في الرئيسية طول
// ما الإذن ناقص.
//
// كل الكلام ده في ملف لوحده عشان الاختبارات تشوف القرار من غير ما تحاكي قناة
// صلاحيات المنصة، وعشان الحالة تتحسب مرة واحدة في مكان واحد بدل ما كل شاشة
// تفتح السؤال بنفسها.
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'app_name.dart';

/// مفتاح في `app_meta`: اتسأل عن الإذن مرة واحدة خلاص.
///
/// بيتكتب بمجرد ما الحوار يتعرض، مش لما المستخدم يوافق: اللي قال «مش دلوقتي»
/// مابنسألوش تاني، واللي وافق وساب الحوار من غير رد مابنكررش عليه في كل فتح.
const String kSmsAccessAskedKey = 'sms_access_asked';

/// حالة إذن قراءة الرسايل كما يعرفها التطبيق في اللحظة دي.
enum SmsAccess {
  /// الإذن متفعّل.
  granted,

  /// مش متفعّل، والنظام لسه بيسمح بالسؤال.
  denied,

  /// مرفوض نهائياً: الطلب مابيوصلش للنظام أصلاً، والطريق الوحيد إعدادات
  /// التطبيق.
  permanentlyDenied,

  /// ماعرفناش نسأل النظام (منصة تانية، أو قناة الصلاحيات غايبة في الاختبار).
  /// دي مش «مرفوض»: مفيش دليل إن المستخدم رفض، فمابنطلبش ومابنعرضش صف.
  unknown;

  bool get isGranted => this == SmsAccess.granted;

  /// فيه إذن ناقص التطبيق يقدر يتكلم عنه. «مش عارف» مش ناقص.
  bool get isMissing =>
      this == SmsAccess.denied || this == SmsAccess.permanentlyDenied;
}

/// ترجمة رد النظام لحالتنا. `restricted` (سياسة جهاز أو أبوية) مش بتتحل
/// بسؤال، فبتاخد نفس مسار «مرفوض نهائياً» — إعدادات التطبيق هي أقرب طريق.
SmsAccess smsAccessFromStatus(PermissionStatus status) {
  if (status.isGranted || status.isLimited || status.isProvisional) {
    return SmsAccess.granted;
  }
  if (status.isPermanentlyDenied || status.isRestricted) {
    return SmsAccess.permanentlyDenied;
  }
  return SmsAccess.denied;
}

/// قرار الواجهة: نسأل عند الفتح؟ نعرض الصف؟ الدوسة تودّي فين؟
///
/// الحالة والعلامة بره، فالقرار دالة نقيّة تقدر تتختبر لوحدها.
@immutable
class SmsAccessPrompt {
  const SmsAccessPrompt({required this.access, required this.askedBefore});

  final SmsAccess access;

  /// اتسأل قبل كده في فتحة سابقة (العلامة في `app_meta`).
  final bool askedBefore;

  /// سؤال أول فتح: مرة واحدة، ولو النظام لسه بيسمح بالسؤال، ولو ماسألناهوش
  /// قبل كده. «مش دلوقتي» بتقفل السؤال ده للأبد — الصف هو الطريق الباقي.
  bool get askOnLaunch => access == SmsAccess.denied && !askedBefore;

  /// الصف في الرئيسية طول ما الإذن ناقص، حتى بعد «مش دلوقتي». الصف مش سؤال:
  /// بيقول الحقيقة (الرسايل مش بتتقرا) وبيسيب الطريق مفتوح.
  bool get showHomeRow => access.isMissing;

  /// الدوسة على الصف تفتح إعدادات النظام بدل ما تطلب من جديد، لأن الطلب
  /// مابيظهرش أصلاً لما الإذن مرفوض نهائياً.
  bool get tapOpensSettings => access == SmsAccess.permanentlyDenied;
}

/// كل تعامل مع صلاحيات النظام من مكان واحد.
///
/// الاختبارات بتحطّ دوال وهمية هنا بدل ما تحاكي قناة المنصة، و`reset` بيرجّع
/// السلوك الحقيقي.
class SmsAccessGateway {
  SmsAccessGateway._();

  static Future<PermissionStatus> Function() status = () =>
      Permission.sms.status;

  static Future<PermissionStatus> Function() request = () =>
      Permission.sms.request();

  static Future<bool> Function() openSettings = openAppSettings;

  @visibleForTesting
  static void reset() {
    status = () => Permission.sms.status;
    request = () => Permission.sms.request();
    openSettings = openAppSettings;
  }

  /// الحالة الحالية. أي استثناء = «مش عارف»: نظام مابيردّش مش مستخدم رافض.
  static Future<SmsAccess> read() async {
    try {
      return smsAccessFromStatus(await status());
    } catch (error) {
      debugPrint('SMS permission status unavailable: $error');
      return SmsAccess.unknown;
    }
  }

  /// بيطلب الإذن ويرجّع الحالة بعده.
  ///
  /// مابيطلبش لو الإذن متفعّل بالفعل، عشان دوسة على الصف بعد ما المستخدم فعّله
  /// من الإعدادات ماتطلعش طلب زيادة.
  static Future<SmsAccess> ask() async {
    try {
      final PermissionStatus current = await status();
      if (current.isGranted) return SmsAccess.granted;
      return smsAccessFromStatus(await request());
    } catch (error) {
      debugPrint('SMS permission request failed: $error');
      return SmsAccess.unknown;
    }
  }
}

/// نصوص الإذن. في مكان واحد عشان الاختبار يطابق اللي المستخدم بيقراه بالحرف،
/// ومحدش يعدّل واحد ويسيب التاني.
class SmsAccessText {
  SmsAccessText._();

  static const String dialogTitle = 'التطبيق محتاج يقرا رسايل البنك';
  static const String dialogBody =
      'عشان يسجل مصاريفك لوحده، محتاج إذن قراءة الرسايل. الرسايل بتتقرا على '
      'تليفونك وبس، ومفيش حاجة بتتبعت لأي حد.';
  static const String allow = 'اسمح';
  static const String notNow = 'مش دلوقتي';

  static const String rowTitleDenied = 'الرسايل مش بتتقرا';
  static const String rowBodyDenied =
      'إذن قراءة الرسايل مش متفعّل، فالمعاملات الجديدة مش بتتسجل. دوس لتفعيله.';
  static const String rowTitleBlocked = 'إذن الرسايل مرفوض نهائياً';
  static const String rowBodyBlocked =
      'فعّله من: الإعدادات ← التطبيقات ← $kAppName ← الصلاحيات ← الرسائل.';

  static const String grantedSnack =
      'اتفعّل. الرسايل الجديدة بتتسجل دلوقتي.';
  static const String stillDenied = 'لسه الإذن مش متفعّل — الرسايل مش بتتقرا.';
  static const String settingsNotOpened =
      'مقدرتش أفتح الإعدادات. الطريق: الإعدادات ← التطبيقات ← $kAppName '
      '← الصلاحيات ← الرسائل.';

  /// قايمة المعاملات فاضية **وإحنا مش بنقرا**: لازم تتقال، وإلا الفاضي بيبان
  /// أسبوع هادي.
  static const String emptyNoPermission =
      'مفيش معاملات مسجّلة، والتطبيق مش بيقرا رسايلك دلوقتي — إذن قراءة '
      'الرسايل مش متفعّل.';

  static const String trackingActive = '● تتبع الرسائل: نشط';
  static const String trackingPaused = '● تتبع الرسائل: متوقف';
}
