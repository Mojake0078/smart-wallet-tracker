// آلة حاسبة خانة المبلغ.
//
// المستخدم بيكتب في خانة المبلغ زي ما بيكتب في الآلة الحاسبة: «١٢٠+٣٥»،
// «1200*0.14»، «(٥٠٠-٨٠)/٢». الملف ده بيقرا التعبير ويرجّع الناتج، وكل رسالة
// فشل عربية وبتقول السبب بدل ما الخانة تفضل ساكتة.
//
// الأرقام العربية والفاصلة العشرية العربية بتتحوّل بنفس دالة التطبيق
// (`normalizeDigits`)، فمفيش تحويل تاني بيتكتب هنا.
library;

import '../../digits.dart';

/// نتيجة قراية اللي في خانة المبلغ.
class AmountExpression {
  const AmountExpression.value(this.value, {required this.isExpression})
    : reason = null;

  const AmountExpression.rejected(this.reason, {required this.isExpression})
    : value = null;

  /// الناتج مقرّب لقرشين، أو null لو التعبير مش مفهوم.
  final double? value;

  /// سبب عربي لما التعبير مايتقريش.
  final String? reason;

  /// هل اللي مكتوب فيه عملية حسابية، ولا رقم عادي.
  final bool isExpression;

  bool get ok => value != null;
}

const String kAmountEmptyReason = 'اكتب المبلغ';
const String kAmountTooLongReason = 'التعبير طويل أوي';
const String kAmountIncompleteReason = 'التعبير ناقص — فيه علامة من غير رقم';
const String kAmountOpenParenReason = 'فيه قوس مفتوح مش مقفول';
const String kAmountCloseParenReason = 'فيه قوس مقفول من غير فتح';
const String kAmountDivideByZeroReason = 'القسمة على صفر مش ممكنة';
const String kAmountHugeReason = 'الناتج كبير أوي';
const String kAmountNotPositiveReason = 'المبلغ لازم يكون أكبر من صفر';

/// «فيه حاجة في التعبير مش رقم ولا علامة حساب» + الحاجة نفسها.
String amountUnknownCharacterReason(String text) =>
    'الآلة الحاسبة مش فاهمة «$text»';

/// بيقرا [raw] ويرجّع الناتج أو السبب.
AmountExpression readAmountExpression(String raw) {
  final String text = _normalize(raw);
  if (text.isEmpty) {
    return const AmountExpression.rejected(
      kAmountEmptyReason,
      isExpression: false,
    );
  }
  if (text.length > 120) {
    return const AmountExpression.rejected(
      kAmountTooLongReason,
      isExpression: false,
    );
  }
  final bool expression = _operator.hasMatch(text);
  try {
    final double value = _Calculator(text).parse();
    if (!value.isFinite) {
      return AmountExpression.rejected(
        kAmountHugeReason,
        isExpression: expression,
      );
    }
    return AmountExpression.value(_round2(value), isExpression: expression);
  } on _CalcError catch (error) {
    return AmountExpression.rejected(error.message, isExpression: expression);
  }
}

/// الناتج زي ما بيتكتب تاني في الخانة: من غير فاصلة آلاف، ومن غير أصفار زيادة.
String plainAmountText(double value) {
  final String fixed = value.toStringAsFixed(2);
  return fixed.endsWith('.00') ? fixed.substring(0, fixed.length - 3) : fixed;
}

final RegExp _operator = RegExp(r'[+\-*/()×÷−–]');
final RegExp _numberChar = RegExp(r'[0-9.]');

String _normalize(String raw) {
  String text = normalizeDigits(raw);
  text = text
      .replaceAll('×', '*')
      .replaceAll('÷', '/')
      .replaceAll('−', '-')
      .replaceAll('–', '-');
  // فاصلة الآلاف والمسافات مالهاش معنى حسابي، و«١٬٢٠٠» لازم تبقى 1200.
  return text.replaceAll(RegExp(r'[,\u066C\u00A0\s]'), '');
}

double _round2(double value) => (value * 100).roundToDouble() / 100;

class _CalcError implements Exception {
  const _CalcError(this.message);

  final String message;
}

/// محلّل تعبير حسابي بسيط: جمع وطرح، ضرب وقسمة، أقواس، وسالب.
class _Calculator {
  _Calculator(this.src);

  final String src;
  int _i = 0;

  double parse() {
    final double value = _expression();
    if (_i < src.length) {
      // قوس مقفول لوحده مالوش فتح، وده خطأ مختلف عن حرف غريب.
      if (src[_i] == ')') throw const _CalcError(kAmountCloseParenReason);
      throw _CalcError(amountUnknownCharacterReason(src.substring(_i)));
    }
    return value;
  }

  double _expression() {
    double value = _term();
    while (_i < src.length && (src[_i] == '+' || src[_i] == '-')) {
      final String op = src[_i++];
      final double right = _term();
      value = op == '+' ? value + right : value - right;
    }
    return value;
  }

  double _term() {
    double value = _factor();
    while (_i < src.length && (src[_i] == '*' || src[_i] == '/')) {
      final String op = src[_i++];
      final double right = _factor();
      if (op == '/' && right == 0) {
        throw const _CalcError(kAmountDivideByZeroReason);
      }
      value = op == '*' ? value * right : value / right;
    }
    return value;
  }

  double _factor() {
    if (_i >= src.length) throw const _CalcError(kAmountIncompleteReason);
    final String ch = src[_i];
    if (ch == '-') {
      _i++;
      return -_factor();
    }
    if (ch == '+') {
      _i++;
      return _factor();
    }
    if (ch == '(') {
      _i++;
      final double value = _expression();
      if (_i >= src.length || src[_i] != ')') {
        throw const _CalcError(kAmountOpenParenReason);
      }
      _i++;
      return value;
    }
    if (ch == ')') throw const _CalcError(kAmountCloseParenReason);
    return _number();
  }

  double _number() {
    final int start = _i;
    while (_i < src.length && _numberChar.hasMatch(src[_i])) {
      _i++;
    }
    if (_i == start) {
      throw _CalcError(amountUnknownCharacterReason(src.substring(_i)));
    }
    final String text = src.substring(start, _i);
    final double? value = double.tryParse(text);
    if (value == null) throw _CalcError(amountUnknownCharacterReason(text));
    return value;
  }
}
