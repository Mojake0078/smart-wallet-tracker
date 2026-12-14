/// A plan is read-only until the user chooses one of these actions.
enum AccountSyncMode { linkOnly, linkAndAdjust }

/// ليه رسالة مخزّنة من غير حساب مادخلتش في المزامنة.
///
/// المزامنة بتبص على كل الرسايل المخزّنة في كل مرة، فالرسالة اللي بتتخطى هنا
/// ليها سبب، والسبب ده اللي بيتقال للمستخدم بدل «مفيش معاملات جديدة».
enum AccountSyncSkip {
  /// المستخدم رابطها بإيده أو فكّها بإيده، أو استثناها من تعديل الرصيد.
  byHand,

  /// مفيش حساب مفتوح بيطابق مرسل الرسالة وآخر أرقامها.
  noAccount,

  /// أكتر من حساب طابق، والقرار للمستخدم مش للمزامنة.
  ambiguous,

  /// مش رسالة بنكية مفهومة (مفيش مرسل، أو المحلّل ما قراهاش).
  unreadable,
}

/// رسايل من غير حساب اتخطّت لنفس السبب: نفس البنك ونفس آخر الأرقام.
///
/// العدد لوحده مش كفاية: «٢٢ مفيش حساب بيطابقها» مابتقولش للمستخدم يعمل إيه،
/// لكن «١٨ من البنك التجاري الدولي بـ6520» بتقوله: الحساب اللي محتاجه هو ده.
class AccountSyncUnmatched {
  const AccountSyncUnmatched({
    required this.bank,
    required this.tail,
    required this.count,
  });

  /// اسم البنك زي ما التطبيق بيكتبه، من سجل البنك المركزي لما المُرسل معروف.
  final String bank;

  /// آخر أرقام زي ما المطابقة قارنتها. فاضية لما الرسالة مفيهاش رقم.
  final String tail;

  final int count;
}

class AccountSyncAccount {
  const AccountSyncAccount({
    required this.id,
    required this.name,
    required this.last4,
    required this.isCreditCard,
    required this.balance,
    required this.delta,
    required this.transactionNet,
    required this.links,
    this.tails = const <String>[],
  });

  final int id;
  final String name;
  final String last4;

  /// كل كتابات الحساب اللي المطابقة بتستخدمها، مش `last4` بس. بترجع في
  /// الإيصال كمان عشان التراجع يعرف الحساب ده كان بيتطابق بأي كتابة.
  final List<String> tails;
  final bool isCreditCard;
  final double balance;
  final double delta;
  // Net of recorded transactions after the proposed links, not a balance.
  final double transactionNet;
  final int links;

  double get proposedBalance => balance + delta;
  List<Object> get snapshot => [
        id,
        name,
        last4,
        isCreditCard,
        balance,
        delta,
        transactionNet,
        links,
        tails,
      ];
}

class AccountSyncPreview {
  AccountSyncPreview({
    required Map<int, int> links,
    required List<AccountSyncAccount> accounts,
    this.storedMessages = 0,
    this.linkedMessages = 0,
    Map<AccountSyncSkip, int> skipped = const <AccountSyncSkip, int>{},
    List<AccountSyncUnmatched> unmatched = const <AccountSyncUnmatched>[],
  })  : links = Map.unmodifiable(links),
        accounts = List.unmodifiable(accounts),
        skipped = Map.unmodifiable(skipped),
        unmatched = List.unmodifiable(unmatched);

  final Map<int, int> links;
  final List<AccountSyncAccount> accounts;

  /// كل رسالة مخزّنة في التطبيق، مربوطة أو لأ. المزامنة بتعرض كلهم كل مرة،
  /// فده المقام اللي الأرقام بتتقال عليه.
  final int storedMessages;

  /// منها اللي على حساب خلاص.
  final int linkedMessages;

  /// أسباب إن رسالة من غير حساب ماتعرضتش للربط، بعدد كل سبب.
  final Map<AccountSyncSkip, int> skipped;

  /// الـ«مفيش حساب بيطابقها» مقسومة بالبنك وآخر الأرقام، الأكتر عدداً الأول.
  final List<AccountSyncUnmatched> unmatched;

  int get unlinkedMessages => storedMessages - linkedMessages;

  int skipCount(AccountSyncSkip reason) => skipped[reason] ?? 0;

  int get balancesChanged => accounts
      .where((account) => account.balance != account.proposedBalance)
      .length;
}

/// In-memory receipt for a single undo. Don't restore a snapshot over later edits.
class AccountSyncReceipt {
  AccountSyncReceipt({
    required this.preview,
    required this.accountStateAfter,
    required Map<int, double> oldBalances,
  }) : oldBalances = Map.unmodifiable(oldBalances);

  final AccountSyncPreview preview;
  final String accountStateAfter;
  final Map<int, double> oldBalances;
}
