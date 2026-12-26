// أيقونات التطبيق: عائلة Phosphor بدل أيقونات Material الافتراضية.
//
// السبب إن الشكل الافتراضي بتاع Material بيفضل شكله «أندرويد» حتى لو الخط
// والكروت اتعملوا صح، وصاحب المشروع قال إن التطبيق لازم يبان مصمّم مش مجمّع.
//
// الملف ده مولّد من حزمة phosphor_flutter 2.1.0 (ملفات الخط نفسها منقولة
// لـassets/fonts/phosphor، والترخيص معاها في LICENSE.txt): بناخد الأيقونات
// اللي التطبيق بيستخدمها بس، مش الـ1500 كلهم، عشان حجم الـAPK.
//
// الاستخدام زي أي IconData: Icon(AppIcons.house). وزن Regular هو الأساس،
// وAppIconsFill للعنصر المختار في شريط التبويبات بس.
import 'package:flutter/widgets.dart';

/// عائلة الأيقونات العادية (وزن Regular).
const String kIconFontFamily = 'Phosphor';

/// نفس العائلة بوزن ممتلئ — للعنصر المختار بس، مش لكل الأيقونات.
const String kIconFillFontFamily = 'PhosphorFill';

/// الأيقونات العادية.
class AppIcons {
  const AppIcons._();
  static const IconData house = IconData(0xe2c2, fontFamily: kIconFontFamily);
  static const IconData chartLineUp = IconData(
    0xe156,
    fontFamily: kIconFontFamily,
  );
  static const IconData gearSix = IconData(0xe272, fontFamily: kIconFontFamily);
  static const IconData arrowsClockwise = IconData(
    0xe094,
    fontFamily: kIconFontFamily,
  );
  static const IconData bellRinging = IconData(
    0xe5e8,
    fontFamily: kIconFontFamily,
  );
  static const IconData sun = IconData(0xe472, fontFamily: kIconFontFamily);
  static const IconData moon = IconData(0xe330, fontFamily: kIconFontFamily);
  static const IconData translate = IconData(
    0xe4a2,
    fontFamily: kIconFontFamily,
  );
  static const IconData caretLeft = IconData(
    0xe138,
    fontFamily: kIconFontFamily,
  );
  // أيقونات شاشة «كل العمليات»: البحث والفلتر والترتيب والمسح. نفس العيلة
  // اللي باقي التطبيق بيرسم بيها، عشان الشاشة ما تبانش مجمّعة من عيلتين.
  static const IconData magnifyingGlass = IconData(
    0xe30c,
    fontFamily: kIconFontFamily,
  );
  static const IconData funnel = IconData(0xe266, fontFamily: kIconFontFamily);
  static const IconData arrowsDownUp = IconData(
    0xe098,
    fontFamily: kIconFontFamily,
  );
  static const IconData caretDown = IconData(
    0xe136,
    fontFamily: kIconFontFamily,
  );
  static const IconData x = IconData(0xe4f6, fontFamily: kIconFontFamily);
  static const IconData cloudArrowUp = IconData(
    0xe1ae,
    fontFamily: kIconFontFamily,
  );
  static const IconData envelopeSimple = IconData(
    0xe218,
    fontFamily: kIconFontFamily,
  );
  static const IconData linkBreak = IconData(
    0xe2e4,
    fontFamily: kIconFontFamily,
  );
  static const IconData sparkle = IconData(0xe6a2, fontFamily: kIconFontFamily);
  static const IconData chatCircleText = IconData(
    0xe16e,
    fontFamily: kIconFontFamily,
  );
  static const IconData warning = IconData(0xe4e0, fontFamily: kIconFontFamily);
  static const IconData export = IconData(0xeaf0, fontFamily: kIconFontFamily);
  static const IconData arrowClockwise = IconData(
    0xe036,
    fontFamily: kIconFontFamily,
  );
  static const IconData timer = IconData(0xe492, fontFamily: kIconFontFamily);
  static const IconData headset = IconData(0xe584, fontFamily: kIconFontFamily);
  static const IconData bug = IconData(0xe5f4, fontFamily: kIconFontFamily);
  static const IconData info = IconData(0xe2ce, fontFamily: kIconFontFamily);
  static const IconData clockCounterClockwise = IconData(
    0xe1a0,
    fontFamily: kIconFontFamily,
  );
  static const IconData listChecks = IconData(
    0xeadc,
    fontFamily: kIconFontFamily,
  );
  static const IconData flask = IconData(0xe79e, fontFamily: kIconFontFamily);
  static const IconData gauge = IconData(0xe628, fontFamily: kIconFontFamily);
  static const IconData checkCircle = IconData(
    0xe184,
    fontFamily: kIconFontFamily,
  );
  static const IconData basket = IconData(0xe964, fontFamily: kIconFontFamily);
  static const IconData forkKnife = IconData(
    0xe262,
    fontFamily: kIconFontFamily,
  );
  static const IconData coffee = IconData(0xe1c2, fontFamily: kIconFontFamily);
  static const IconData car = IconData(0xe112, fontFamily: kIconFontFamily);
  static const IconData gasPump = IconData(0xe768, fontFamily: kIconFontFamily);
  static const IconData carProfile = IconData(
    0xe8cc,
    fontFamily: kIconFontFamily,
  );
  static const IconData wrench = IconData(0xe5d4, fontFamily: kIconFontFamily);
  static const IconData shoppingBag = IconData(
    0xe416,
    fontFamily: kIconFontFamily,
  );
  static const IconData tShirt = IconData(0xe670, fontFamily: kIconFontFamily);
  static const IconData armchair = IconData(
    0xe012,
    fontFamily: kIconFontFamily,
  );
  static const IconData devices = IconData(0xeba4, fontFamily: kIconFontFamily);
  static const IconData receipt = IconData(0xe3ec, fontFamily: kIconFontFamily);
  static const IconData lightning = IconData(
    0xe2de,
    fontFamily: kIconFontFamily,
  );
  static const IconData buildings = IconData(
    0xe102,
    fontFamily: kIconFontFamily,
  );
  static const IconData wifiHigh = IconData(
    0xe4ea,
    fontFamily: kIconFontFamily,
  );
  static const IconData calendarDots = IconData(
    0xe7b4,
    fontFamily: kIconFontFamily,
  );
  static const IconData firstAid = IconData(
    0xe56e,
    fontFamily: kIconFontFamily,
  );
  static const IconData pill = IconData(0xe700, fontFamily: kIconFontFamily);
  static const IconData barbell = IconData(0xe0b6, fontFamily: kIconFontFamily);
  static const IconData graduationCap = IconData(
    0xe62c,
    fontFamily: kIconFontFamily,
  );
  static const IconData baby = IconData(0xe774, fontFamily: kIconFontFamily);
  static const IconData filmStrip = IconData(
    0xe792,
    fontFamily: kIconFontFamily,
  );
  static const IconData airplane = IconData(
    0xe002,
    fontFamily: kIconFontFamily,
  );
  static const IconData flowerLotus = IconData(
    0xe6cc,
    fontFamily: kIconFontFamily,
  );
  static const IconData briefcase = IconData(
    0xe0ee,
    fontFamily: kIconFontFamily,
  );
  static const IconData briefcaseMetal = IconData(
    0xe5f2,
    fontFamily: kIconFontFamily,
  );
  static const IconData broom = IconData(0xec54, fontFamily: kIconFontFamily);
  static const IconData pawPrint = IconData(
    0xe648,
    fontFamily: kIconFontFamily,
  );
  static const IconData gift = IconData(0xe276, fontFamily: kIconFontFamily);
  static const IconData shieldCheck = IconData(
    0xe40c,
    fontFamily: kIconFontFamily,
  );
  static const IconData bank = IconData(0xe0b4, fontFamily: kIconFontFamily);
  static const IconData fileText = IconData(
    0xe23a,
    fontFamily: kIconFontFamily,
  );
  static const IconData piggyBank = IconData(
    0xea04,
    fontFamily: kIconFontFamily,
  );
  static const IconData trendUp = IconData(0xe4ae, fontFamily: kIconFontFamily);
  static const IconData arrowsLeftRight = IconData(
    0xe0a0,
    fontFamily: kIconFontFamily,
  );
  static const IconData wallet = IconData(0xe68a, fontFamily: kIconFontFamily);
  static const IconData coins = IconData(0xe78e, fontFamily: kIconFontFamily);
  static const IconData creditCard = IconData(
    0xe1d2,
    fontFamily: kIconFontFamily,
  );
  static const IconData handHeart = IconData(
    0xe810,
    fontFamily: kIconFontFamily,
  );
  static const IconData handsPraying = IconData(
    0xecc8,
    fontFamily: kIconFontFamily,
  );
  static const IconData usersThree = IconData(
    0xe68e,
    fontFamily: kIconFontFamily,
  );
  static const IconData usersFour = IconData(
    0xe68c,
    fontFamily: kIconFontFamily,
  );
  static const IconData squaresFour = IconData(
    0xe464,
    fontFamily: kIconFontFamily,
  );
  static const IconData money = IconData(0xe588, fontFamily: kIconFontFamily);
  static const IconData laptop = IconData(0xe586, fontFamily: kIconFontFamily);
  static const IconData arrowUUpLeft = IconData(
    0xe08a,
    fontFamily: kIconFontFamily,
  );
  static const IconData arrowUDownLeft = IconData(
    0xe07e,
    fontFamily: kIconFontFamily,
  );
  static const IconData arrowDown = IconData(
    0xe03e,
    fontFamily: kIconFontFamily,
  );
  static const IconData tag = IconData(0xe478, fontFamily: kIconFontFamily);
}

/// نفس الأيقونات بوزن ممتلئ، للعنصر المختار في شريط التبويبات.
class AppIconsFill {
  const AppIconsFill._();
  static const IconData house = IconData(
    0xe2c2,
    fontFamily: kIconFillFontFamily,
  );
  static const IconData chartLineUp = IconData(
    0xe156,
    fontFamily: kIconFillFontFamily,
  );
  static const IconData gearSix = IconData(
    0xe272,
    fontFamily: kIconFillFontFamily,
  );
}
