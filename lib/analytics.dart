// Numbers behind the charts: per month, per category, per account, month over
// month, and what is wrong with the data. New file; lib/main.dart is untouched.
//
// It reads the rows the app already has from `getTransactions()` (id,
// account_id, title, type, amount, category, raw_sms, created_at), so nothing
// has to be converted before it can be used.
//
// Refunds follow the rule the existing month card uses (month_compare.dart):
// a credit that says refund or cashback lowers the month's expense, it is not
// income. A second rule here: a month with no previous month to compare with
// returns no percentage instead of dividing by zero.

import 'month_compare.dart' show isRefundCredit;

class MonthSummary {
  MonthSummary({
    required this.month,
    required this.income,
    required this.expenseGross,
    required this.refund,
    required this.count,
    required this.byCategory,
    required this.byAccount,
    required this.topMerchants,
  });

  final DateTime month;
  final double income;
  final double expenseGross;
  final double refund;
  final int count;
  final Map<String, double> byCategory;
  final Map<String, double> byAccount;
  final List<MerchantTotal> topMerchants;

  double get expenseNet => expenseGross - refund;

  String get line => 'MONTH ${month.year}-${month.month.toString().padLeft(2, '0')} '
      'income=${income.toStringAsFixed(2)} expense=${expenseGross.toStringAsFixed(2)} '
      'refund=${refund.toStringAsFixed(2)} net=${expenseNet.toStringAsFixed(2)} n=$count';
}

class MerchantTotal {
  const MerchantTotal(this.name, this.count, this.amount);
  final String name;
  final int count;
  final double amount;
}

class MonthDelta {
  const MonthDelta(this.month, this.current, this.previous, this.delta, this.percent);
  final DateTime month;
  final double current;
  final double previous;
  final double delta;

  /// Null when the previous month had nothing to compare against.
  final double? percent;

  String get line => 'DELTA ${month.year}-${month.month.toString().padLeft(2, '0')} '
      'current=${current.toStringAsFixed(2)} previous=${previous.toStringAsFixed(2)} '
      'delta=${delta.toStringAsFixed(2)} percent=${percent == null ? 'n/a' : percent!.toStringAsFixed(2)}';
}

class DataQuality {
  const DataQuality({
    required this.total,
    required this.noAccount,
    required this.unknownCategory,
    required this.badAmount,
    required this.badDate,
    required this.duplicateSms,
  });

  final int total;
  final int noAccount;
  final int unknownCategory;
  final int badAmount;
  final int badDate;
  final int duplicateSms;

  int get problems => noAccount + unknownCategory + badAmount + badDate + duplicateSms;

  String get line => 'QUALITY total=$total no_account=$noAccount unknown_category=$unknownCategory '
      'bad_amount=$badAmount bad_date=$badDate duplicate_sms=$duplicateSms problems=$problems';
}

class Analytics {
  Analytics(this.rows);

  final List<Map<String, dynamic>> rows;

  static DateTime? monthOf(Map<String, dynamic> row) {
    final raw = row['created_at'];
    final parsed = raw == null ? null : DateTime.tryParse(raw.toString());
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month);
  }

  static double amountOf(Map<String, dynamic> row) {
    final raw = row['amount'];
    if (raw is num) return raw.toDouble();
    return double.tryParse('$raw') ?? 0;
  }

  static String _accountKey(Map<String, dynamic> row) =>
      row['account_id'] == null ? 'بدون حساب' : '${row['account_id']}';

  MonthSummary month(DateTime month) {
    final target = DateTime(month.year, month.month);
    var income = 0.0;
    var expense = 0.0;
    var refund = 0.0;
    var count = 0;
    final byCategory = <String, double>{};
    final byAccount = <String, double>{};
    final merchants = <String, List<num>>{};

    for (final Map<String, dynamic> row in rows) {
      final DateTime? m = monthOf(row);
      if (m == null || m != target) continue;
      count++;
      final double amount = amountOf(row);
      final String category = (row['category'] ?? 'مصاريف عامة').toString();
      final String account = _accountKey(row);

      if (row['type'] == 'credit') {
        if (isRefundCredit(row)) {
          refund += amount;
          byCategory[category] = (byCategory[category] ?? 0) - amount;
          byAccount[account] = (byAccount[account] ?? 0) - amount;
        } else {
          income += amount;
        }
        continue;
      }

      expense += amount;
      byCategory[category] = (byCategory[category] ?? 0) + amount;
      byAccount[account] = (byAccount[account] ?? 0) + amount;
      final String title = (row['title'] ?? 'غير معروف').toString();
      final List<num> entry = merchants.putIfAbsent(title, () => <num>[0, 0.0]);
      entry[0] = (entry[0] as int) + 1;
      entry[1] = (entry[1] as double) + amount;
    }

    final topMerchants = merchants.entries
        .map((MapEntry<String, List<num>> e) =>
            MerchantTotal(e.key, e.value[0] as int, e.value[1] as double))
        .toList()
      ..sort((MerchantTotal a, MerchantTotal b) {
        final byAmount = b.amount.compareTo(a.amount);
        return byAmount != 0 ? byAmount : a.name.compareTo(b.name);
      });

    return MonthSummary(
      month: target,
      income: income,
      expenseGross: expense,
      refund: refund,
      count: count,
      byCategory: byCategory,
      byAccount: byAccount,
      topMerchants: topMerchants,
    );
  }

  MonthDelta compare(DateTime month) {
    final current = this.month(month);
    final previousMonth = DateTime(month.year, month.month - 1);
    final previous = this.month(previousMonth);
    final delta = current.expenseNet - previous.expenseNet;
    final double? percent =
        previous.expenseNet == 0 ? null : delta / previous.expenseNet * 100.0;
    return MonthDelta(current.month, current.expenseNet, previous.expenseNet, delta, percent);
  }

  /// [count] months ending at [endMonth], oldest first.
  List<MonthSummary> lastMonths(DateTime endMonth, int count) => <MonthSummary>[
        for (var i = count - 1; i >= 0; i--)
          month(DateTime(endMonth.year, endMonth.month - i)),
      ];

  DataQuality quality() {
    var noAccount = 0;
    var unknownCategory = 0;
    var badAmount = 0;
    var badDate = 0;
    var duplicate = 0;
    final seen = <String>{};
    for (final Map<String, dynamic> row in rows) {
      if (row['account_id'] == null) noAccount++;
      final String? category = row['category']?.toString();
      if (category == null || category.isEmpty || category == 'مصاريف عامة') unknownCategory++;
      final double amount = amountOf(row);
      if (!amount.isFinite || amount <= 0) badAmount++;
      if (monthOf(row) == null) badDate++;
      final String? sms = row['raw_sms']?.toString();
      if (sms != null && sms.isNotEmpty && !seen.add(sms)) duplicate++;
    }
    return DataQuality(
      total: rows.length,
      noAccount: noAccount,
      unknownCategory: unknownCategory,
      badAmount: badAmount,
      badDate: badDate,
      duplicateSms: duplicate,
    );
  }
}
