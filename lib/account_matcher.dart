// Which account does this message belong to. New file; lib/main.dart is
// untouched.
//
// The app's own rule (main.dart) is: last four digits, or the wallet name, or
// the only account when there is just one. That last rule is where a wrong
// assignment comes from: with six accounts and a message carrying no number,
// "the only account" does not exist, and a guess would move money to the wrong
// balance. This matcher returns no account and says why, so the screen can ask.

import 'account_matcher_models.dart';
export 'account_matcher_models.dart';

class AccountMatcher {
  static final RegExp _instapay = RegExp(
    r'(instapay|إنستاباي|انستاباي|ipn|@instapay)',
    caseSensitive: false,
  );

  static final RegExp _vodafone = RegExp(
    r'(فودافون كاش|vodafone cash|vf[\s-]?cash)',
    caseSensitive: false,
  );

  /// [bankCode] is the sender code the reader produced (`NBE`, `CIB`, `BM`,
  /// `VF-CASH`, `INSTAPAY`), [last4] the card or account ending it read.
  static AccountMatch match({
    required List<WalletAccount> accounts,
    required String sms,
    String? bankCode,
    String? last4,
    String? accountTail,
  }) {
    final bank = (bankCode ?? '').trim().toUpperCase();

    if (last4 != null && last4.trim().isNotEmpty) {
      final digits = last4.trim();
      final byLast4 = accounts.where((WalletAccount a) => a.last4 == digits).toList();
      if (byLast4.isEmpty) {
        return AccountMatch.none(
          reason: 'آخر أربعة أرقام ($digits) مش موجودة في أي حساب مسجل',
        );
      }
      if (byLast4.length == 1) {
        final WalletAccount only = byLast4.first;
        final bool sameBank = only.bankCode.toUpperCase() == bank;
        return AccountMatch.found(
          only.id,
          sameBank ? MatchMethod.last4AndBank : MatchMethod.last4,
          reason: sameBank
              ? 'آخر أربعة أرقام ($digits) والبنك ($bank) متطابقين'
              : 'آخر أربعة أرقام ($digits) بتطابق حساب ${only.bankCode}، رغم إن الرسالة جاية من $bank',
        );
      }
      if (bank.isNotEmpty) {
        final sameBank = byLast4.where((WalletAccount a) => a.bankCode.toUpperCase() == bank).toList();
        if (sameBank.length == 1) {
          return AccountMatch.found(
            sameBank.first.id,
            MatchMethod.last4AndBank,
            reason: 'أربعة أرقام ($digits) متكررة، والبنك ($bank) حسم الاختيار',
          );
        }
      }
      return AccountMatch.none(
        ambiguous: true,
        candidateIds: byLast4.map((WalletAccount a) => a.id).toList(),
        reason: '${byLast4.length} حسابات بنفس آخر أربعة أرقام ($digits) ومفيش حاجة تحسم أي واحد',
      );
    }

    // NBE and BM write the account as 667XXX67XXX07: the last two digits are
    // all that is visible, so a four-digit match is impossible. A unique
    // suffix is a match with a review flag; a shared one is not a guess.
    if (accountTail != null && accountTail.trim().length >= 2) {
      final suffix = accountTail.trim();
      final List<WalletAccount> byTail = accounts
          .where((WalletAccount a) => (a.last4 ?? '').endsWith(suffix))
          .toList();
      if (byTail.length == 1) {
        return AccountMatch.found(
          byTail.first.id,
          MatchMethod.maskedTail,
          reason: 'الرقم مقنّع في الرسالة، وباين منه $suffix بس، وحساب واحد بينتهي بكده',
        );
      }
      if (byTail.length > 1) {
        return AccountMatch.none(
          ambiguous: true,
          candidateIds: byTail.map((WalletAccount a) => a.id).toList(),
          reason: '${byTail.length} حسابات بينتهوا بـ$suffix والرسالة مقنّعة أكتر من كده',
        );
      }
      return AccountMatch.none(reason: 'آخر أرقام ظاهرة في الرسالة ($suffix) مش بتطابق أي حساب');
    }

    final wallet = _walletKind(sms, bank);
    if (wallet != null) {
      final List<WalletAccount> candidates =
          accounts.where((WalletAccount a) => a.kind == wallet).toList();
      if (candidates.length == 1) {
        return AccountMatch.found(
          candidates.first.id,
          MatchMethod.wallet,
          reason: 'الرسالة من محفظة $wallet ومفيش غيرها مسجلة',
        );
      }
      if (candidates.length > 1) {
        return AccountMatch.none(
          ambiguous: true,
          candidateIds: candidates.map((WalletAccount a) => a.id).toList(),
          reason: '${candidates.length} محافظ $wallet مسجلة والرسالة مش بتحدد أي واحدة',
        );
      }
      return AccountMatch.none(reason: 'الرسالة من $wallet ومفيش محفظة بالاسم ده مسجلة');
    }

    if (accounts.length == 1) {
      return AccountMatch.found(
        accounts.first.id,
        MatchMethod.singleAccount,
        reason: 'الرسالة مفيهاش رقم، وعندك حساب واحد بس فاتحط عليه',
      );
    }
    return AccountMatch.none(
      reason: 'الرسالة مفيهاش رقم بطاقة ولا اسم محفظة، وعندك ${accounts.length} حسابات',
    );
  }

  static String? _walletKind(String sms, String bank) {
    if (bank == 'VF-CASH' || bank == 'VODAFONE') return 'vodafone';
    if (bank == 'INSTAPAY') return 'instapay';
    if (_vodafone.hasMatch(sms)) return 'vodafone';
    if (_instapay.hasMatch(sms)) return 'instapay';
    return null;
  }
}
