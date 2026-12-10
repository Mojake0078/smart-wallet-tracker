// Small models used by lib/account_matcher.dart and lib/sms_booking.dart.

enum MatchMethod { last4AndBank, last4, maskedTail, wallet, singleAccount, none }

class WalletAccount {
  WalletAccount({
    required this.id,
    required this.bankCode,
    this.last4,
    this.kind = 'card',
    this.label,
  });

  final String id;
  final String bankCode;
  final String? last4;

  /// `card`, `bank`, `vodafone` or `instapay`.
  final String kind;
  final String? label;

  @override
  String toString() => '$id($bankCode/${last4 ?? '-'}/$kind)';
}

class AccountMatch {
  AccountMatch._({
    required this.accountId,
    required this.method,
    required this.reason,
    required this.ambiguous,
    required this.candidateIds,
  });

  factory AccountMatch.found(String accountId, MatchMethod method, {required String reason}) =>
      AccountMatch._(
        accountId: accountId,
        method: method,
        reason: reason,
        ambiguous: false,
        candidateIds: <String>[accountId],
      );

  factory AccountMatch.none({
    required String reason,
    bool ambiguous = false,
    List<String> candidateIds = const <String>[],
  }) =>
      AccountMatch._(
        accountId: null,
        method: MatchMethod.none,
        reason: reason,
        ambiguous: ambiguous,
        candidateIds: candidateIds,
      );

  final String? accountId;
  final MatchMethod method;
  final String reason;
  final bool ambiguous;
  final List<String> candidateIds;

  bool get matched => accountId != null;

  Map<String, Object?> toJson() => <String, Object?>{
        'account': accountId,
        'method': method.name,
        'reason': reason,
        'ambiguous': ambiguous,
        'candidates': candidateIds,
      };

  @override
  String toString() => '${accountId ?? 'NONE'}/${method.name} $reason';
}
