// قراءة التاريخ اللي المستخدم بيكتبه بإيده.
//
// اللي بيتحاسب: الترتيبين المقبولين، الأرقام العربية، إن اللي مش تاريخ
// يترفض بدل ما يتظبّط في السر، وإن الحالة الملتبسة تتقال مش تتخمّن.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/date_display.dart';

void main() {
  test('عرض التاريخ بالعربي', () {
    expect(formatDay(DateTime(2026, 12, 17)), '17 ديسمبر 2026');
    expect(formatDayTime(DateTime(2026, 12, 17, 21, 14)),
        '17 ديسمبر 2026 · 21:14');
    expect(formatMonth(DateTime(2026, 12, 1)), 'ديسمبر 2026');
    expect(formatTime(DateTime(2026, 12, 17, 9, 5)), '09:05');
  });

  test('يوم/شهر/سنة', () {
    final TypedDay parsed = parseTypedDay('17/12/2026');
    expect(parsed.isOk, isTrue);
    expect(parsed.date, DateTime(2026, 12, 17));
  });

  test('سنة/شهر/يوم', () {
    final TypedDay parsed = parseTypedDay('2026-12-05');
    expect(parsed.isOk, isTrue);
    expect(parsed.date, DateTime(2026, 12, 5));
  });

  test('فاصل نقطة أو مسافة', () {
    expect(parseTypedDay('5.12.2026').date, DateTime(2026, 12, 5));
    expect(parseTypedDay('5 12 2026').date, DateTime(2026, 12, 5));
  });

  test('أرقام عربية بتتقري', () {
    expect(parseTypedDay('١٧/١٢/٢٠٢٦').date, DateTime(2026, 12, 17));
  });

  test('الملتبس بيتقال مش بيتخمّن', () {
    // 12/13 ينفع شهر/يوم بس، لكن ده مش ترتيب بنقبله على طول.
    final TypedDay parsed = parseTypedDay('12/13/2026');
    expect(parsed.isOk, isFalse);
    expect(parsed.problem, contains('مش واضح'));
  });

  test('يوم مش موجود في التقويم بيترفض', () {
    final TypedDay parsed = parseTypedDay('31/02/2026');
    expect(parsed.isOk, isFalse);
    expect(parsed.problem, contains('التقويم'));
  });

  test('اللي مش تاريخ خالص بيترفض', () {
    expect(parseTypedDay('').isOk, isFalse);
    expect(parseTypedDay('بكرة').isOk, isFalse);
    expect(parseTypedDay('17/12').isOk, isFalse);
  });
}
