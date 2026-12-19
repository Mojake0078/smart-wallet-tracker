/// بدائل الاختبار: مستودع في الذاكرة، سمّاع مزيّف، ومنتقي صور مزيّف.
///
/// الاختبار بيتحاسب على اللي الشاشة بتناديه، مش على قاعدة بيانات حقيقية —
/// القاعدة الحقيقية ليها اختبارها لوحدها في `ingest_b_sink_test.dart`.
library;

import 'package:smart_bank_tracker_egypt/tracks/ingest_b/draft.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/ingest_store.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/invoice_image.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/voice_intake.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/voice_quota.dart';

/// مدخل واحد وصل للمستودع، باللي اتنادى بيه بالظبط.
class RecordedCall {
  RecordedCall(this.kind, this.values);

  final String kind;
  final Map<String, Object?> values;

  @override
  String toString() => '$kind($values)';
}

class FakeSink implements IngestSink {
  final List<RecordedCall> calls = <RecordedCall>[];
  final List<RecordedCall> queued = <RecordedCall>[];
  final List<RecordedCall> saved = <RecordedCall>[];
  int pending = 0;
  int _nextId = 500;

  @override
  Future<int> queuePending({
    required IngestSource source,
    required String body,
    required DateTime at,
  }) async {
    final RecordedCall call = RecordedCall('queue', <String, Object?>{
      'source': source,
      'body': body,
      'at': at,
    });
    calls.add(call);
    queued.add(call);
    pending++;
    return _nextId++;
  }

  @override
  Future<int> saveConfirmed({
    required int reviewId,
    required IngestDraft draft,
    int? accountId,
  }) async {
    final RecordedCall call = RecordedCall('save', <String, Object?>{
      'reviewId': reviewId,
      'amount': draft.amount,
      'title': draft.title,
      'category': draft.categoryId,
      'type': draft.type,
      'date': draft.date,
      'accountId': accountId,
      'source': draft.source,
    });
    calls.add(call);
    saved.add(call);
    pending--;
    if (pending < 0) pending = 0;
    return 900 + saved.length;
  }

  @override
  Future<int> pendingCount() async => pending;

  @override
  Future<List<Map<String, dynamic>>> accounts() async =>
      <Map<String, dynamic>>[];
}

/// مفتاح/قيمة في الذاكرة.
class MemoryMeta implements MetaStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> readMeta(String key) async => values[key];

  @override
  Future<void> writeMeta(String key, String value) async {
    values[key] = value;
  }
}

/// سمّاع بيرجّع نتيجة جاهزة، وبيعدّ المحاولات.
class FakeSpeech implements SpeechRecognizer {
  FakeSpeech(this.outcome);

  final SpeechOutcome outcome;
  int calls = 0;

  @override
  Future<SpeechOutcome> listenOnce() async {
    calls++;
    return outcome;
  }
}

/// منتقي صور بيرجّع مسار ثابت أو لا حاجة.
class FakePicker implements InvoiceImagePicker {
  FakePicker(this.path);

  final String? path;
  int calls = 0;

  @override
  Future<PickedInvoiceImage?> pick() async {
    calls++;
    final String? value = path;
    return value == null ? null : PickedInvoiceImage(value);
  }
}

/// قارئ نص بيرجّع نص جاهز أو رسالة فشل.
class FakeReader implements InvoiceTextReader {
  FakeReader(this.outcome);

  final InvoiceOcrOutcome outcome;
  int calls = 0;

  @override
  Future<InvoiceOcrOutcome> readText(String imagePath) async {
    calls++;
    return outcome;
  }
}
