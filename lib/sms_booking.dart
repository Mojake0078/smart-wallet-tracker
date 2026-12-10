// One call that answers item 8: is this message money out or money in, and
// which account does it belong to. New file; lib/main.dart is untouched.

import 'account_matcher.dart';
import 'sms_direction.dart';
import 'sms_reader_v2.dart';

export 'account_matcher_models.dart';
export 'sms_direction.dart';

class BookedTransaction {
  BookedTransaction({
    required this.parsed,
    required this.direction,
    required this.account,
    required this.bankAgrees,
  });

  final ParsedMessage parsed;
  final DirectionVerdict direction;
  final AccountMatch account;

  /// False when the message's bank label and the matched account disagree.
  final bool bankAgrees;

  /// Booked with no human question asked.
  bool get ready =>
      direction.direction != TxDirection.unknown &&
      account.matched &&
      bankAgrees &&
      account.method != MatchMethod.maskedTail;

  bool get needsReview => !ready;

  /// True when the older reader and the keyword engine disagree about
  /// direction. The message still books by the keyword engine, but the screen
  /// is expected to show the flag.
  bool get readerDisagrees =>
      direction.direction != TxDirection.unknown && direction.direction.name != parsed.type;

  List<String> get reviewReasons {
    final out = <String>[];
    if (direction.direction == TxDirection.unknown) out.add('الاتجاه: ${direction.reason}');
    if (!account.matched) out.add('الحساب: ${account.reason}');
    if (account.matched && !bankAgrees) out.add('البنك في الرسالة مش بنك الحساب المطابق');
    return out;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'amount': parsed.amount,
        'direction': direction.direction.name,
        'readerType': parsed.type,
        'account': account.accountId,
        'match': account.method.name,
        'ready': ready,
        'reasons': reviewReasons,
        'evidence': direction.evidence.map((DirectionEvidence e) => e.toJson()).toList(),
      };

  @override
  String toString() =>
      '${parsed.amount} ${direction.direction.name} -> ${account.accountId ?? 'NONE'}'
      '${ready ? '' : ' [مراجعة: ${reviewReasons.join(' / ')}]'}';
}

class SmsBooking {
  /// «667XXX67XXX07» and «987XXX76XXX06»: digits, masked block, digits, masked
  /// block, trailing digits. Only the trailing digits are usable.
  static final RegExp _maskedAccount =
      RegExp(r'(\d{2,6})[Xx*]{2,}\d{2,}[Xx*]{2,}(\d{2,4})(?!\d)');

  static String? maskedTail(String body) {
    final match = _maskedAccount.firstMatch(SmsReaderV2.normalize(body));
    return match?.group(2);
  }

  static BookedTransaction? read(
    String sender,
    String body,
    List<WalletAccount> accounts,
  ) {
    final parsed = SmsReaderV2.parse(sender, body);
    if (parsed == null) return null;
    final direction = SmsDirection.decide(body);
    final account = AccountMatcher.match(
      accounts: accounts,
      sms: body,
      bankCode: parsed.bankCode,
      last4: parsed.last4Digits,
      accountTail: parsed.last4Digits == null ? maskedTail(body) : null,
    );
    WalletAccount? matched;
    for (final a in accounts) {
      if (a.id == account.accountId) {
        matched = a;
        break;
      }
    }
    final bankAgrees = matched == null ||
        account.method == MatchMethod.singleAccount ||
        matched.bankCode.toUpperCase() == parsed.bankCode.toUpperCase();
    return BookedTransaction(
      parsed: parsed,
      direction: direction,
      account: account,
      bankAgrees: bankAgrees,
    );
  }
}
