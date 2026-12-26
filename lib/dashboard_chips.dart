// أدوات لوحة اليوم: صندوق النظام كمصدر استيراد، رسّام نقش الكارت، سطر
// المتاح، وشرائح نوع الحساب والذيل. اتقالت من lib/main.dart في بند ٥٦ مرحلة ٢
// من غير أي تغيير في السلوك.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';

import 'app_colors.dart';
import 'bank_card_theme.dart';
import 'inbox_backlog.dart';
import 'money_format.dart';
import 'sms_parser.dart';

/// صندوق الرسائل في النظام كمصدر للاستيراد. اللف هنا بس: المنطق كله في
/// inbox_backlog.dart عشان يتختبر من غير جهاز.
class SystemInboxSource implements InboxMessageSource {
  const SystemInboxSource();

  @override
  Future<List<InboxMessage>> recent({required int limit}) async {
    final List<SmsMessage> messages = await SmsQuery().querySms(
      kinds: <SmsQueryKind>[SmsQueryKind.inbox],
      count: limit,
    );
    return <InboxMessage>[
      for (final SmsMessage message in messages)
        InboxMessage(
          sender: message.address ?? '',
          body: message.body ?? '',
          receivedAt: message.date,
        ),
    ];
  }
}

/// Draws the pattern a bank's theme names, in one quiet white so it reads on
/// every gradient the table allows without touching the text contrast.
class CardPatternPainter extends CustomPainter {
  const CardPatternPainter(this.pattern);

  final CardPattern pattern;

  @override
  void paint(Canvas canvas, Size size) {
    if (pattern == CardPattern.none) return;
    final Paint paint = Paint()
      ..color = Colors.white.withOpacity(0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    switch (pattern) {
      case CardPattern.diagonalLines:
        // المسافة الأفقية 14 كانت بتدي دورة عمودية ≈ 9.9dp على 45°، فالخط
        // 1.4dp كان بيطلع 1px في مكان و2px في مكان على 2x. 20 بتدي ≈14.1dp.
        for (double x = -size.height; x < size.width; x += 20) {
          canvas.drawLine(
            Offset(x, size.height),
            Offset(x + size.height, 0),
            paint,
          );
        }
        break;
      case CardPattern.hexGrid:
        const double r = 16;
        final double h = r * 1.732;
        for (double y = -h; y < size.height + h; y += h) {
          for (double x = -r; x < size.width + r; x += r * 3) {
            final Offset c = Offset(x, y);
            final Path hex = Path();
            for (int i = 0; i < 6; i++) {
              final double a = 3.14159265 / 3 * i;
              final Offset pt = c + Offset(r * math.cos(a), r * math.sin(a));
              if (i == 0) {
                hex.moveTo(pt.dx, pt.dy);
              } else {
                hex.lineTo(pt.dx, pt.dy);
              }
            }
            hex.close();
            canvas.drawPath(hex, paint);
          }
        }
        break;
      case CardPattern.arcs:
        for (double r = 40; r < size.width * 1.4; r += 34) {
          canvas.drawCircle(
            Offset(size.width * 0.86, size.height * 0.18),
            r,
            paint,
          );
        }
        break;
      case CardPattern.dots:
        final Paint dot = Paint()..color = Colors.white.withOpacity(0.09);
        for (double y = 10; y < size.height; y += 18) {
          for (double x = 10; x < size.width; x += 18) {
            canvas.drawCircle(Offset(x, y), 1.6, dot);
          }
        }
        break;
      case CardPattern.waves:
        for (double y = 12; y < size.height; y += 26) {
          final Path wave = Path()..moveTo(0, y);
          for (double x = 0; x < size.width; x += 24) {
            wave.quadraticBezierTo(x + 6, y - 6, x + 12, y);
            wave.quadraticBezierTo(x + 18, y + 6, x + 24, y);
          }
          canvas.drawPath(wave, paint);
        }
        break;
      case CardPattern.chevron:
        for (double y = -20; y < size.height + 20; y += 26) {
          final Path chevron = Path()
            ..moveTo(0, y)
            ..lineTo(size.width / 2, y + 16)
            ..lineTo(size.width, y);
          canvas.drawPath(chevron, paint);
        }
        break;
      case CardPattern.none:
        break;
    }
  }

  @override
  bool shouldRepaint(CardPatternPainter old) => old.pattern != pattern;
}

/// «المتاح» على كارت الائتمان: الحد ناقص الرصيد.
///
/// الرقم ده محسوب ومعروض، مابيتكتبش ومابيتخزنش: لو اتخزن كان بقى رقم تالت
/// ممكن يخالف الاتنين اللي المستخدم كتبهم.
class CreditAvailableLine extends StatelessWidget {
  const CreditAvailableLine({required this.balance, required this.limit});

  final TextEditingController balance;
  final TextEditingController limit;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[balance, limit]),
      builder: (BuildContext context, Widget? _) {
        final double? owed = parseMoneyInput(balance.text);
        final double? cap = parseMoneyInput(limit.text);
        final bool ready = owed != null && cap != null;
        final double available = (cap ?? 0) - (owed ?? 0);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: <Widget>[
              Text(
                'المتاح للاستخدام',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryText(context),
                ),
              ),
              const Spacer(),
              Text(
                ready ? formatMoney(available) : 'محتاج الرقمين',
                key: const Key('account-available'),
                style: TextStyle(
                  // «محتاج الرقمين» بنفس حجم عنوانه، مش خط صغير بيتقري
                  // كسطر مقطوع تحت الزرار.
                  fontSize: ready ? 13 : 12,
                  fontWeight: ready ? FontWeight.w700 : FontWeight.w400,
                  color: !ready
                      ? AppColors.secondaryText(context)
                      : (available < 0
                            ? AppColors.debit(context)
                            : AppColors.credit(context)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// شيب نوع الحساب. كان Dropdown فيه «حساب بنكي جاري / توفير» كاختيار واحد.
class AccountTypeChip extends StatelessWidget {
  const AccountTypeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fill = selected
        ? const Color(0xFF10B981).withOpacity(0.14)
        : (dark ? Colors.white.withOpacity(0.04) : const Color(0xFFF1F5F9));
    final Color border = selected
        ? const Color(0xFF10B981).withOpacity(0.55)
        : (dark ? Colors.white.withOpacity(0.12) : const Color(0xFFE2E8F0));
    final Color text = selected
        ? (dark ? const Color(0xFF34D399) : const Color(0xFF0B7C56))
        : AppColors.secondaryText(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: text,
          ),
        ),
      ),
    );
  }
}

/// شيب كتابة حساب: النص و× للمسح. الكتابات بتتسجل فوق مربع الإدخال، والمربع
/// بيفضل سطر واحد.
class TailChip extends StatelessWidget {
  const TailChip({super.key, required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.only(left: 6, right: 12, top: 6, bottom: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withOpacity(dark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF10B981).withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: dark ? const Color(0xFF34D399) : const Color(0xFF0B7C56),
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: onRemove,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(
                Icons.close,
                size: 15,
                color: dark ? const Color(0xFF34D399) : const Color(0xFF0B7C56),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
