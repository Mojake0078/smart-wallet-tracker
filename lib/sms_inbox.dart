// Reads the durable JSONL queue written by SmsReceiver.kt when an SMS arrives
// while the app is closed. lib/main.dart drains and imports these records.
//
// The native side appends one JSON object per line to
// files/sms_inbox.jsonl (app-private storage). This file parses those lines and
// hands back plain records, plus an id that lets a caller avoid importing the
// same message twice.
import 'dart:convert';

/// One SMS as the Android receiver stored it.
class InboxSms {
  const InboxSms({
    required this.sender,
    required this.body,
    required this.receivedAt,
    required this.parts,
    required this.source,
    this.identity = '',
  });

  final String sender;
  final String body;
  final String receivedAt;
  final int parts;
  final String source;

  /// جزء الهوية اللي بيفرّق رسالتين بنفس المرسل ونفس الوقت ونفس النص.
  ///
  /// افتراضي فاضي، والمفتاح في الحالة دي بالحرف زي ما كان
  /// (`sender|receivedAt|body`)، فصفوف الطابور اللي اتكتبت قبل التغيير بتفضل
  /// بتتطابق. الإشعارات بتحط فيه الحزمة ومعرّف الإشعار، عشان إشعارين من غير
  /// عنوان من نفس الحزمة في نفس اللحظة مايتلخبطوش في صف واحد.
  final String identity;

  /// Deterministic id for de-duplication across app launches and platforms.
  /// Base64url encodes the exact UTF-8 body, avoiding runtime-dependent hashes.
  String get id => identity.isEmpty
      ? '$sender|$receivedAt|${base64Url.encode(utf8.encode(body))}'
      : '$sender|$receivedAt|$identity|${base64Url.encode(utf8.encode(body))}';

  @override
  String toString() => 'InboxSms($sender, ${body.length} chars, $receivedAt)';
}

/// What happened to one queued record when it was imported.
///
/// The queue needs to tell these apart: a duplicate is safe to drop, a record
/// the importer could not read is not. Acknowledging a rejected record would
/// delete the only copy of a bank message, so the batch stays on disk instead.
enum InboxImportOutcome { saved, duplicate, rejected }

/// Parses the JSONL file. A non-empty trailing fragment is treated as an
/// integrity error: callers must not acknowledge/delete the durable batch,
/// otherwise a torn SMS record could be silently lost.
List<InboxSms> parseInbox(
  String jsonl, {
  void Function(String reason)? onMalformed,
}) {
  if (jsonl.isNotEmpty && !jsonl.endsWith('\n')) {
    final int lastNewline = jsonl.lastIndexOf('\n');
    final String tail = jsonl.substring(lastNewline + 1).trim();
    if (tail.isNotEmpty) {
      try {
        final Object? decoded = json.decode(tail);
        if (decoded is! Map<String, dynamic>) {
          throw const FormatException('Incomplete SMS inbox tail');
        }
      } on FormatException {
        throw const FormatException(
          'Incomplete SMS inbox tail; batch retained',
        );
      }
    }
  }
  final List<InboxSms> out = <InboxSms>[];
  for (final String raw in const LineSplitter().convert(jsonl)) {
    final String line = raw.trim();
    if (line.isEmpty) continue;
    if (!line.startsWith('{') || !line.endsWith('}')) {
      throw const FormatException('Malformed SMS inbox record; batch retained');
    }
    try {
      final Object? decoded = json.decode(line);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('SMS inbox record must be a JSON object');
      }
      final String body = (decoded['body'] as String?) ?? '';
      if (body.isEmpty) {
        // مفيش نص يضيع، بس السجل مايختفيش في صمت: العدد بيوصل للطابور
        // والطابور بيقوله في اللوج.
        onMalformed?.call('empty body');
        continue;
      }
      out.add(
        InboxSms(
          sender: (decoded['sender'] as String?) ?? '',
          body: body,
          receivedAt: (decoded['received_at'] as String?) ?? '',
          parts: (decoded['parts'] as num?)?.toInt() ?? 1,
          source: (decoded['source'] as String?) ?? 'sms_receiver',
        ),
      );
    } on FormatException {
      rethrow;
    } catch (error) {
      throw FormatException('Invalid SMS inbox record; batch retained: $error');
    }
  }
  return out;
}

/// Drops entries already seen. Order is preserved (oldest first).
List<InboxSms> newOnly(List<InboxSms> inbox, Set<String> alreadySeen) {
  final Set<String> seen = <String>{...alreadySeen};
  final List<InboxSms> fresh = <InboxSms>[];
  for (final InboxSms sms in inbox) {
    if (seen.add(sms.id)) {
      fresh.add(sms);
    }
  }
  return fresh;
}

/// The result of one drain pass over the native queue.
class InboxDrainResult {
  const InboxDrainResult({
    this.saved = 0,
    this.batches = 0,
    this.error,
    this.stoppedOnAckFailure = false,
    this.rejected = const <InboxSms>[],
    this.quarantined = 0,
    this.malformed = 0,
  });

  /// Records the importer reported as new.
  final int saved;

  /// Batches imported and acknowledged.
  final int batches;

  /// The failure that stopped the pass, or null when it ended cleanly.
  final Object? error;

  /// True when the pass stopped because the batch could not be acknowledged.
  final bool stoppedOnAckFailure;

  /// Records the importer rejected. Without a [drainInbox] quarantine handler
  /// the batch holding them is never acknowledged, so they stay on disk for a
  /// retry or a manual fix. With one, they are handed to it and the batch is
  /// released.
  final List<InboxSms> rejected;

  /// How many rejected records this pass left durably outside the queue.
  ///
  /// It counts what the quarantine handler reports it now holds, so it is 0
  /// when nothing was stored, and it stays equal to [rejected] when the same
  /// batch is quarantined again after an acknowledgement failure.
  final int quarantined;

  /// Records dropped by the parser itself: a line with no body at all.
  ///
  /// Nothing is lost when this is above zero (there was no text to keep), but
  /// it is reported so a batch cannot shrink without anyone noticing.
  final int malformed;

  /// True when a record in the batch could not be imported.
  bool get hasRejected => rejected.isNotEmpty;

  /// True when the queue was drained without an error.
  bool get isClean => error == null && !stoppedOnAckFailure;

  @override
  String toString() =>
      'InboxDrainResult(saved: $saved, batches: $batches, error: $error, '
      'stoppedOnAckFailure: $stoppedOnAckFailure, '
      'rejected: ${rejected.length}, quarantined: $quarantined, '
      'malformed: $malformed)';
}

/// A quarantine handler that kept fewer records than it was handed.
///
/// The batch stays on disk, because the records it did not keep exist nowhere
/// else. This is an error on purpose: acknowledging the batch would delete
/// them, and the caller has to see that the message was not saved.
class InboxQuarantineIncomplete implements Exception {
  const InboxQuarantineIncomplete({required this.stored, required this.given});

  final int stored;
  final int given;

  @override
  String toString() =>
      'InboxQuarantineIncomplete(stored $stored of $given; batch retained)';
}

/// Drains the native SMS queue until it is empty.
///
/// [take] returns the pending JSONL batch, [acknowledge] deletes it and
/// [importSms] stores one record. A batch is acknowledged only after every
/// record in it has been imported, and a torn or malformed batch is never
/// acknowledged: that would drop the good records sharing the file. When
/// [acknowledge] fails the pass stops instead of taking the same pending batch
/// again in a loop, and the batch stays on disk for the next launch.
///
/// [quarantine] is how a record the importer refuses stops being a dead end.
/// The pending file is the queue's only copy, so without a handler one
/// unreadable message keeps its batch on disk forever: every later pass takes
/// the same batch again, and the messages that arrived after it are never taken
/// at all. A handler takes those records somewhere durable, and the batch is
/// acknowledged only once it reports that it now holds every one of them.
///
/// The handler returns how many of the records it was given it now holds
/// durably, counting records it already had. Returning less than it was given
/// is treated as a failure and the batch stays on disk: releasing it would
/// delete the only copy of the records that were not kept. Counting the ones
/// already stored is what lets a batch whose acknowledgement failed be retried
/// without getting stuck: the records are there, so the count is whole again
/// and the batch can be released.
///
/// Nothing is imported twice on the way: the readable records were already
/// stored, and the next pass sees them as duplicates.
Future<InboxDrainResult> drainInbox({
  required Future<String?> Function() take,
  required Future<bool> Function() acknowledge,
  required Future<InboxImportOutcome> Function(InboxSms sms) importSms,
  Future<int> Function(List<InboxSms> rejected)? quarantine,
  int maxBatches = 100,
}) async {
  var saved = 0;
  var batches = 0;
  var malformed = 0;
  final List<InboxSms> quarantined = <InboxSms>[];
  while (batches < maxBatches) {
    final String? jsonl;
    try {
      jsonl = await take();
    } catch (error) {
      return InboxDrainResult(saved: saved, batches: batches, error: error);
    }
    if (jsonl == null || jsonl.trim().isEmpty) {
      return InboxDrainResult(
        saved: saved,
        batches: batches,
        malformed: malformed,
        rejected: quarantined,
        quarantined: quarantined.length,
      );
    }
    final List<InboxSms> messages;
    try {
      messages = parseInbox(jsonl, onMalformed: (String _) => malformed++);
    } catch (error) {
      // The batch stays on disk for inspection and retry.
      return InboxDrainResult(saved: saved, batches: batches, error: error);
    }
    batches++;
    final List<InboxSms> rejected = <InboxSms>[];
    for (final InboxSms message in messages) {
      final InboxImportOutcome outcome;
      try {
        outcome = await importSms(message);
      } catch (error) {
        // Do not acknowledge a batch that was only partly imported.
        return InboxDrainResult(saved: saved, batches: batches, error: error);
      }
      switch (outcome) {
        case InboxImportOutcome.saved:
          saved++;
        case InboxImportOutcome.duplicate:
          break;
        case InboxImportOutcome.rejected:
          rejected.add(message);
      }
    }
    if (rejected.isNotEmpty) {
      final Future<int> Function(List<InboxSms> rejected)? handler = quarantine;
      if (handler == null) {
        // Keep the whole batch: acknowledging it would delete the only copy of
        // a message the importer could not read.
        return InboxDrainResult(
          saved: saved,
          batches: batches,
          malformed: malformed,
          rejected: rejected,
        );
      }
      final int stored;
      try {
        stored = await handler(rejected);
      } catch (error) {
        // Nowhere durable to put it, so the batch stays the copy of record.
        return InboxDrainResult(
          saved: saved,
          batches: batches,
          malformed: malformed,
          error: error,
          rejected: rejected,
        );
      }
      if (stored < rejected.length) {
        // A handler that kept fewer records than it was given does not make the
        // rest safe to delete, and a handler that keeps none is not a success.
        return InboxDrainResult(
          saved: saved,
          batches: batches,
          malformed: malformed,
          error: InboxQuarantineIncomplete(
            stored: stored,
            given: rejected.length,
          ),
          rejected: rejected,
          quarantined: stored,
        );
      }
      final bool released;
      try {
        released = await acknowledge();
      } catch (error) {
        return InboxDrainResult(
          saved: saved,
          batches: batches,
          malformed: malformed,
          error: error,
          stoppedOnAckFailure: true,
          rejected: rejected,
          quarantined: stored,
        );
      }
      if (!released) {
        return InboxDrainResult(
          saved: saved,
          batches: batches,
          malformed: malformed,
          stoppedOnAckFailure: true,
          rejected: rejected,
          quarantined: stored,
        );
      }
      quarantined.addAll(rejected);
      continue;
    }
    final bool acknowledged;
    try {
      acknowledged = await acknowledge();
    } catch (error) {
      return InboxDrainResult(
        saved: saved,
        batches: batches,
        error: error,
        stoppedOnAckFailure: true,
      );
    }
    if (!acknowledged) {
      return InboxDrainResult(
        saved: saved,
        batches: batches,
        stoppedOnAckFailure: true,
      );
    }
  }
  return InboxDrainResult(
    saved: saved,
    batches: batches,
    malformed: malformed,
    rejected: quarantined,
    quarantined: quarantined.length,
  );
}
