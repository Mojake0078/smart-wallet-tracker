// البند ٧: صورة الفاتورة وقراءة الإجمالي والمتجر والتاريخ منها.
//
// اللي بيتحاسب هنا هو قراءة النص بعد ما يتقرا من الصورة (OCR): المبلغ من سطر
// الإجمالي مش من أول رقم في الفاتورة، والمتجر من أول سطر، والتاريخ لو مكتوب.
// الفاتورة اللي فيها أكتر من إجمالي أو مفيش إجمالي خالص بترجع مش جاهزة، عشان
// تروح المراجعة بدل ما رقم غلط يتحفظ.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/draft.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/invoice_parser.dart';

final DateTime _now = DateTime(2026, 12, 17, 15, 30);

IngestDraft _parse(String text) => parseInvoiceText(text, now: _now);

void main() {
  test('فاتورة عربية: الإجمالي من سطره، والمتجر من أول سطر', () {
    final IngestDraft draft = _parse('''
سوبر ماركت النور
شارع الهرم - الجيزة
فاتورة ضريبية
الاجمالي 250.00
نقدي 300.00
الباقي 50.00
10/12/2026''');
    expect(draft.amount, 250);
    expect(draft.title, 'سوبر ماركت النور');
    expect(draft.categoryId, 'food');
    expect(draft.date, DateTime(2026, 12, 10));
    expect(draft.type, 'debit');
    expect(draft.ready, isTrue);
  });

  test('فاتورة إنجليزية بأرقام فيها فاصلة آلاف', () {
    final IngestDraft draft = _parse('''
CARREFOUR EGYPT
VAT 12.00
TOTAL 1,240.50
17/12/2026''');
    expect(draft.amount, 1240.50);
    expect(draft.title, 'CARREFOUR EGYPT');
    expect(draft.date, DateTime(2026, 12, 17));
    expect(draft.ready, isTrue);
  });

  test('أرقام هندية من صورة فاتورة', () {
    final IngestDraft draft = _parse('''
صيدلية العزبي
الاجمالي ١٢٥٫٥٠''');
    expect(draft.amount, 125.50);
    expect(draft.categoryId, 'pharmacy');
  });

  test('الإجمالي اللي على السطر اللي بعده', () {
    final IngestDraft draft = _parse('''
مطعم الشرق
الاجمالي
340.00''');
    expect(draft.amount, 340);
    expect(draft.categoryId, 'restaurants');
  });

  test('فاتورة فيها إجماليين: الأخير هو النهائي، ومش جاهزة للمراجعة', () {
    final IngestDraft draft = _parse('''
مطعم الشرق
الاجمالي 200.00
الاجمالي بعد الضريبة 240.00''');
    expect(draft.amount, 240);
    expect(draft.ready, isFalse);
  });

  test('فاتورة مفيهاش سطر إجمالي: مش جاهزة', () {
    final IngestDraft draft = _parse('''
صيدلية العزبي
100.00
50.00''');
    expect(draft.amount, 100);
    expect(draft.ready, isFalse);
  });

  test('تاريخ الفاتورة مش بيتقري مبلغ، ورقم التليفون كمان', () {
    final IngestDraft draft = _parse('''
مخبز التحرير
تليفون 0223456789
الاجمالي 45.00
2026''');
    expect(draft.amount, 45);
    expect(draft.rawText.contains('0223456789'), isTrue);
  });

  test('نص فاضي: مفيش رقم ولا متجر، ومفيش حاجة بتتحفظ', () {
    final IngestDraft draft = _parse('');
    expect(draft.amount, isNull);
    expect(draft.title, isNull);
    expect(draft.ready, isFalse);
    expect(draft.problems, contains('مفيش رقم يتقرا في الفاتورة'));
    expect(draft.problems, contains('مش عارف اسم المتجر من الفاتورة'));
  });

  test('المصدر والنص الأصلي محفوظين', () {
    const String text = 'قهوة الشعب\nالاجمالي 75.00';
    final IngestDraft draft = _parse(text);
    expect(draft.source, IngestSource.invoice);
    expect(draft.rawText, text);
  });
}
