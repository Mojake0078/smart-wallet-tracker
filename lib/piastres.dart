/// Fixed-point money for the ledger. Pounds are an input/presentation unit;
/// SQLite stores signed integer piastres. Do not apply this codec to ratios.
library;

// Largest magnitude for which the legacy pounds-as-double presentation APIs
// can distinguish adjacent piastres after dividing by 100.
const int maxStoredPiastres = 4503599627370495;

final RegExp _decimal = RegExp(
  r'^([+-]?)(?:(\d+)(?:\.(\d*))?|\.(\d+))(?:[eE]([+-]?\d+))?$',
);
final RegExp _leadingZeros = RegExp(r'^0+');

/// Turn decimal pounds into piastres. Round once, to the nearest piastre,
/// with an exact half rounded away from zero (±0.005 becomes ±1).
/// Work on the decimal digits, not binary `pounds * 100`.
int parsePoundPiastres(String text) {
  final Match? m = _decimal.firstMatch(text);
  if (m == null) throw FormatException('Invalid monetary amount', text);
  final String fraction = m[3] ?? m[4] ?? '';
  final String digits = '${m[2] ?? '0'}$fraction'.replaceFirst(
    _leadingZeros,
    '',
  );
  if (digits.isEmpty) return 0;
  final int? power = int.tryParse(m[5] ?? '0');
  if (power == null || power > 1000) {
    throw RangeError('Amount is outside the supported ledger range');
  }
  if (power < -1000) return 0;
  final int split = digits.length + power - fraction.length + 2;
  if (split > 16) {
    throw RangeError('Amount is outside the supported ledger range');
  }
  if (split < 0) return 0;
  final String whole = split == 0
      ? '0'
      : split <= digits.length
      ? digits.substring(0, split)
      : digits.padRight(split, '0');
  int result = int.parse(whole);
  if (split < digits.length && digits.codeUnitAt(split) >= 53) {
    result++;
  }
  if (result > maxStoredPiastres) {
    throw RangeError('Amount is outside the supported ledger range');
  }
  return m[1] == '-' ? -result : result;
}

/// For legacy pounds APIs and SQLite REAL values, use the shortest decimal
/// round-trip representation, which preserves normal decimal half-cent ties.
int piastresFromPounds(num pounds) {
  // Almost every caller already has a cent-exact presentation amount. The
  // equality guard ignores floating approximations of half-cent input.
  if (pounds.isFinite && pounds.abs() <= maxStoredPiastres / 100) {
    final int cents = (pounds * 100).round();
    if (poundsFromPiastres(cents) == pounds) return cents;
  }
  return parsePoundPiastres(pounds.toString());
}

int? nullablePiastresFromPounds(num? pounds) =>
    pounds == null ? null : piastresFromPounds(pounds);

double poundsFromPiastres(int piastres) => piastres / 100;

int rowPoundsToPiastres(Object? pounds) =>
    pounds == null ? 0 : piastresFromPounds(pounds as num);

/// Exact sum of values that crossed a legacy pounds presentation boundary.
double sumPounds(Iterable<num> pounds) => poundsFromPiastres(
  pounds.fold<int>(
    0,
    (int total, num value) => total + piastresFromPounds(value),
  ),
);
