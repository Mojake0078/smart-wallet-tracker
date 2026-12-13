// اتجاه نص الرسالة الأصلية.
//
// الرسالة البنكية بتتكتب عربي أو إنجليزي، وبتتعرض جوه شاشة عربية. لو السطر
// كله إنجليزي واتحط في فقرة RTL، النقطة اللي في آخر الجملة بتقفز لأول السطر
// من الشمال: «.No amount was charged». الحل مش خاص بشاشة واحدة: اتجاه الفقرة
// بيتحدد من النص نفسه، وكل مكان بيعرض نص رسالة بيعدّي من هنا.
import 'package:flutter/material.dart';

/// أول حرف له اتجاه في [text] هو اللي بيحدد اتجاه الفقرة، زي ما يونيكود
/// بتحدده (first strong character). الأرقام والمسافات والعلامات مش حروف
/// اتجاه، فبتتخطى.
///
/// لو النص كله أرقام ورموز من غير أي حرف، بيرجع RTL: التطبيق عربي، والسطر
/// اللي مالوش اتجاه يتعرض مع واجهته.
TextDirection directionOfText(String text) {
  for (final int rune in text.runes) {
    if (_isRtlRune(rune)) return TextDirection.rtl;
    if (_isLtrRune(rune)) return TextDirection.ltr;
  }
  return TextDirection.rtl;
}

bool _isRtlRune(int rune) =>
    (rune >= 0x0590 && rune <= 0x08FF) || // عبري، عربي، سرياني، ثنا
    (rune >= 0xFB1D && rune <= 0xFDFF) || // صور الحروف العربية (أ)
    (rune >= 0xFE70 && rune <= 0xFEFF); // صور الحروف العربية (ب)

bool _isLtrRune(int rune) =>
    (rune >= 0x41 && rune <= 0x5A) || // A-Z
    (rune >= 0x61 && rune <= 0x7A) || // a-z
    (rune >= 0x00C0 && rune <= 0x024F) || // لاتيني بعلامات
    (rune >= 0x0370 && rune <= 0x04FF); // يوناني وكيريلي

/// نص رسالة أصلية، باتجاهه الصح.
///
/// [selectable] لما المستخدم محتاج ينسخ النص (شاشة المراجعة).
class MessageBodyText extends StatelessWidget {
  const MessageBodyText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.selectable = false,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final TextDirection direction = directionOfText(text);
    if (selectable) {
      return SelectableText(
        text,
        textDirection: direction,
        textAlign: TextAlign.start,
        maxLines: maxLines,
        style: style,
      );
    }
    return Text(
      text,
      textDirection: direction,
      textAlign: TextAlign.start,
      maxLines: maxLines,
      overflow: overflow,
      style: style,
    );
  }
}
