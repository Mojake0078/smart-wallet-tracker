// Rules for telling a move between the user's own accounts apart from money
// arriving from, or leaving to, someone else.
//
// The distinction decides two things: whether the message is a credit (money
// in) or a debit (money out), and whether it counts in income and spending at
// all. A move between his own accounts is neither.
import 'package:flutter/foundation.dart';

import 'piastres.dart';

/// True when the message names one of the user's accounts on both ends, as in
/// «تم تحويل مبلغ 700 جم من حسابك رقم ***4512 إلى حسابك الآخر».
///
/// A transfer to a phone number or a person is not this, and neither is money
/// arriving from someone: those are a real expense and a real income.
bool isOwnAccountTransferText(String text) {
  final lower = text.toLowerCase();
  final fromMine = RegExp(
    r'من حساب(ك|كم|ى)|from your account|من بطاقت(ك|كم)',
  ).hasMatch(lower);
  final toMine = RegExp(
    r'إلى حساب(ك|كم|ى)|الى حساب(ك|كم|ى)|إلي حساب|to your (other )?account|'
    r'إلى بطاقت(ك|كم)|الى بطاقت(ك|كم)',
  ).hasMatch(lower);
  return fromMine && toMine;
}

/// True when a stored transaction is a neutral move between the user's own
/// accounts. It is excluded from income and from spending, so the same money
/// cannot show up as earnings on one side.
///
/// The decision is made from the message, not from the category: a transfer to
/// another person carries the same "تحويلات" label and is a real expense.
bool isNeutralTransfer(Map<String, dynamic> tx) {
  final text = '${tx['title'] ?? ''} ${tx['raw_sms'] ?? ''}';
  return isOwnAccountTransferText(text);
}

/// Income for the dashboard: credits that are not refunds and not neutral
/// transfers.
double sumIncome(List<Map<String, dynamic>> transactions) {
  var total = 0;
  for (final tx in transactions) {
    if (tx['type'] != 'credit') continue;
    if (isNeutralTransfer(tx)) continue;
    final text = '${tx['title'] ?? ''} ${tx['raw_sms'] ?? ''}'.toLowerCase();
    if (RegExp(
      r'(استرداد|رد مبلغ|لقد تم رد|تم رد|كاش باك|cashback|refund|reversal|'
      r'إلغاء تفويض|credited back|refund alert)',
    ).hasMatch(text)) {
      continue;
    }
    total += rowPoundsToPiastres(tx['amount']);
  }
  return poundsFromPiastres(total);
}

/// Spending for the dashboard: debits minus refunds, with neutral transfers
/// left out entirely.
double sumExpense(List<Map<String, dynamic>> transactions) {
  var debits = 0;
  var refunds = 0;
  for (final tx in transactions) {
    final amount = rowPoundsToPiastres(tx['amount']);
    if (isNeutralTransfer(tx)) continue;
    if (tx['type'] == 'debit') {
      debits += amount;
    } else if (tx['type'] == 'credit') {
      final text = '${tx['title'] ?? ''} ${tx['raw_sms'] ?? ''}'.toLowerCase();
      if (RegExp(
        r'(استرداد|رد مبلغ|لقد تم رد|تم رد|كاش باك|cashback|refund|reversal|'
        r'إلغاء تفويض|credited back|refund alert)',
      ).hasMatch(text)) {
        refunds += amount;
      }
    }
  }
  return debits < refunds ? 0 : poundsFromPiastres(debits - refunds);
}

@visibleForTesting
void noop() {}
