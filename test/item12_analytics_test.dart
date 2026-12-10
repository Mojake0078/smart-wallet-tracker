// Item 12 numbers: the analytics behind the charts, checked against totals that
// are arithmetic, not against the same code again.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics.dart';

Map<String, dynamic> _row({
  required String created,
  required String type,
  required double amount,
  required String category,
  required String title,
  Object? accountId = 1,
  String? sms,
}) =>
    <String, dynamic>{
      'id': 0,
      'account_id': accountId,
      'title': title,
      'type': type,
      'amount': amount,
      'category': category,
      'raw_sms': sms ?? '$title|$created|$amount',
      'created_at': created,
    };

/// Twelve months, each month i (0 = January) holds:
///   3 x 100.00 groceries, 2 x 250.00 bills, 1 x 10*(i+1) general,
///   1 x 5000.00 salary, 1 x 40.00 refund.
/// So expense gross = 810 + 10*i, income = 5000, refund = 40, rows = 8.
List<Map<String, dynamic>> _year() {
  final rows = <Map<String, dynamic>>[];
  for (var i = 0; i < 12; i++) {
    final month = (i + 1).toString().padLeft(2, '0');
    for (var k = 0; k < 3; k++) {
      rows.add(_row(created: '2026-$month-0${k + 1}T10:00:00', type: 'debit', amount: 100.0,
          category: 'طعام وبقالة', title: 'CARREFOUR'));
    }
    for (var k = 0; k < 2; k++) {
      rows.add(_row(created: '2026-$month-1${k}T11:00:00', type: 'debit', amount: 250.0,
          category: 'فواتير واتصالات', title: 'VODAFONE EGYPT', accountId: 2));
    }
    rows.add(_row(created: '2026-$month-20T12:00:00', type: 'debit', amount: 10.0 * (i + 1),
        category: 'مصاريف عامة', title: 'MISC'));
    rows.add(_row(created: '2026-$month-25T09:00:00', type: 'credit', amount: 5000.0,
        category: 'دخل واسترداد', title: 'تحويل راتب', accountId: 2));
    rows.add(_row(created: '2026-$month-26T09:00:00', type: 'credit', amount: 40.0,
        category: 'دخل واسترداد', title: 'AMAZON.EG',
        sms: 'استرداد مبلغ 40.00 جم من AMAZON.EG رقم $month'));
  }
  return rows;
}

void main() {
  test('one month, twelve months, and month over month', () {
    final analytics = Analytics(_year());

    final june = analytics.month(DateTime(2026, 6));
    debugPrint(june.line);
    // i = 5 -> 300 + 500 + 10*(5+1) = 860
    expect(june.expenseGross, closeTo(860.0, 0.001));
    expect(june.income, closeTo(5000.0, 0.001));
    expect(june.refund, closeTo(40.0, 0.001));
    expect(june.expenseNet, closeTo(820.0, 0.001));
    expect(june.count, 8);
    expect(june.byCategory['طعام وبقالة'], closeTo(300.0, 0.001));
    expect(june.byCategory['فواتير واتصالات'], closeTo(500.0, 0.001));
    // Account 1: 300 groceries + 60 general - 40 refund = 320.
    // Account 2: the two bills; the salary is income and is not spending.
    expect(june.byAccount['1'], closeTo(320.0, 0.001));
    expect(june.byAccount['2'], closeTo(500.0, 0.001),
        reason: 'a refund lands on the account that received it, not on the one that paid');
    expect(june.topMerchants.first.name, 'VODAFONE EGYPT');
    expect(june.topMerchants.first.amount, closeTo(500.0, 0.001));
    debugPrint('TOP ${june.topMerchants.map((MerchantTotal m) => '${m.name}=${m.amount}/${m.count}').join(' ')}');

    final delta = analytics.compare(DateTime(2026, 6));
    debugPrint(delta.line);
    expect(delta.previous, closeTo(810.0, 0.001)); // May: i = 4
    expect(delta.delta, closeTo(10.0, 0.001));
    expect(delta.percent, closeTo(1.2345, 0.001));

    final firstEver = analytics.compare(DateTime(2026, 1));
    debugPrint('DELTA_JAN ${firstEver.line}');
    expect(firstEver.previous, 0.0);
    expect(firstEver.percent, isNull, reason: 'no previous month: no percentage, not infinity');

    final series = analytics.lastMonths(DateTime(2026, 12), 12);
    expect(series.length, 12);
    expect(series.first.month, DateTime(2026, 1));
    expect(series.last.month, DateTime(2026, 12));
    final totalGross = series.fold<double>(0, (double s, MonthSummary m) => s + m.expenseGross);
    final totalIncome = series.fold<double>(0, (double s, MonthSummary m) => s + m.income);
    final totalRefund = series.fold<double>(0, (double s, MonthSummary m) => s + m.refund);
    debugPrint('SERIES months=${series.length} gross=${totalGross.toStringAsFixed(2)} '
        'income=${totalIncome.toStringAsFixed(2)} refund=${totalRefund.toStringAsFixed(2)}');
    expect(totalGross, closeTo(10380.0, 0.001));
    expect(totalIncome, closeTo(60000.0, 0.001));
    expect(totalRefund, closeTo(480.0, 0.001));

    // A window that starts before the data must not invent months.
    final shortSeries = analytics.lastMonths(DateTime(2026, 2), 4);
    expect(shortSeries.first.month, DateTime(2025, 11));
    expect(shortSeries.first.count, 0);
    expect(shortSeries.last.month, DateTime(2026, 2));
    debugPrint('SERIES_SHORT ${shortSeries.map((MonthSummary m) => '${m.month.month}:${m.count}').join(' ')}');
  });

  test('data quality counts what the charts would otherwise hide', () {
    final rows = <Map<String, dynamic>>[
      ..._year(),
      _row(created: '2026-12-01T10:00:00', type: 'debit', amount: 50, category: 'طعام وبقالة', title: 'X', accountId: null),
      _row(created: 'not-a-date', type: 'debit', amount: 50, category: 'طعام وبقالة', title: 'Y'),
      _row(created: '2026-12-02T10:00:00', type: 'debit', amount: 0, category: 'طعام وبقالة', title: 'Z'),
      _row(created: '2026-12-03T10:00:00', type: 'debit', amount: 10, category: 'مصاريف عامة', title: 'W'),
      _row(created: '2026-12-04T10:00:00', type: 'debit', amount: 10, category: 'طعام وبقالة', title: 'V', sms: 'SAME-SMS'),
      _row(created: '2026-12-05T10:00:00', type: 'debit', amount: 10, category: 'طعام وبقالة', title: 'U', sms: 'SAME-SMS'),
    ];
    final quality = Analytics(rows).quality();
    debugPrint(quality.line);
    expect(quality.total, 102);
    expect(quality.noAccount, 1);
    expect(quality.badDate, 1);
    expect(quality.badAmount, 1);
    expect(quality.duplicateSms, 1);
    expect(quality.unknownCategory, 13, reason: 'the 12 general rows plus the one added here');
  });
}
