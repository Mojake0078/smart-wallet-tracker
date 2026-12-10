// One transaction, drawn the way the bank's own SMS reads: sender first, then
// the amount, then the facts in the order the message states them, then the
// original message text so nothing is hidden behind a summary.
//
// Nothing in lib/main.dart imports this file. Wiring it in is the project owner's call.
//
// The six messages this was built from are his real bank SMS (WhatsApp, 00:25,
// 10 Dec 2026). The card never invents a field: a value the parser did not read
// is shown as «مش مقروء» instead of a guess.
import 'package:flutter/material.dart';

import 'bank_card_theme.dart';

/// Direction of the money.
enum TxDirection { expense, income }

/// What one transaction card shows. Every field is optional except the amount:
/// a field the SMS did not contain stays null and is rendered as unknown.
@immutable
class TransactionCardData {
  const TransactionCardData({
    required this.bankTheme,
    required this.amount,
    required this.direction,
    this.merchant,
    this.dateText,
    this.timeText,
    this.last4,
    this.availableLimit,
    this.rawText = '',
  });

  final BankCardTheme bankTheme;
  final double amount;
  final TxDirection direction;
  final String? merchant;
  final String? dateText;
  final String? timeText;
  final String? last4;
  final double? availableLimit;

  /// The message exactly as the bank sent it, kept so the user can check the
  /// card against the SMS.
  final String rawText;

  /// `47,700.00` style grouping, always two decimals, no currency symbol.
  String get amountText {
    final String fixed = amount.abs().toStringAsFixed(2);
    final List<String> parts = fixed.split('.');
    final String whole = parts[0];
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) {
        out.write(',');
      }
      out.write(whole[i]);
    }
    return '$out.${parts[1]}';
  }
}

/// A single transaction card. Sizes are fractions of the available width so it
/// scales the same way the rest of the screen does.
class TransactionCard extends StatelessWidget {
  const TransactionCard({super.key, required this.data, required this.width});

  final TransactionCardData data;
  final double width;

  double _u(double pct) => width * pct / 100.0;

  @override
  Widget build(BuildContext context) {
    final bool income = data.direction == TxDirection.income;
    final Color accent = income ? const Color(0xFF2E9E6B) : const Color(0xFFB3453F);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
      padding: EdgeInsets.symmetric(horizontal: _u(3.4), vertical: _u(2.6)),
      decoration: BoxDecoration(
        color: const Color(0xFF1D282C),
        borderRadius: BorderRadius.circular(_u(4.0)),
        border: Border.all(color: accent.withValues(alpha: 0.35), width: _u(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // sender line: the bank the SMS came from, and the time it arrived
          Row(
            children: <Widget>[
              Container(
                padding: EdgeInsets.symmetric(horizontal: _u(1.6), vertical: _u(0.6)),
                decoration: BoxDecoration(
                  color: data.bankTheme.primary,
                  borderRadius: BorderRadius.circular(_u(1.2)),
                ),
                child: Text(data.bankTheme.logoLetters,
                    style: TextStyle(
                        color: data.bankTheme.textPrimary,
                        fontSize: _u(2.6),
                        fontWeight: FontWeight.w800)),
              ),
              SizedBox(width: _u(1.6)),
              Expanded(
                child: Text(data.bankTheme.nameAr,
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                        color: Colors.white, fontSize: _u(3.2), fontWeight: FontWeight.bold)),
              ),
              if (data.timeText != null)
                Text(data.timeText!,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: const Color(0xFF9CA3AF), fontSize: _u(2.6))),
            ],
          ),
          SizedBox(height: _u(2.0)),
          // the amount, the one thing the eye should land on
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                textDirection: TextDirection.rtl,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text('${income ? '+' : '-'}${data.amountText}',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                          color: accent, fontSize: _u(7.2), fontWeight: FontWeight.w800)),
                  SizedBox(width: _u(1.2)),
                  Text('ج.م', style: TextStyle(color: accent, fontSize: _u(2.9))),
                ],
              ),
            ),
          ),
          SizedBox(height: _u(1.8)),
          _fact('التاجر', data.merchant ?? 'مش مقروء', valueKey: const Key('tx-merchant')),
          _fact('التاريخ', data.dateText ?? 'مش مقروء'),
          _fact('آخر ٤ أرقام', data.last4 == null ? 'مش مقروء' : '•••• ${data.last4}'),
          if (data.availableLimit != null)
            _fact('الرصيد المتاح', '${_grouped(data.availableLimit!)} ج.م'),
          if (data.rawText.isNotEmpty) ...<Widget>[
            SizedBox(height: _u(1.6)),
            Divider(color: const Color(0xFF2C3639), height: _u(1.2)),
            SizedBox(height: _u(1.0)),
            Text('الرسالة الأصلية',
                style: TextStyle(color: const Color(0xFF9CA3AF), fontSize: _u(2.4))),
            SizedBox(height: _u(0.8)),
            Text(data.rawText,
                key: const Key('tx-raw'),
                textDirection: _isArabic(data.rawText) ? TextDirection.rtl : TextDirection.ltr,
                textAlign: TextAlign.start,
                style: TextStyle(
                    color: const Color(0xFFB9C1C6), fontSize: _u(2.35), height: 1.35)),
          ],
        ],
      ),
      ),
    );
  }

  Widget _fact(String label, String value, {Key? valueKey}) {
    return Padding(
      padding: EdgeInsets.only(bottom: _u(0.7)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: _u(24),
            child: Text(label,
                maxLines: 1,
                style: TextStyle(color: const Color(0xFF9CA3AF), fontSize: _u(2.55))),
          ),
          Expanded(
            child: Text(value,
                key: valueKey,
                maxLines: 2,
                style: TextStyle(color: Colors.white, fontSize: _u(2.75))),
          ),
        ],
      ),
    );
  }

  /// True when the message is mostly Arabic script, so it is laid out RTL.
  static bool _isArabic(String text) {
    int arabic = 0;
    int latin = 0;
    for (final int rune in text.runes) {
      if (rune >= 0x0600 && rune <= 0x06FF) {
        arabic++;
      } else if ((rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A)) {
        latin++;
      }
    }
    return arabic > latin;
  }

  static String _grouped(double v) {
    final String fixed = v.toStringAsFixed(2);
    final List<String> parts = fixed.split('.');
    final String whole = parts[0];
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) {
        out.write(',');
      }
      out.write(whole[i]);
    }
    return '$out.${parts[1]}';
  }
}
