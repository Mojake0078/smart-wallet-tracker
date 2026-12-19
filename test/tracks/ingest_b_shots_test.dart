// لقطات شاشة المسار: شاشة «سجّل مصروف»، ونموذج التأكيد في الحالتين (واثق
// ومش واثق)، وشيت الجملة الواحدة.
//
// الملف ده مولّد لقطات مش مقارنة: بيحدّث الصور ويعدّي، عشان الصور تتحط مع
// التسليم. مفيش صورة مرجعية بتتقارن هنا، فمفيش «تحريك» لأي لقطة موجودة في
// باقي المشروع.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/draft.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/ingest_b_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/ingest_draft_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/sentence_parser.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/voice_intake.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/voice_quota.dart';

import '../shot_helper.dart';
import 'ingest_b_fakes.dart';

final DateTime _clock = DateTime(2026, 12, 17, 15, 30);

Future<void> _shot(WidgetTester tester, String path) async {
  final bool previous = autoUpdateGoldenFiles;
  autoUpdateGoldenFiles = true;
  try {
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(path));
  } finally {
    autoUpdateGoldenFiles = previous;
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: harnessTheme(brightness),
    locale: const Locale('ar'),
    home: page,
  ));
  await tester.pumpAndSettle();
}

IngestBPage _home(Brightness brightness) => IngestBPage(
      sink: FakeSink()..pending = 3,
      metaStore: MemoryMeta()
        ..values[kVoiceQuotaKey] = '{"month":"2026-12","used":7}',
      quotaStore: const VoiceQuotaStore(monthlyLimit: 60),
      speech: FakeSpeech(const SpeechOutcome.recognized('صرفت ٥٠ على القهوة')),
      imagePicker: FakePicker(null),
      clock: () => _clock,
      reviewPageBuilder: (_) => const Scaffold(body: SizedBox()),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadAlexandria);

  testWidgets('شاشة سجّل مصروف — نهاري', (WidgetTester tester) async {
    await _pump(tester, _home(Brightness.light));
    await _shot(tester, '../shots/ora-ingest-b/01-home-light.png');
  });

  testWidgets('شاشة سجّل مصروف — ليلي', (WidgetTester tester) async {
    await _pump(tester, _home(Brightness.dark), brightness: Brightness.dark);
    await _shot(tester, '../shots/ora-ingest-b/02-home-dark.png');
  });

  testWidgets('تأكيد مدخل واضح', (WidgetTester tester) async {
    final IngestDraft draft = parseExpenseSentence(
      'صرفت ٥٠ على القهوة',
      now: _clock,
      source: IngestSource.voice,
    );
    await _pump(
      tester,
      IngestDraftPage(draft: draft, sink: FakeSink(), capturedAt: _clock),
    );
    await _shot(tester, '../shots/ora-ingest-b/03-draft-ready-light.png');
  });

  testWidgets('تأكيد مدخل مش واضح', (WidgetTester tester) async {
    final IngestDraft draft = parseExpenseSentence(
      'صرفت على القهوة',
      now: _clock,
      source: IngestSource.voice,
    );
    await _pump(
      tester,
      IngestDraftPage(draft: draft, sink: FakeSink(), capturedAt: _clock),
    );
    await _shot(tester, '../shots/ora-ingest-b/04-draft-unsure-light.png');
  });

  testWidgets('شيت الجملة الواحدة', (WidgetTester tester) async {
    await _pump(tester, _home(Brightness.light));
    await tester.tap(find.byKey(const Key('ora-ingest-b-sentence')));
    await tester.pumpAndSettle();
    await _shot(tester, '../shots/ora-ingest-b/05-sentence-sheet-light.png');
  });
}
