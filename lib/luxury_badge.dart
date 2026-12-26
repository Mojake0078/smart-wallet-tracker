// شارة «فخم» على كارت الحركة.
//
// الشارة بتتحط فوق أيقونة الفئة جوه نفس المساحة: مابتدفعش الصف ولا بتغيّر
// ارتفاع الكارت ولا مكان اسم المتجر ولا المبلغ — لو الحركة مش متعلمة فخمة
// مفيش أي حاجة بتترسم، والكارت زي ما هو بالحرف.
//
// البيانات مش من قايمة مكتوبة هنا: الشاشة بتاخد دالة `LuxuryLookup` من
// برّه، واللي بيجاوب عليها صاحب بيانات الميزانيات. لو الدالة مش موجودة
// (زي ما هو الحال على الفرع ده لحد ما مسار الميزانيات يتدمج) الشارة
// مابتظهرش خالص.
import 'package:flutter/material.dart';

/// «الحركة دي فئة فخمة؟» — الشاشة مش بتعرف الإجابة بنفسها.
typedef LuxuryLookup = bool Function(Map<String, dynamic> row);

/// لون الشارة: دهبي دافئ، بيقرا على الكارت الغامق والفاتح.
const Color kLuxuryGold = Color(0xFFD4A017);

/// شارة صغيرة على ركن الأيقونة. الحجم ثابت، والـStack هي اللي بتشيلها
/// فمابتزقش أي حاجة حواليها.
class LuxuryBadge extends StatelessWidget {
  const LuxuryBadge({super.key, this.size = 13});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: kLuxuryGold,
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.auto_awesome,
        size: size * 0.58,
        color: const Color(0xFF1B1400),
      ),
    );
  }
}
