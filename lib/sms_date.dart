// The date inside a bank SMS, read without trusting it. New file; lib/main.dart
// is untouched.
//
// A message can carry a date that is impossible (31/02), out of range
// (99/99/9999) or absurd (year 275760). Rolling those over into a real date
// puts the transaction in a wrong month, and a dashboard that then groups by
// month can walk an unbounded range. This reader answers null instead: the
// message keeps its amount and is booked with the receive time, which is a
// visible, correctable state rather than a silently wrong month.

import 'sms_reader_v2.dart';

class SmsDate {
  static const int minYear = 2000;
  static const int maxYear = 2100;

  static const Map<String, int> _months = <String, int>{
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  // 2026-12-10 (year first, so it can never be read as day/month)
  static final RegExp _yearFirst = RegExp(r'(?<!\d)(\d{4})-(\d{1,2})-(\d{1,2})(?!\d)');

  // 10/12/2026, 10-12-26, 10.12.2026
  static final RegExp _dayFirst = RegExp(r'(?<!\d)(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})(?!\d)');

  // 10-DEC-2026
  static final RegExp _named = RegExp(r'(?<!\d)(\d{1,2})[-\s]([A-Za-z]{3,9})[-\s](\d{2,4})(?!\d)');

  static DateTime? extract(String body) {
    final text = SmsReaderV2.normalize(body);

    final yearFirst = _yearFirst.firstMatch(text);
    if (yearFirst != null) {
      return _build(
        int.parse(yearFirst.group(1)!),
        int.parse(yearFirst.group(2)!),
        int.parse(yearFirst.group(3)!),
      );
    }

    final named = _named.firstMatch(text);
    if (named != null) {
      final month = _months[named.group(2)!.toLowerCase()];
      if (month != null) {
        return _build(_year(named.group(3)!), month, int.parse(named.group(1)!));
      }
    }

    final dayFirst = _dayFirst.firstMatch(text);
    if (dayFirst != null) {
      // dd/MM/yyyy is what every Egyptian bank writes. The day-first reading is
      // the only one tried; a message that really is MM/dd is reported null
      // when the first number cannot be a day.
      return _build(
        _year(dayFirst.group(3)!),
        int.parse(dayFirst.group(2)!),
        int.parse(dayFirst.group(1)!),
      );
    }
    return null;
  }

  static int _year(String raw) {
    final value = int.parse(raw);
    if (raw.length <= 2) return value <= 79 ? 2000 + value : 1900 + value;
    return value;
  }

  static DateTime? _build(int year, int month, int day) {
    if (year < minYear || year > maxYear) return null;
    if (month < 1 || month > 12) return null;
    if (day < 1 || day > 31) return null;
    final candidate = DateTime(year, month, day);
    // DateTime rolls 31/02 over into March; a rolled date is not the date in
    // the message.
    if (candidate.year != year || candidate.month != month || candidate.day != day) {
      return null;
    }
    return candidate;
  }
}
