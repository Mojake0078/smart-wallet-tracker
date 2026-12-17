// ربط رسوم التحويل بالتحويل اللي دفعها.
//
// الرسوم بتوصل رسالة لوحدها، فبتتسجل صف لوحده جنب صف التحويل. الشاشة
// بتعرضهم حركة واحدة، والربط ده هو اللي بيقول أي رسوم بتاعة أي تحويل.
//
// القاعدة مبنية على دليل يتقال، مش على «أول رسالة بعد التحويل»:
// ١) الرسوم: خصم في تصنيف «رسوم بنكية»، ونص رسالة الرسوم نفسه بيقول
//    «تحويل» أو transfer — يعني رسوم تحويل مش رسوم عامة (كشف حساب مثلاً).
// ٢) التحويل: تصنيف «تحويلات»، والمرسل أو النص بيقول إنستاباي.
// ٣) الوقت: الفرق بين الرسالتين ≤ ١٥ دقيقة.
// ٤) المبلغ: الرسوم ≤ ٥٪ من مبلغ التحويل و≤ ٥٠ جنيه — رسوم صغيرة ومميزة،
//    مش خصم تاني بيخص نفس الحركة.
// ٥) الحساب: لو الصفين الاتنين معاهم حساب، لازم يكونوا نفس الحساب.
// ٦) التفرد: لو فيه أكتر من تحويل واحد بيطابق، أو أكتر من رسوم واحدة
//    بتطابق نفس التحويل، مفيش ربط — ساعتها الربط بيبقى تخمين.
//
// أي شرط بيسقط = الصفين بيفضلوا عاديين زي ما هما. الأفضل إن الشاشة تعرض
// حركتين منفصلتين على إنها تجمع حاجتين مش متأكدين منهم.
import 'package:flutter/foundation.dart';

/// أقصى فرق وقت بين التحويل ورسومه.
const Duration kFeeLinkWindow = Duration(minutes: 15);

/// أقصى نسبة للرسوم من مبلغ التحويل.
const double kFeeLinkMaxRatio = 0.05;

/// أقصى مبلغ للرسوم، بالجنيه.
const double kFeeLinkMaxAmount = 50;

const Set<String> _feeCategories = <String>{'bank_fees', 'رسوم بنكية'};
const Set<String> _transferCategories = <String>{'transfers', 'تحويلات'};

final RegExp _feeText = RegExp(r'(رسوم|عمولة|fee)');
final RegExp _transferWord = RegExp(r'(تحويل|transfer)');
final RegExp _instapay = RegExp(r'(instapay|إنستاباي|انستاباي|ipn)');

DateTime? _at(Map<String, dynamic> row) => DateTime.tryParse(
      '${row['received_at'] ?? row['created_at'] ?? ''}',
    );

bool _isTransferFee(Map<String, dynamic> row) {
  if ('${row['type']}' != 'debit') return false;
  if (!_feeCategories.contains('${row['category']}')) return false;
  final String text = '${row['title'] ?? ''} ${row['raw_sms'] ?? ''}';
  return _feeText.hasMatch(text) && _transferWord.hasMatch(text);
}

bool _isInstapayTransfer(Map<String, dynamic> row) {
  if (!_transferCategories.contains('${row['category']}')) return false;
  final String text =
      '${row['source_sender'] ?? ''} ${row['title'] ?? ''} ${row['raw_sms'] ?? ''}';
  return _instapay.hasMatch(text);
}

/// هل الرسوم دي ممكن تكون رسوم التحويل ده؟ كل شرط في مكانه.
@visibleForTesting
bool feeCanBelongToTransfer(
    Map<String, dynamic> fee, Map<String, dynamic> transfer) {
  if (!_isTransferFee(fee) || !_isInstapayTransfer(transfer)) return false;
  final DateTime? feeAt = _at(fee);
  final DateTime? transferAt = _at(transfer);
  if (feeAt == null || transferAt == null) return false;
  if (feeAt.difference(transferAt).abs() > kFeeLinkWindow) return false;

  final double feeAmount = (fee['amount'] as num?)?.toDouble() ?? 0;
  final double transferAmount = (transfer['amount'] as num?)?.toDouble() ?? 0;
  if (feeAmount <= 0 || transferAmount <= 0) return false;
  if (feeAmount > kFeeLinkMaxAmount) return false;
  if (feeAmount > transferAmount * kFeeLinkMaxRatio) return false;

  final int? feeAccount = fee['account_id'] as int?;
  final int? transferAccount = transfer['account_id'] as int?;
  if (feeAccount != null &&
      transferAccount != null &&
      feeAccount != transferAccount) {
    return false;
  }
  return true;
}

/// بيرجّع خريطة معرّف صف الرسوم ← معرّف صف التحويل اللي بيخصه.
///
/// الشغل على الصفوف المحمّلة بس، واللي ملوش شريك محمّل بيفضل لوحده: عرض
/// صفين منفصلين أصدق من ربط حاصل على صفحة ناقصة.
Map<int, int> linkTransferFees(List<Map<String, dynamic>> rows) {
  final List<Map<String, dynamic>> fees =
      rows.where(_isTransferFee).toList();
  final List<Map<String, dynamic>> transfers =
      rows.where(_isInstapayTransfer).toList();
  if (fees.isEmpty || transfers.isEmpty) return <int, int>{};

  // كل رسوم: كل التحويلات اللي ممكن تكون بتاعتها.
  final Map<int, List<Map<String, dynamic>>> byFee =
      <int, List<Map<String, dynamic>>>{};
  for (final Map<String, dynamic> fee in fees) {
    final int feeId = fee['id'] as int;
    byFee[feeId] = <Map<String, dynamic>>[
      for (final Map<String, dynamic> transfer in transfers)
        if (feeCanBelongToTransfer(fee, transfer)) transfer,
    ];
  }
  // كل تحويل: كل الرسوم اللي بتطابقه، عشان نرفض لو فيه أكتر من واحدة.
  final Map<int, int> feesPerTransfer = <int, int>{};
  for (final List<Map<String, dynamic>> candidates in byFee.values) {
    for (final Map<String, dynamic> transfer in candidates) {
      final int id = transfer['id'] as int;
      feesPerTransfer[id] = (feesPerTransfer[id] ?? 0) + 1;
    }
  }

  final Map<int, int> links = <int, int>{};
  byFee.forEach((int feeId, List<Map<String, dynamic>> candidates) {
    if (candidates.length != 1) return;
    final int transferId = candidates.single['id'] as int;
    if ((feesPerTransfer[transferId] ?? 0) != 1) return;
    links[feeId] = transferId;
  });
  return links;
}
