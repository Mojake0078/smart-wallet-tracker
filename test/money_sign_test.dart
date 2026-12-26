// إشارة المبلغ: مكانها، ونوعها، والصفر.
//
// العيب اللي الاختبار ده بيقفل: الإشارة كانت بتتبني في أول النص، بس جوه فقرة
// RTL الحرف المحايد بينزل يمين الرقم، فالمستخدم بيقرا «4,851- ج.م» بدل
// «−4,851.00 ج.م». والحل عزل LTR (LRI U+2066 … PDI U+2069) حوالين المبلغ.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';

const String lri = '\u2066';
const String pdi = '\u2069';
const String minus = '\u2212';

void main() {
  group('formatMoney — الإشارة', () {
    test('موجب مع showPlus: + قدام الرقم، والكل جوه عزل LTR', () {
      expect(formatMoney(15000, showPlus: true), '$lri+15,000.00$pdi ج.م');
    });

    test('سالب: U+2212 مش hyphen، وقدام الرقم جوه العزل', () {
      final String text = formatMoney(-4851);
      expect(text, '$lri${minus}4,851.00$pdi ج.م');
      expect(
        text.contains('-'),
        isFalse,
        reason: 'hyphen (U+002D) ممنوع في المبالغ',
      );
    });

    test('صفر: مفيش إشارة حتى مع showPlus', () {
      expect(formatMoney(0, showPlus: true), '0.00 ج.م');
      expect(formatMoney(-0.0, showPlus: true), '0.00 ج.م');
    });

    test('مبلغ كبير: الفواصل في مكانها والعزل حواليه', () {
      expect(formatMoney(-2000000), '$lri${minus}2,000,000.00$pdi ج.م');
    });

    test('بدون عملة: العزل بس، من غير «ج.م»', () {
      expect(formatMoney(-62, withCurrency: false), '$lri${minus}62.00$pdi');
    });

    test('من غير إشارة مطلوبة: مفيش عزل ولا إشارة', () {
      expect(formatMoney(15000), '15,000.00 ج.م');
    });
  });

  group('formatPiastres — نفس القواعد على العدد الصحيح', () {
    test('سالب', () {
      expect(formatPiastres(-485100), '$lri${minus}4,851.00$pdi ج.م');
    });

    test('صفر', () {
      expect(formatPiastres(0, showPlus: true), '0.00 ج.م');
    });

    test('موجب بلا كسور', () {
      expect(
        formatPiastres(1500000, decimals: false, showPlus: true),
        '$lri+15,000$pdi ج.م',
      );
    });
  });

  test('العزل مقفول: كل مبلغ فيه إشارة بيبدأ LRI وبيقفل PDI', () {
    for (final String text in <String>[
      formatMoney(-1),
      formatMoney(1, showPlus: true),
      formatPiastres(-1),
      formatPiastres(1, showPlus: true),
    ]) {
      expect(text.startsWith(lri), isTrue, reason: text);
      expect(text.contains(pdi), isTrue, reason: text);
      expect(text.indexOf(lri), lessThan(text.indexOf(pdi)), reason: text);
    }
  });
}
