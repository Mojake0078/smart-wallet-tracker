// Keyword direction engine for Egyptian bank SMS: is this message money out or
// money in, and exactly which words decided it. New file; lib/main.dart is
// untouched.
//
// The reader in lib/sms_reader_v2.dart decides direction with one regex of
// credit hints and falls back to "debit" when nothing matches. That default is
// silent: a message with no recognisable verb is booked as an expense. This
// engine instead scores both sides, keeps the evidence, and answers "unknown"
// when the message is a hold, a future credit, or says nothing about direction.

import 'sms_reader_v2.dart';

enum TxDirection { debit, credit, unknown }

class DirectionRule {
  DirectionRule(this.name, String source, this.direction, this.weight)
      : pattern = RegExp(SmsDirection.foldPattern(source));

  final String name;
  final RegExp pattern;
  final TxDirection direction;
  final int weight;
}

class _Mask {
  _Mask(String source, this.replacement) : pattern = RegExp(SmsDirection.foldPattern(source));

  final RegExp pattern;
  final String replacement;
}

class DirectionEvidence {
  DirectionEvidence(this.rule, this.word, this.direction, this.weight);

  final String rule;
  final String word;
  final TxDirection direction;
  final int weight;

  Map<String, Object?> toJson() => <String, Object?>{
        'rule': rule,
        'word': word,
        'direction': direction.name,
        'weight': weight,
      };

  @override
  String toString() => '$rule("$word" ${direction.name} +$weight)';
}

class DirectionVerdict {
  DirectionVerdict({
    required this.direction,
    required this.debitScore,
    required this.creditScore,
    required this.evidence,
    required this.voided,
    required this.pending,
  });

  final TxDirection direction;
  final int debitScore;
  final int creditScore;
  final List<DirectionEvidence> evidence;
  final bool voided;
  final bool pending;

  bool get conflicted => debitScore > 0 && creditScore > 0;

  String get reason {
    if (voided) return 'الرسالة بتقول إن العملية ما تمتش';
    if (pending) return 'العملية لسه معلّقة أو هتحصل بعدين، مش محسوبة دلوقتي';
    if (direction == TxDirection.unknown) {
      return evidence.isEmpty ? 'مفيش كلمة بتقول مصروف ولا دخل' : 'كلمتين متضادتين بنفس الوزن';
    }
    final names = <String>[];
    for (final e in evidence) {
      if (e.direction == direction && !names.contains(e.rule)) names.add(e.rule);
    }
    return names.join(' + ');
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'direction': direction.name,
        'debit': debitScore,
        'credit': creditScore,
        'voided': voided,
        'pending': pending,
        'evidence': evidence.map((e) => e.toJson()).toList(),
      };

  @override
  String toString() => '${direction.name} (debit=$debitScore credit=$creditScore) $reason';
}

class SmsDirection {
  static const Map<String, String> _letters = <String, String>{
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ى': 'ي',
    'ة': 'ه',
    'ؤ': 'و',
    'ئ': 'ي',
  };

  /// Folding used on the message: lowercase, no diacritics, no tatweel,
  /// unified alef/ya/ta-marbuta. «إضافة» and «اضافه» are the same word to this
  /// engine.
  static String fold(String input) {
    var out = input.toLowerCase();
    out = out.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
    _letters.forEach((String from, String to) {
      out = out.replaceAll(from, to);
    });
    return out;
  }

  /// The same folding for a rule source, without lowercasing: `toLowerCase()`
  /// on a pattern turns `\S` into `\s`, which silently turns "anything" into
  /// "whitespace only". Every English rule here is already written lowercase.
  static String foldPattern(String source) {
    var out = source.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
    _letters.forEach((String from, String to) {
      out = out.replaceAll(from, to);
    });
    return out;
  }

  // A product name is not a direction. «Credit Card» and «الحد الائتماني» would
  // otherwise count as income words in a purchase message.
  static final List<_Mask> _masks = <_Mask>[
    _Mask('credit card', ' card '),
    _Mask('debit card', ' card '),
    _Mask('credit limit', ' limit '),
    _Mask('بطاقة ائتمانية', ' card '),
    _Mask('بطاقة ائتمان', ' card '),
    _Mask('بطاقة خصم', ' card '),
    _Mask('إضافة بطاقة', ' card '),
    _Mask('الحد الائتماني', ' limit '),
    _Mask('الحد المتاح', ' limit '),
  ];

  static final RegExp _voided = RegExp(SmsDirection.fold(
    r'(لم يتم|تم رفض|مرفوض|فشل|غير كاف|insufficient|declined|rejected|failed|cancelled|canceled|تم إلغاء|has not been|was not|not been received)',
  ));

  static final RegExp _pending = RegExp(SmsDirection.fold(
    r'(سيتم|سوف يتم|خلال 24|خلال 48|خلال يومين|قيد التنفيذ|تحت التسوية|معلقة|will be (credited|debited|added)|pending|on hold)',
  ));

  static final List<DirectionRule> _rules = <DirectionRule>[
    // Money out.
    DirectionRule('تم خصم', 'تم خصم', TxDirection.debit, 6),
    DirectionRule('إضافة رسوم', 'إضافة رسوم', TxDirection.debit, 8),
    DirectionRule('إضافة عمولة', 'إضافة عمولة', TxDirection.debit, 8),
    DirectionRule('خصم', 'خصم', TxDirection.debit, 3),
    DirectionRule('تم سحب', 'تم سحب', TxDirection.debit, 5),
    DirectionRule('سحب', 'سحب', TxDirection.debit, 3),
    DirectionRule('مسحوب', 'مسحوب', TxDirection.debit, 3),
    DirectionRule('مدين', 'مدين', TxDirection.debit, 2),
    DirectionRule('شراء', 'شراء', TxDirection.debit, 3),
    DirectionRule('مشتريات', 'مشتريات', TxDirection.debit, 3),
    DirectionRule('سداد', 'سداد', TxDirection.debit, 2),
    DirectionRule('دفع', 'دفع', TxDirection.debit, 2),
    DirectionRule('رسوم', 'رسوم', TxDirection.debit, 2),
    DirectionRule('مصاريف', 'مصاريف', TxDirection.debit, 2),
    DirectionRule('تحويل صادر', 'تحويل صادر', TxDirection.debit, 4),
    DirectionRule('تحويل لرقم', 'تحويل لرقم', TxDirection.debit, 4),
    DirectionRule('لرقم', 'لرقم', TxDirection.debit, 2),
    DirectionRule('تم تنفيذ معاملة', 'تم تنفيذ معاملة', TxDirection.debit, 4),
    DirectionRule('تحويل إلى عنوان', r'(?:إلى|to)\s+\S+@', TxDirection.debit, 4),
    DirectionRule('debited', 'debited', TxDirection.debit, 6),
    DirectionRule('debit', 'debit', TxDirection.debit, 3),
    DirectionRule('deducted', 'deducted', TxDirection.debit, 5),
    DirectionRule('charged', 'charged', TxDirection.debit, 4),
    DirectionRule('charge', 'charge', TxDirection.debit, 2),
    DirectionRule('purchase', 'purchase', TxDirection.debit, 3),
    DirectionRule('withdrawn', 'withdrawn', TxDirection.debit, 4),
    DirectionRule('paid', 'paid', TxDirection.debit, 3),
    DirectionRule('payment', 'payment', TxDirection.debit, 2),
    DirectionRule('fees', 'fees', TxDirection.debit, 2),
    DirectionRule('was used', 'was used', TxDirection.debit, 3),
    DirectionRule('used for', 'used for', TxDirection.debit, 3),
    DirectionRule('spent', 'spent', TxDirection.debit, 3),
    DirectionRule('outgoing', 'outgoing', TxDirection.debit, 3),
    DirectionRule('transfer to', 'transfer to', TxDirection.debit, 3),
    DirectionRule('standing order', 'standing order', TxDirection.debit, 4),
    // Money in.
    DirectionRule('تم إضافة', 'تم إضافة', TxDirection.credit, 6),
    DirectionRule('إضافة مبلغ', 'إضافة مبلغ', TxDirection.credit, 5),
    DirectionRule('أضيف', 'أضيف', TxDirection.credit, 4),
    DirectionRule('إيداع', 'إيداع', TxDirection.credit, 5),
    DirectionRule('رد مبلغ', 'رد مبلغ', TxDirection.credit, 6),
    DirectionRule('تم رد', 'تم رد', TxDirection.credit, 5),
    DirectionRule('استرداد', 'استرداد', TxDirection.credit, 6),
    DirectionRule('إلغاء تفويض', 'إلغاء تفويض', TxDirection.credit, 5),
    DirectionRule('كاش باك', 'كاش باك', TxDirection.credit, 5),
    DirectionRule('استلام', 'استلام', TxDirection.credit, 4),
    DirectionRule('استقبلت', 'استقبلت', TxDirection.credit, 4),
    DirectionRule('تحويل وارد', 'تحويل وارد', TxDirection.credit, 5),
    DirectionRule('راتب', 'راتب', TxDirection.credit, 4),
    DirectionRule('تحصيل شيك', 'تحصيل شيك', TxDirection.credit, 4),
    // «إلى حسابك» on its own is not income: «تم إضافة بطاقة … إلى حسابك» is
    // not a payment. It counts only next to a money verb.
    DirectionRule('تحويل إلى حسابك', r'(?:تحويل|مبلغ|إيداع|دفعة|transfer)[\s\S]{0,40}?إلى حساب(?:ك|كم)', TxDirection.credit, 3),
    DirectionRule('تحويل من عنوان', r'(?:from|من)\s+\S+@', TxDirection.credit, 4),
    DirectionRule('credited', 'credited', TxDirection.credit, 6),
    DirectionRule('credit', 'credit', TxDirection.credit, 2),
    DirectionRule('deposited', 'deposited', TxDirection.credit, 5),
    DirectionRule('deposit', 'deposit', TxDirection.credit, 4),
    DirectionRule('refund', 'refund', TxDirection.credit, 6),
    DirectionRule('reversal', 'reversal', TxDirection.credit, 5),
    DirectionRule('cashback', 'cashback', TxDirection.credit, 5),
    DirectionRule('received', 'received', TxDirection.credit, 4),
    DirectionRule('incoming', 'incoming', TxDirection.credit, 3),
    DirectionRule('salary', 'salary', TxDirection.credit, 4),
    DirectionRule('top-up', 'top-up', TxDirection.credit, 4),
    DirectionRule('top up', 'top up', TxDirection.credit, 3),
    DirectionRule('added', 'added', TxDirection.credit, 3),
    DirectionRule('transfer from', 'transfer from', TxDirection.credit, 3),
    DirectionRule('to your account', 'to your account', TxDirection.credit, 2),
  ];

  static DirectionVerdict decide(String rawSms) {
    final text = fold(SmsReaderV2.normalize(rawSms));
    var work = text;
    for (final mask in _masks) {
      work = work.replaceAll(mask.pattern, mask.replacement);
    }

    final evidence = <DirectionEvidence>[];
    var debit = 0;
    var credit = 0;
    for (final rule in _rules) {
      // One hit per rule: a word repeated three times must not outvote a verb.
      final match = rule.pattern.firstMatch(work);
      if (match == null) continue;
      evidence.add(DirectionEvidence(rule.name, match.group(0)!, rule.direction, rule.weight));
      if (rule.direction == TxDirection.debit) {
        debit += rule.weight;
      } else {
        credit += rule.weight;
      }
    }

    final voided = _voided.hasMatch(text);
    final pending = _pending.hasMatch(text);

    TxDirection direction;
    if (voided || pending) {
      direction = TxDirection.unknown;
    } else if (debit > credit) {
      direction = TxDirection.debit;
    } else if (credit > debit) {
      direction = TxDirection.credit;
    } else {
      direction = TxDirection.unknown;
    }

    return DirectionVerdict(
      direction: direction,
      debitScore: debit,
      creditScore: credit,
      evidence: evidence,
      voided: voided,
      pending: pending,
    );
  }
}
