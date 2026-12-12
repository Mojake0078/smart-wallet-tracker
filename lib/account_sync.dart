/// A plan is read-only until the user chooses one of these actions.
enum AccountSyncMode { linkOnly, linkAndAdjust }

class AccountSyncAccount {
  const AccountSyncAccount({
    required this.id,
    required this.name,
    required this.last4,
    required this.isCreditCard,
    this.balanceKnown = true,
    required this.balance,
    required this.delta,
    required this.transactionNet,
    required this.links,
  });

  final int id;
  final String name;
  final String last4;
  final bool isCreditCard;
  final bool balanceKnown;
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
        balanceKnown,
        balance,
        delta,
        transactionNet,
        links
      ];
}

class AccountSyncPreview {
  AccountSyncPreview({
    required Map<int, int> links,
    required List<AccountSyncAccount> accounts,
  })  : links = Map.unmodifiable(links),
        accounts = List.unmodifiable(accounts);

  final Map<int, int> links;
  final List<AccountSyncAccount> accounts;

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
