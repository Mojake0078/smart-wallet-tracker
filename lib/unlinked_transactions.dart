/// Local snapshots shown before manual assignment. Never use SMS senders to
/// select a default in the manual picker.
typedef TransactionRow = Map<String, Object?>;

class UnlinkedSnapshot {
  const UnlinkedSnapshot(this.rows, this.accounts);

  final List<TransactionRow> rows;
  final List<TransactionRow> accounts;
}

class ManualAccountReceipt {
  const ManualAccountReceipt(
    this.rowsBefore,
    this.accountBefore,
    this.stateAfter,
  );

  final List<TransactionRow> rowsBefore;
  final TransactionRow? accountBefore;
  final String stateAfter;
}
