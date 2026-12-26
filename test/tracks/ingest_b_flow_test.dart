// الشاشة كلها بالويدجت الحقيقي: صوت، صورة فاتورة، جملة واحدة.
//
// اللي بيتحاسب: المدخل الجاهز بيتسجل بعد ما المستخدم يدوس، والمدخل اللي
// التحليل مش واثق فيه **ما بيتسجلش** — بيتحفظ في المراجعة بس. والحصة الشهرية
// بتمنع التسجيل لما تخلص، ورسالة محرّك القراءة الغايب بتظهر بالعربي.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/draft.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/ingest_b_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/ingest_draft_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/invoice_image.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/voice_intake.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/voice_quota.dart';

import 'ingest_b_fakes.dart';

final DateTime _clock = DateTime(2026, 12, 17, 15, 30);

Future<void> _pump(
  WidgetTester tester, {
  required FakeSink sink,
  required MemoryMeta meta,
  SpeechRecognizer? speech,
  InvoiceImagePicker? picker,
  InvoiceTextReader? reader,
  int monthlyLimit = 60,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ar'),
      home: IngestBPage(
        sink: sink,
        metaStore: meta,
        quotaStore: VoiceQuotaStore(monthlyLimit: monthlyLimit),
        speech: speech ?? FakeSpeech(const SpeechOutcome.failed('ما سمعتش')),
        imagePicker: picker ?? FakePicker(null),
        textReader: reader ?? const MissingInvoiceTextReader(),
        clock: () => _clock,
        reviewPageBuilder: (_) => const Scaffold(body: Text('شاشة المراجعة')),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _fieldText(WidgetTester tester, String key) =>
    tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

void main() {
  group('صوت', () {
    testWidgets('تسجيل واضح: بيتحلل، المستخدم يشوفه، وبعد دوسه بيتسجل', (
      WidgetTester tester,
    ) async {
      final FakeSink sink = FakeSink();
      final MemoryMeta meta = MemoryMeta();
      await _pump(
        tester,
        sink: sink,
        meta: meta,
        speech: FakeSpeech(
          const SpeechOutcome.recognized('صرفت ٥٠ على القهوة'),
        ),
      );

      await tester.tap(find.byKey(const Key('ora-ingest-b-voice')));
      await tester.pumpAndSettle();

      expect(find.byType(IngestDraftPage), findsOneWidget);
      expect(_fieldText(tester, 'ora-ingest-b-amount'), '50.00');
      expect(_fieldText(tester, 'ora-ingest-b-title'), 'القهوة');
      expect(find.byKey(const Key('ora-ingest-b-unsure')), findsNothing);

      await tester.tap(find.byKey(const Key('ora-ingest-b-save')));
      await tester.pumpAndSettle();

      expect(sink.saved, hasLength(1));
      expect(sink.saved.single.values['amount'], 50);
      expect(sink.saved.single.values['title'], 'القهوة');
      expect(sink.saved.single.values['category'], 'coffee');
      expect(sink.saved.single.values['source'], IngestSource.voice);
      expect(sink.queued, hasLength(1));
      expect(sink.queued.single.values['body'], 'صرفت ٥٠ على القهوة');
      expect(find.byType(IngestDraftPage), findsNothing);
      // الحصة اتحسبت مرة واحدة على التسجيل اللي اتسمع.
      expect(meta.values[kVoiceQuotaKey], contains('"used":1'));
    });

    testWidgets('تحليل مش واثق: ما بيتسجلش كحقيقة، بيروح المراجعة بس', (
      WidgetTester tester,
    ) async {
      final FakeSink sink = FakeSink();
      await _pump(
        tester,
        sink: sink,
        meta: MemoryMeta(),
        speech: FakeSpeech(const SpeechOutcome.recognized('صرفت على القهوة')),
      );

      await tester.tap(find.byKey(const Key('ora-ingest-b-voice')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ora-ingest-b-unsure')), findsOneWidget);
      final FilledButton save = tester.widget<FilledButton>(
        find.byKey(const Key('ora-ingest-b-save')),
      );
      expect(save.onPressed, isNull);

      await tester.tap(find.byKey(const Key('ora-ingest-b-queue')));
      await tester.pumpAndSettle();

      expect(sink.saved, isEmpty);
      expect(sink.queued, hasLength(1));
      expect(sink.queued.single.values['source'], IngestSource.voice);
    });

    testWidgets('الحصة خلصت: مفيش تسجيل خالص، والرسالة عربية', (
      WidgetTester tester,
    ) async {
      final FakeSink sink = FakeSink();
      final MemoryMeta meta = MemoryMeta();
      await meta.writeMeta(kVoiceQuotaKey, '{"month":"2026-12","used":2}');
      final FakeSpeech speech = FakeSpeech(
        const SpeechOutcome.recognized('صرفت 50 على القهوة'),
      );
      await _pump(
        tester,
        sink: sink,
        meta: meta,
        speech: speech,
        monthlyLimit: 2,
      );

      await tester.tap(find.byKey(const Key('ora-ingest-b-voice')));
      await tester.pumpAndSettle();

      expect(speech.calls, 0);
      expect(find.byType(IngestDraftPage), findsNothing);
      final String notice = tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('ora-ingest-b-notice')),
              matching: find.byType(Text),
            ),
          )
          .data!;
      expect(notice, contains('خلصت حصة الصوت'));
    });

    testWidgets('تعرف فشل: الرسالة بتظهر والمستخدم مايتسجلش عليه حاجة', (
      WidgetTester tester,
    ) async {
      final FakeSink sink = FakeSink();
      final MemoryMeta meta = MemoryMeta();
      await _pump(
        tester,
        sink: sink,
        meta: meta,
        speech: FakeSpeech(
          const SpeechOutcome.failed(
            'التعرف أوفلاين مش متاح. نزّل حزمة اللغة العربية من إعدادات الجهاز، أو اكتب الجملة.',
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('ora-ingest-b-voice')));
      await tester.pumpAndSettle();

      expect(find.byType(IngestDraftPage), findsNothing);
      expect(find.byKey(const Key('ora-ingest-b-notice')), findsOneWidget);
      // محاولة فشلت ما بتاكلش من الحصة.
      expect(meta.values[kVoiceQuotaKey], isNull);
      expect(sink.calls, isEmpty);
    });
  });

  group('جملة واحدة', () {
    testWidgets('الجملة بتتحلل وبتتسجل زي الصوت', (WidgetTester tester) async {
      final FakeSink sink = FakeSink();
      await _pump(tester, sink: sink, meta: MemoryMeta());

      await tester.tap(find.byKey(const Key('ora-ingest-b-sentence')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('ora-ingest-b-sentence-field')),
        'دفعت 120 جنيه في المطعم امبارح',
      );
      await tester.tap(find.byKey(const Key('ora-ingest-b-sentence-read')));
      await tester.pumpAndSettle();

      expect(find.byType(IngestDraftPage), findsOneWidget);
      expect(_fieldText(tester, 'ora-ingest-b-amount'), '120.00');
      expect(_fieldText(tester, 'ora-ingest-b-title'), 'المطعم');

      await tester.tap(find.byKey(const Key('ora-ingest-b-save')));
      await tester.pumpAndSettle();
      expect(sink.saved.single.values['amount'], 120);
      expect(sink.saved.single.values['date'], DateTime(2026, 12, 16));
    });
  });

  group('صورة فاتورة', () {
    testWidgets('محرّك القراءة مش متوصل: رسالة عربية ومفيش حفظ', (
      WidgetTester tester,
    ) async {
      final FakeSink sink = FakeSink();
      await _pump(
        tester,
        sink: sink,
        meta: MemoryMeta(),
        picker: FakePicker('/tmp/fatoura.jpg'),
        reader: const MissingInvoiceTextReader(),
      );

      await tester.tap(find.byKey(const Key('ora-ingest-b-invoice')));
      await tester.pumpAndSettle();

      expect(find.byType(IngestDraftPage), findsNothing);
      final String notice = tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('ora-ingest-b-notice')),
              matching: find.byType(Text),
            ),
          )
          .data!;
      expect(notice, contains('محرّك قراءة على الجهاز'));
      expect(sink.calls, isEmpty);
    });

    testWidgets('نص الفاتورة اتقرا: الإجمالي والمتجر في النموذج', (
      WidgetTester tester,
    ) async {
      final FakeSink sink = FakeSink();
      await _pump(
        tester,
        sink: sink,
        meta: MemoryMeta(),
        picker: FakePicker('/tmp/fatoura.jpg'),
        reader: FakeReader(
          const InvoiceOcrOutcome.read('''
سوبر ماركت النور
الاجمالي 250.00
10/12/2026'''),
        ),
      );

      await tester.tap(find.byKey(const Key('ora-ingest-b-invoice')));
      await tester.pumpAndSettle();

      expect(find.byType(IngestDraftPage), findsOneWidget);
      expect(_fieldText(tester, 'ora-ingest-b-amount'), '250.00');
      expect(_fieldText(tester, 'ora-ingest-b-title'), 'سوبر ماركت النور');
      expect(find.byKey(const Key('ora-ingest-b-unsure')), findsNothing);
    });

    testWidgets('المستخدم قفل الاختيار: مفيش حاجة بتحصل', (
      WidgetTester tester,
    ) async {
      final FakeSink sink = FakeSink();
      await _pump(
        tester,
        sink: sink,
        meta: MemoryMeta(),
        picker: FakePicker(null),
        reader: FakeReader(const InvoiceOcrOutcome.read('الاجمالي 10.00')),
      );

      await tester.tap(find.byKey(const Key('ora-ingest-b-invoice')));
      await tester.pumpAndSettle();

      expect(find.byType(IngestDraftPage), findsNothing);
      expect(find.byKey(const Key('ora-ingest-b-notice')), findsNothing);
      expect(sink.calls, isEmpty);
    });
  });

  testWidgets('شاشة المراجعة بتتفتح من الشاشة', (WidgetTester tester) async {
    final FakeSink sink = FakeSink()..pending = 2;
    await _pump(tester, sink: sink, meta: MemoryMeta());

    expect(find.text('2 مستني مراجعة'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ora-ingest-b-review')));
    await tester.pumpAndSettle();
    expect(find.text('شاشة المراجعة'), findsOneWidget);
  });
}
