/// Formats visible wallet amounts without changing stored or exported values.
String formatWalletAmount(num amount, {int decimals = 2}) {
  final fixed = amount.toStringAsFixed(decimals);
  if (!amount.isFinite) return fixed;
  // Dart prints exponential notation above its fixed-point range.
  if (fixed.contains('e')) return fixed;
  final dot = fixed.indexOf('.');
  final whole = dot < 0 ? fixed : fixed.substring(0, dot);
  final suffix = dot < 0 ? '' : fixed.substring(dot);
  final start = whole.startsWith('-') ? 1 : 0;
  final result = StringBuffer(start == 1 ? '-' : '');
  for (var i = start; i < whole.length; i++) {
    if (i > start && (whole.length - i) % 3 == 0) result.write(',');
    result.write(whole[i]);
  }
  return '$result$suffix';
}
