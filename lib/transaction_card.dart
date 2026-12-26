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

import 'bank_logo.dart';
import 'message_text.dart';
import 'money_format.dart';

import 'bank_card_theme.dart';

/// Direction of the money.
enum TxDirection { expense, income, transfer }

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
    this.noAccountNumber = false,
    this.availableLimit,
    this.bankNumber,
    this.isCreditCard = false,
    this.rawText = '',
  });

  final BankCardTheme bankTheme;
  final double amount;
  final TxDirection direction;
  final String? merchant;
  final String? dateText;
  final String? timeText;
  final String? last4;

  /// صح لما الرسالة نفسها مافهاش رقم حساب خالص. ساعتها «مش مقروء» غلط:
  /// مفيش حاجة اتقريت غلط، الرسالة ما ذكرتش رقم من الأصل.
  final bool noAccountNumber;
  final double? availableLimit;

  /// رقم البنك في سجل البنك المركزي، لما نعرفه. بيجيب اللوجو الحقيقي في خانة
  /// المرسل؛ من غيره الخانة بتفضل الحروف زي ما كانت.
  final int? bankNumber;

  /// كارت ائتمان: الرقم اللي تحت اسمه «الحد الائتماني المتاح». على حساب جاري
  /// أو محفظة نفس الرقم رصيد فعلاً، والاسم لازم يفضل «الرصيد المتاح».
  final bool isCreditCard;

  /// The message exactly as the bank sent it, kept so the user can check the
  /// card against the SMS.
  final String rawText;

  /// `47,700.00` style grouping, always two decimals, no currency symbol.
  /// التنسيق نفسه اللي بيستخدمه باقي التطبيق في `money_format.dart`.
  String get amountText => formatMoney(amount.abs(), withCurrency: false);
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
    final bool transfer = data.direction == TxDirection.transfer;
    final Color accent = transfer
        ? const Color(0xFF3B82F6)
        : (income ? const Color(0xFF2E9E6B) : const Color(0xFFB3453F));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: _u(3.4), vertical: _u(2.6)),
        decoration: BoxDecoration(
          color: const Color(0xFF1D282C),
          borderRadius: BorderRadius.circular(_u(4.0)),
          border: Border.all(color: accent.withOpacity(0.35), width: _u(0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // sender line: the bank the SMS came from, and the time it arrived
            Row(
              children: <Widget>[
                // اللوجو بصورته على بلاطة بلون البنك، والهامش جوه البلاطة. البنك
                // اللي مالوش لوجو في السجل بيرجع للحروف، فالمكان مايفضلش فاضي.
                Container(
                  padding: EdgeInsets.all(_u(0.8)),
                  decoration: BoxDecoration(
                    color: data.bankTheme.primary,
                    borderRadius: BorderRadius.circular(_u(1.2)),
                  ),
                  child: data.bankNumber == null
                      ? Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: _u(0.8),
                            vertical: _u(0.2),
                          ),
                          child: Text(
                            data.bankTheme.logoLetters,
                            style: TextStyle(
                              color: data.bankTheme.textPrimary,
                              fontSize: _u(2.6),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : BankLogo(
                          number: data.bankNumber!,
                          height: _u(5.6),
                          fallbackLetters: data.bankTheme.logoLetters,
                          fallbackColor: data.bankTheme.primary,
                        ),
                ),
                SizedBox(width: _u(1.6)),
                Expanded(
                  child: Text(
                    data.bankTheme.nameAr,
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: _u(3.2),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (data.timeText != null)
                  Text(
                    data.timeText!,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      color: const Color(0xFF9CA3AF),
                      fontSize: _u(2.6),
                    ),
                  ),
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
                    MoneyText(
                      '${transfer ? '' : (income ? '+' : '-')}${data.amountText}',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: accent,
                        fontSize: _u(7.2),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(width: _u(1.2)),
                    Text(
                      'ج.م',
                      style: TextStyle(color: accent, fontSize: _u(2.9)),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: _u(1.8)),
            _fact(
              'التاجر',
              data.merchant ?? 'مش مقروء',
              valueKey: const Key('tx-merchant'),
            ),
            // المحلل مش بيستخرج تاريخ الرسالة نفسها، فاللي معانا هو وقت تسجيل
            // الرسالة (أو تاريخها لو جت من مزامنة الصندوق). التسمية لازم تقول
            // الحقيقة دي، وتاريخ البنك نفسه ظاهر في «الرسالة الأصلية» تحت.
            _fact('التاريخ المسجّل', data.dateText ?? 'مش مقروء'),
            _fact(
              'آخر ٤ أرقام',
              data.last4 == null
                  ? (data.noAccountNumber
                        ? 'الرسالة مافهاش رقم حساب'
                        : 'مش مقروء')
                  // ذيل فيه خانة مقنّعة بيتعرض زي ما هو (X675): النقط
                  // قبله كانت هتخلي المقنّع يبان رقم مخفي تاني.
                  : (RegExp(r'^\d+$').hasMatch(data.last4!)
                        ? '•••• ${data.last4}'
                        : data.last4!),
            ),
            if (data.availableLimit != null)
              _fact(
                data.isCreditCard ? 'الحد الائتماني المتاح' : 'الرصيد المتاح',
                formatMoney(data.availableLimit!),
                money: true,
              ),
            if (data.rawText.isNotEmpty) ...<Widget>[
              SizedBox(height: _u(1.6)),
              Divider(color: const Color(0xFF2C3639), height: _u(1.2)),
              SizedBox(height: _u(1.0)),
              Text(
                'الرسالة الأصلية',
                style: TextStyle(
                  color: const Color(0xFF9CA3AF),
                  fontSize: _u(2.4),
                ),
              ),
              SizedBox(height: _u(0.8)),
              MessageBodyText(
                data.rawText,
                key: const Key('tx-raw'),
                // أربع سطور وبس، والباقي بنقط.
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: const Color(0xFFB9C1C6),
                  fontSize: _u(2.35),
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _fact(
    String label,
    String value, {
    Key? valueKey,
    bool money = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: _u(0.7)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: _u(24),
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: const Color(0xFF9CA3AF),
                fontSize: _u(2.55),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              key: valueKey,
              maxLines: 2,
              style: money
                  ? moneyStyle(
                      TextStyle(color: Colors.white, fontSize: _u(2.75)),
                    )
                  : TextStyle(color: Colors.white, fontSize: _u(2.75)),
            ),
          ),
        ],
      ),
    );
  }

  /// True when the message is mostly Arabic script, so it is laid out RTL.
}
