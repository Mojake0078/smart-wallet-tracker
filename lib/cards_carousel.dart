// كاروسيل كروت الحسابات وسطح الكارت. اتقالوا من lib/main.dart في بند ٥٦
// مرحلة ٧ كودجت مستقلة بباراميترات صريحة بدل ما يقرأوا حقول الـState.
import 'package:flutter/material.dart';

import 'account_types.dart';
import 'app_colors.dart';
import 'bank_card_theme.dart';
import 'bank_directory.dart';
import 'bank_logo.dart';
import 'card_chip.dart';
import 'dashboard_chips.dart';
import 'money_format.dart';

class CardsCarousel extends StatelessWidget {
  const CardsCarousel({
    super.key,
    required this.cards,
    required this.currentIndex,
    required this.onIndexChanged,
    required this.onDelete,
    required this.onOpenAccount,
    required this.onEditAccount,
  });

  final List<Map<String, dynamic>> cards;
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final ValueChanged<Map<String, dynamic>> onDelete;
  final ValueChanged<Map<String, dynamic>> onOpenAccount;
  final ValueChanged<Map<String, dynamic>> onEditAccount;

  @override
  Widget build(BuildContext context) {
  final int index = currentIndex.clamp(0, cards.length - 1);
  final Map<String, dynamic> card = cards[index];
  final Map<String, dynamic>? next = index + 1 < cards.length
      ? cards[index + 1]
      : null;
  void go(int delta) {
    final int target = (index + delta).clamp(0, cards.length - 1);
    if (target != index) onIndexChanged(target);
  }

  return Column(
    children: <Widget>[
      // الكارت اللي لسه مالهوش حد ائتماني بيقول كده هنا، والضغط بيفتح
      // التعديل على الخانة دي بالظبط. السطر بيختفي أول ما الحد يتسجل.
      if (needsCreditLimit(card))
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: TextButton.icon(
            key: const Key('card-needs-limit'),
            onPressed: () =>
                onEditAccount(card),
            icon: const Icon(Icons.error_outline, size: 16),
            label: const Text('حدد الحد الائتماني'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.debit(context),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ),
      SizedBox(
        height: 218,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // كارت الائتمان بيفتح شاشة البطاقة كحساب. البطاقات المدينة
          // والمحافظ مالهاش الشاشة دي، فالنقرة عليهم مابتفتحش حاجة.
          onTap: () {
            if (card['account_type'].toString() == 'credit_card') {
              onOpenAccount(card);
            }
          },
          onHorizontalDragEnd: (DragEndDetails details) {
            final double v = details.primaryVelocity ?? 0;
            if (v < -120) {
              go(1);
            } else if (v > 120) {
              go(-1);
            }
          },
          child: Stack(
            children: <Widget>[
              // اللي بعدها ورا الكارت بالكامل، والكارت الحالي بيتزحزح
              // 34px فبيبان منها طرف واحد نضيف.
              if (next != null)
                Positioned.fill(
                  child: CardSurface(
  card: next,
  theme: _themeFor(next),
  shadow: false,
  bare: true,
),
                ),
              Positioned(
                top: 0,
                bottom: 0,
                left: next == null ? 0 : 34,
                right: 0,
                // الضغط المطوّل على الكارت بيفتح نفس تأكيد الحذف اللي أيقونة
                // الحذف في قائمة الحسابات بتفتحه. الجيستشر ده جوه واحد تاني
                // بيسحب أفقي: الضغط المطوّل بيكسب الـarena بعد ما الـ500ms
                // يعدّوا والصباع ساكن، والسحب بيكسب لما الصباع يتحرك، فالاتنين
                // بيعيشوا مع بعض. (الاختبار في test/home_card_long_press_test.dart
                // بيثبت الاتنين.)
                child: GestureDetector(
                  key: const Key('home-card-front'),
                  behavior: HitTestBehavior.opaque,
                  onLongPress: () => onDelete(card),
                  child: CardSurface(card: card, theme: _themeFor(card)),
                ),
              ),
            ],
          ),
        ),
      ),
      if (cards.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              for (var i = 0; i < cards.length; i++)
                GestureDetector(
                  onTap: () => onIndexChanged(i),
                  child: Container(
                    width: i == index ? 18 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == index
                          ? const Color(0xFF10B981)
                          : AppColors.secondaryText(context)
                                .withOpacity(0.35),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
            ],
          ),
        ),
      // التلميح عايش جنب اللي بيعمله. كان قبل كده بره الكاروسيل، والهاندلر
      // اللي بيتكلم عنه كان في كارت مش مستخدم — فالوعد فضل على الشاشة
      // والضغط المطوّل مش موجود.
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          'اضغط مطوّل على البطاقة لحذفها، أو على أيقونة الحذف في قائمة الحسابات.',
          key: const Key('home-card-hint'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.secondaryText(context),
            fontSize: 11,
          ),
        ),
      ),
    ],
  );
  }
}

class CardSurface extends StatelessWidget {
  const CardSurface({
    super.key,
    required this.card,
    required this.theme,
    this.shadow = true,
    this.bare = false,
  });

  final Map<String, dynamic> card;
  final BankCardTheme theme;
  final bool shadow;
  final bool bare;

  @override
  Widget build(BuildContext context) {
  final String bankName = card['bank_name'].toString();
  final bool isCredit = card['account_type'] == 'credit_card';
  // كارت جاي من 1.7.1 لسه مالوش حد: الرقم المخزّن هو «الحد المتاح» اللي
  // الرسالة كتبته، مش المديونية. ما ينفعش يتعرض تحت اسم «المستحق».
  final bool legacyAvailable =
      ((card['legacy_available'] as num?)?.toInt() ?? 0) == 1;
  final double cardBalance = (card['balance'] as num).toDouble();
  final List<Color> gradientColors = <Color>[theme.primary, theme.secondary];
  return Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: gradientColors,
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      borderRadius: BorderRadius.circular(22),
      boxShadow: shadow
          ? [
              BoxShadow(
                color: gradientColors[0].withOpacity(0.45),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ]
          : null,
    ),
    // الـpattern جزء من هوية البنك في الثيم، ومكانه سطح الكارت مش الأيقونة.
    // الـClipRRect عشان الرسم ما يطلعش بره الاستدارة، والـIgnorePointer عشان
    // ما يبلعش أي لمسة موجّهة للكارت. الكارت اللي ورا (bare) بياخده كمان:
    // طرفه اللي بيبان جزء من كارت.
    child: ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: CardPatternPainter(theme.pattern)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: bare
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          // اللوجو في ركن البطاقة، والاسم جنبه، والشريحة على الطرف التاني.
                          _bankLogoSquare(context, bankName, size: 34),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // الاسم الطويل بيصغر بدل ما يتقص: «البنك التجاري الدولي»
                                // بياخد 194dp على 320dp وكارت معاه بلاطة ولوجو، فالقص
                                // كان بيخلّي الاسم «البنك التجا…». FittedBox بيحافظ على
                                // سطر واحد وبيمنع القص في أي مقاس خط.
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    bankDisplayName(bankName),
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                // «محفظة إلكترونية» كانت بتتقص على ٣٢٠ لأن جنبها لوجو
                                // وشريحة الاتصال. بتصغر بدل ما تتقص، زي اسم البنك فوقها.
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    _getCardTypeLabel(
                                      '${card['account_type']}',
                                    ),
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // الشريحة اتشالت: تفاصيلها (سبع خطوط تلامس) مش بتترسم صح على
                          // 2x، وكتلة ذهبية تانية جانب المبلغ بتزاحمه. الاتصال اللاتلامسي
                          // لوحده على الطرف، واللوجو على اليمين، والاسم في النص.
                          const ContactlessGlyph(size: 22),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // الكارت كان بيكتب الرصيد «الحد الائتماني المتاح»، وده كان
                          // بيناقض تنبيه «حدد الحد الائتماني» فوقه: سطر بيقول الحد مش
                          // مسجّل، وسطر تاني بيسمّي رقم الحد. الرقم اللي على الكارت هو
                          // الرصيد (المديونية)، فبيتسمّى باسمه، والحد بيتكتب في سطر
                          // لوحده لما يكون مسجّل فعلاً.
                          Text(
                            // رصيد سالب على الكارت مش خطأ: المتاح بقى أكتر من الحد، يعني
                            // عليه فلوس له هو. بيتسمّى باسمه بدل «المستحق» بالسالب.
                            !isCredit
                                ? 'رصيد الحساب'
                                : (legacyAvailable
                                      ? 'الحد الائتماني المتاح'
                                      : (cardBalance < 0
                                            ? 'رصيد دائن على الكارت'
                                            : 'المستحق على الكارت')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            // أبيض صريح مش 70%: على خطوط النقشة الأبيض70 بينزل لـ3.86:1،
                            // والأبيض الصريح 5.98:1 — والاتنين على 11px.
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: MoneyText(
                              formatMoney(card['balance'] as num),
                              textDirection: TextDirection.ltr,
                              maxLines: 1,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 26,
                                height: 1.1,
                              ),
                            ),
                          ),
                          // الحد الائتماني المسجّل بيظهر في سطر لوحده تحت الرصيد، عشان
                          // يبان الفرق بين «المستحق» و«الحد».
                          if (isCredit &&
                              card['credit_limit'] != null) ...<Widget>[
                            const SizedBox(height: 2),
                            Text(
                              'الحد الائتماني ${formatMoney(card['credit_limit'] as num)}',
                              key: const Key('card-credit-limit-line'),
                              textDirection: TextDirection.rtl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ],
                      ),
                      Row(
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                '****  ****  ****  ${card['last4']}',
                                textDirection: TextDirection.ltr,
                                maxLines: 1,
                                style: const TextStyle(
                                  color: Colors.white,
                                  letterSpacing: 2,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'صالحة حتى',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            '12/28',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    ),
  );
  }

  Widget _bankLogoSquare(
    BuildContext context,
    String bankName, {
    double size = 34,
  }) {
  // البادّة كانت 3dp ونصف قطر الاستدارة 0.28×34 = 9.5dp، فقوس الزاوية
  // (9.5×(1-1/√2) ≈ 2.8dp) كان بياكل البادّة كلها في الأربع أركان: شريط
  // CIB الأزرق كان بيلزق في الحد وحيطة الحرف C كانت بتتقص. البادّة بقت
  // 4dp والاستدارة 0.22×34 = 7.5dp، فالقوس 2.2dp وبيفضل 1.8dp فاضي.
  // والأبيض بقى 92% بدل 100% عشان ما يبقاش بلوك أبيض بيزاحم المبلغ.
  return Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: bankLogoPlateColor(
        bankNumberFor(bankName),
        dark: Theme.of(context).brightness == Brightness.dark,
      ),
      borderRadius: BorderRadius.circular(size * 0.22),
    ),
    child: BankLogoBadge(
      number: bankNumberFor(bankName),
      monogram: bankMonogram(bankName),
      arabicName: bankName,
      size: size - 8,
    ),
  );
  }
}

String _getCardTypeLabel(String type) {
  switch (type) {
    case 'credit_card':
      return 'بطاقة ائتمان Titanium';
    case 'debit_card':
      return 'بطاقة خصم مباشر Platinum';
    case 'wallet':
      return 'محفظة إلكترونية';
    case 'bank_current':
      return 'حساب جاري';
    case 'bank_savings':
      return 'حساب توفير';
    default:
      return 'حساب بنكي';
  }
}

BankCardTheme _themeFor(Map<String, dynamic> card) => cardThemeFor(
  bankThemeIdFor((card['bank_name'] ?? '').toString()),
);
