// اسم الصف في قائمة المعاملات: من نص الرسالة بس.
//
// المرسل بيقول البنك، فكود البنك مش اسم تاجر أبداً. الكود ده هو اللي كان بيخلي
// الصف يكتب «NBE» أو «CIB» مكان اسم التاجر لما الرسالة ما تسمّي حد. لما الرسالة
// ما تسمّي تاجر ولا شخص، الصف بيعرض نوع العملية اللي حصلت: «سحب ATM»، «مرتب»،
// «إيداع بطاقة»، «فاتورة كهرباء»، «خصم من الحساب».
//
// قاعدتين بيتكرروا في كل الحالات:
//   ١. الرقم اللي في الرسالة ما يضيعش. إيداع جاي من رقم بيتكتب «إيداع من الرقم»،
//      وتحويل رايح لرقم بيتكتب «تحويل إلى الرقم». النسخة الأولى كانت بتشيل
//      الرقم وتكتب النوع بس، وده كان بيضيّع المعلومة الوحيدة المفيدة في الرسالة.
//   ٢. اسم التاجر الحقيقي ما بيتغيّرش. «CARREFOUR» و«JOHN DOE» و«UBER» بتفضل
//      زي ما هي، لأن الرسالة سمّتها.
import 'package:flutter/foundation.dart';

/// نوع العملية اللي الصف بيعرضه بدل اسم التاجر.
enum OperationKind {
  /// الرسالة سمّت تاجر أو شخص، فالاسم هو العنوان.
  merchant,

  /// سحب نقدي من ماكينة. الفرع اللي الرسالة بتسمّيه مش تاجر، فمش بيظهر.
  atmWithdrawal,

  /// إيداع جاي من رقم موبايل، والرقم لازم يفضل في العنوان.
  depositFromNumber,

  /// تحويل رايح لرقم موبايل، والرقم لازم يفضل في العنوان.
  transferToNumber,

  /// راتب.
  salary,

  /// إيداع على بطاقة من غير ما الرسالة تسمّي حد.
  cardDeposit,

  /// فاتورة مرافق من غير ما الرسالة تسمّي جهة.
  utilityBill,

  /// تحويل بين حسابات المستخدم نفسه.
  ownAccountTransfer,

  /// تحويل عبر شبكة المدفوعات اللحظية (InstaPay / IPN) من غير اسم مستفيد
  /// في نص الرسالة.
  instaPayTransfer,

  /// تحويل رايح لمحفظة موبايل (فودافون كاش وأخواتها). الرقم هنا رقم المحفظة
  /// اللي الفلوس رايحة لها، مش رقم حسابه.
  walletTransfer,

  /// شحن رصيد موبايل. الرقم ممكن ييجي مقنّع («010XXXX4582») فمش بينفع عنوان.
  mobileRecharge,

  /// خصم من غير أي اسم.
  unnamedDebit,

  /// إيداع من غير أي اسم.
  unnamedCredit,
}

@immutable
class OperationLabel {
  const OperationLabel({required this.title, required this.kind});

  /// العنوان اللي بيتكتب في الصف.
  final String title;
  final OperationKind kind;

  /// صح لما العنوان يكون نوع العملية مش اسم تاجر. الصف بيستخدمها عشان مايكررش
  /// التصنيف في السطر التاني: «سحب ATM» تحتيه «سحب ATM» تاني مش مفيد.
  bool get isOperationType => kind != OperationKind.merchant;
}

const String kAtmWithdrawalLabel = 'سحب ATM';
const String kSalaryLabel = 'مرتب';
const String kCardDepositLabel = 'إيداع بطاقة';
const String kOwnAccountTransferLabel = 'تحويل بين حساباتك';
const String kInstaPayOutLabel = 'تحويل إنستاباي';
const String kInstaPayInLabel = 'تحويل وارد إنستاباي';
const String kUnnamedDebitLabel = 'خصم من الحساب';
const String kMobileRechargeLabel = 'شحن رصيد موبايل';
const String kUnnamedCreditLabel = 'إيداع';

String depositFromNumberLabel(String number) => 'إيداع من $number';
String transferToNumberLabel(String number) => 'تحويل إلى $number';
String utilityBillLabel(String utility) => 'فاتورة $utility';

/// تحويل لمحفظة موبايل. الكلمة «محفظة» هي اللي بتقول إن الرقم محفظة مش تاجر،
/// فالصف ما يسميهوش «التاجر».
String walletTransferLabel(String number) => 'تحويل إلى محفظة $number';

/// التصنيفات اللي بتتخزن بالنص ده بترجع لتصنيفها في السجل عن طريق الاسم العربي
/// نفسه (`categoryFor` بيطابق `nameAr`)، مش عن طريق كلمة مفتاحية.
const String kAtmWithdrawalCategory = kAtmWithdrawalLabel;
const String kSalaryCategory = 'راتب';

const Set<String> _fixedOperationTitles = <String>{
  kAtmWithdrawalLabel,
  kSalaryLabel,
  kCardDepositLabel,
  kOwnAccountTransferLabel,
  kInstaPayOutLabel,
  kInstaPayInLabel,
  kUnnamedDebitLabel,
  kUnnamedCreditLabel,
  kMobileRechargeLabel,
};

/// شبكة المدفوعات اللحظية: «through IPN»، «عبر IPN»، «InstaPay»، «إنستاباي».
final RegExp _instaPay = RegExp(
  r'\b(ipn|instapay)\b|إنستاباي|انستاباي|انستا باي',
  caseSensitive: false,
);

final RegExp _depositFromNumberTitle = RegExp(r'^إيداع من 01[0125]\d{8}$');
final RegExp _transferToNumberTitle = RegExp(r'^تحويل إلى 01[0125]\d{8}$');
final RegExp _utilityBillTitle = RegExp(r'^فاتورة (كهرباء|مياه|غاز)$');
final RegExp _walletTransferTitle = RegExp(r'^تحويل إلى محفظة 01[0125]\d{8}$');

/// صح لما [title] يكون نوع عملية ولّدناه هنا، مش اسم تاجر كتبته الرسالة.
///
/// القايمة مقفولة وواحدة: نفس اللي بيكتب العنوان هو اللي بيقراه، فمستحيل
/// الاتنين يتفرّقوا.
bool isOperationTitle(String? title) {
  final String text = (title ?? '').trim();
  if (text.isEmpty) return false;
  if (_fixedOperationTitles.contains(text)) return true;
  return _depositFromNumberTitle.hasMatch(text) ||
      _transferToNumberTitle.hasMatch(text) ||
      _walletTransferTitle.hasMatch(text) ||
      _utilityBillTitle.hasMatch(text);
}

// شحن رصيد موبايل: «شحن رصيد»، «Mobile recharge of EGP 100.00 to 010XXXX4582
// successful». نوع العملية هو العنوان، والرقم المقنّع مش عنوان.
final RegExp _mobileRecharge = RegExp(
  r'mobile recharge|recharge of|شحن رصيد|شحن موبايل|شحن كارت|كارت شحن',
  caseSensitive: false,
);

// سحب نقدي: «سحب نقدي من ماكينة ATM فرع الهرم» و«تم سحب مبلغ EGP 2000 من بطاقة
// الخصم المباشر ... من CIB NASR CITY BR». الاتنين سحب، والفرع مش تاجر.
final RegExp _withdrawal = RegExp(
  r'(سحب نقدي|سحب مبلغ|سحب من|ماكينة صراف|صراف آلي|\batm\b|cash withdrawal|withdrawal)',
  caseSensitive: false,
);

final RegExp _salary = RegExp(
  r'(راتب|مرتب|salary|payroll|تحويل راتب)',
  caseSensitive: false,
);

// الرقم اللي الفلوس جاية منه، مش أي رقم في الرسالة: لازم يسبقه «من» أو «from».
final RegExp _fromNumber = RegExp(
  r'(?:من|from)\s*(?:ال)?رقم\s*:?\s*(01[0125]\d{8})|(?:من|from)\s+(01[0125]\d{8})',
  caseSensitive: false,
);

// الرقم اللي الفلوس رايحة له.
final RegExp _toNumber = RegExp(
  r'(?:إلى|الى|to)\s*(?:ال)?رقم\s*:?\s*(01[0125]\d{8})|لرقم\s*:?\s*(01[0125]\d{8})|(?:إلى|الى|to)\s+(01[0125]\d{8})',
  caseSensitive: false,
);

final RegExp _billWord = RegExp(
  r'(فاتورة|فواتير|سداد|bill)',
  caseSensitive: false,
);
final RegExp _utility = RegExp(r'(كهرباء|مياه|غاز)', caseSensitive: false);
final RegExp _cardWord = RegExp(r'(بطاق|card)', caseSensitive: false);

/// يختار عنوان الصف من نص الرسالة.
///
/// [body] نص الرسالة بعد التطبيع، [type] اتجاه الفلوس (`debit`/`credit`)،
/// [namedParty] الاسم اللي الرسالة سمّته (تاجر أو شخص) أو null لما ما فيهوش،
/// و[ownAccountTransfer] صح لما الرسالة تكون حركة بين حسابات المستخدم نفسه.
OperationLabel operationLabelFor({
  required String body,
  required String type,
  String? namedParty,
  bool ownAccountTransfer = false,
  String? walletNumber,
}) {
  final String text = body.toLowerCase();
  final String? named = (namedParty ?? '').trim().isEmpty
      ? null
      : namedParty!.trim();

  // الراتب الأول: «تم إضافة مبلغ ... (تحويل راتب)» دخل، ومش سحب ولا تحويل.
  if (type == 'credit' && _salary.hasMatch(text)) {
    return const OperationLabel(
      title: kSalaryLabel,
      kind: OperationKind.salary,
    );
  }

  // السحب: الفرع أو الماكينة مش اسم تاجر، فالعنوان هو نوع العملية بس.
  if (_withdrawal.hasMatch(text)) {
    return const OperationLabel(
      title: kAtmWithdrawalLabel,
      kind: OperationKind.atmWithdrawal,
    );
  }

  // شحن رصيد: قبل أي اسم، لأن المحلّل بيطلّع من رسالة الشحن قطعة من نصها
  // كأنها اسم تاجر («010XXXX4582 successful»)، والرقم المقنّع مش اسم.
  if (type != 'credit' && _mobileRecharge.hasMatch(text)) {
    return const OperationLabel(
      title: kMobileRechargeLabel,
      kind: OperationKind.mobileRecharge,
    );
  }

  // الرقم اللي الفلوس جاية منه أو رايحة له بيتكتب في العنوان مع النوع، مش
  // بدل النوع.
  if (type == 'credit') {
    final RegExpMatch? from = _fromNumber.firstMatch(text);
    final String? number = from?.group(1) ?? from?.group(2);
    if (number != null) {
      return OperationLabel(
        title: depositFromNumberLabel(number),
        kind: OperationKind.depositFromNumber,
      );
    }
  } else {
    final RegExpMatch? to = _toNumber.firstMatch(text);
    final String? number = to?.group(1) ?? to?.group(2) ?? to?.group(3);
    // محفظة: الرقم محفظة مش موبايل عادي، والكلمة في العنوان بتقول كده.
    if (walletNumber != null && walletNumber.isNotEmpty) {
      return OperationLabel(
        title: walletTransferLabel(walletNumber),
        kind: OperationKind.walletTransfer,
      );
    }
    if (number != null) {
      return OperationLabel(
        title: transferToNumberLabel(number),
        kind: OperationKind.transferToNumber,
      );
    }
  }

  // فاتورة مرافق: «فاتورة كهرباء» لما الرسالة ما تسمّي جهة. ومع جهة، الاسم
  // بيفضل زي ما هو («كهرباء جنوب القاهرة»).
  //
  // الفخ هنا: «سداد فاتورة كهرباء» من غير جهة، استخراج الاسم بيلقط «كهرباء»
  // نفسها كأنها اسم تاجر. «كهرباء» لوحدها مش جهة، فهي نوع الفاتورة مش اسمها.
  if (type != 'credit' && _billWord.hasMatch(text)) {
    final RegExpMatch? utility = _utility.firstMatch(text);
    if (utility != null) {
      final String utilityWord = utility.group(1)!;
      final bool hasVendor = named != null && named != utilityWord;
      if (!hasVendor) {
        return OperationLabel(
          title: utilityBillLabel(utilityWord),
          kind: OperationKind.utilityBill,
        );
      }
    }
  }

  // اسم التاجر الحقيقي بيفوز على أي نوع: الرسالة سمّته، فمفيش داعي نخمّن.
  if (named != null) {
    return OperationLabel(title: named, kind: OperationKind.merchant);
  }

  // تحويل لحظي من غير اسم مستفيد: الرسالة بتقول الشبكة بس، فالعنوان هو نوع
  // العملية. لو الرسالة سمّت مستفيد (اسم أو handle) فاسمه هو اللي فاز فوق.
  if (_instaPay.hasMatch(text)) {
    return OperationLabel(
      title: type == 'credit' ? kInstaPayInLabel : kInstaPayOutLabel,
      kind: OperationKind.instaPayTransfer,
    );
  }

  if (ownAccountTransfer) {
    return const OperationLabel(
      title: kOwnAccountTransferLabel,
      kind: OperationKind.ownAccountTransfer,
    );
  }

  if (type == 'credit' && _cardWord.hasMatch(text)) {
    return const OperationLabel(
      title: kCardDepositLabel,
      kind: OperationKind.cardDeposit,
    );
  }

  return type == 'credit'
      ? const OperationLabel(
          title: kUnnamedCreditLabel,
          kind: OperationKind.unnamedCredit,
        )
      : const OperationLabel(
          title: kUnnamedDebitLabel,
          kind: OperationKind.unnamedDebit,
        );
}
