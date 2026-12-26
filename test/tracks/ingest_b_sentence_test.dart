// البند ٨: تسجيل مصروف من جملة واحدة مكتوبة أو مقولة.
//
// اللي بيتحاسب: المحلّل بيطلع مبلغ ومتجر وتصنيف وتاريخ من كلام مصري عادي،
// والأرقام الهندية بتتحوّل، والجملة اللي ناقصة بترجع ناقصة (عشان تروح
// المراجعة) بدل ما تتخمّن.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/draft.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/sentence_parser.dart';

final DateTime _now = DateTime(2026, 12, 17, 15, 30);

IngestDraft _parse(String text) => parseExpenseSentence(text, now: _now);

void main() {
  group('جملة فيها كل حاجة', () {
    test('«صرفت ٥٠ على القهوة»: مبلغ ومتجر وتصنيف', () {
      final IngestDraft draft = _parse('صرفت ٥٠ على القهوة');
      expect(draft.amount, 50);
      expect(draft.title, 'القهوة');
      expect(draft.categoryId, 'coffee');
      expect(draft.type, 'debit');
      expect(draft.ready, isTrue);
      expect(draft.problems, isEmpty);
      expect(draft.date, DateTime(2026, 12, 17));
    });

    test('أرقام لاتينية وعملة و«امبارح»', () {
      final IngestDraft draft = _parse('دفعت 1,240.50 جنيه في المطعم امبارح');
      expect(draft.amount, 1240.50);
      expect(draft.title, 'المطعم');
      expect(draft.categoryId, 'restaurants');
      expect(draft.date, DateTime(2026, 12, 16));
      expect(draft.ready, isTrue);
    });

    test('المتجر بعد «على» بيتقطع عند كلمة الوقت', () {
      final IngestDraft draft = _parse(
        'صرفت 80 جنيه على بنزين العربية النهاردة',
      );
      expect(draft.amount, 80);
      expect(draft.title, 'بنزين العربية');
      expect(draft.categoryId, 'fuel');
      expect(draft.date, DateTime(2026, 12, 17));
    });

    test('الدخل اتجاهه دخل مش مصروف', () {
      final IngestDraft draft = _parse('استلمت ٥٠٠٠ جنيه راتب');
      expect(draft.amount, 5000);
      expect(draft.type, 'credit');
      expect(draft.categoryId, 'salary');
    });

    test('تاريخ مكتوب بأرقام اليوم/الشهر/السنة', () {
      final IngestDraft draft = _parse('صرفت 200 على الصيدلية 10/12/2026');
      expect(draft.amount, 200);
      expect(draft.categoryId, 'pharmacy');
      expect(draft.date, DateTime(2026, 12, 10));
    });
  });

  group('جملة ناقصة بترجع ناقصة', () {
    test('من غير مبلغ: مفيش تخمين للمبلغ', () {
      final IngestDraft draft = _parse('صرفت على القهوة');
      expect(draft.amount, isNull);
      expect(draft.problems, contains('المبلغ مش واضح في الجملة'));
      expect(draft.ready, isFalse);
    });

    test('من غير مكان: المتجر فاضي والمسودة مش جاهزة', () {
      final IngestDraft draft = _parse('صرفت 120');
      expect(draft.amount, 120);
      expect(draft.ready, isFalse);
      expect(draft.problems, isNotEmpty);
    });

    test('رقم مش مبلغ مش بيتقري مبلغ: رقم أتوبيس', () {
      final IngestDraft draft = _parse('ركبت الأتوبيس 970');
      expect(draft.amount, isNull);
      expect(draft.ready, isFalse);
    });

    test('تاريخ مستحيل ما بيتصلّحش بالتخمين', () {
      final IngestDraft draft = _parse('صرفت 60 على القهوة 32/13/2026');
      expect(draft.amount, 60);
      expect(draft.date, DateTime(2026, 12, 17));
    });

    test('نص فاضي', () {
      final IngestDraft draft = _parse('');
      expect(draft.amount, isNull);
      expect(draft.ready, isFalse);
      expect(draft.source, IngestSource.sentence);
    });
  });

  test('النص الأصلي بيتحفظ زي ما اتقال', () {
    const String raw = 'صرفت ٧٥ جنيه على الكافيه';
    expect(_parse(raw).rawText, raw);
  });
}
