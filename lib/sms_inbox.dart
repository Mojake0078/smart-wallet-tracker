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
  });

  final String sender;
  final String body;
  final String receivedAt;
  final int parts;
  final String source;

  /// Deterministic id for de-duplication across app launches and platforms.
  /// Base64url encodes the exact UTF-8 body, avoiding runtime-dependent hashes.
  String get id => '$sender|$receivedAt|${base64Url.encode(utf8.encode(body))}';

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
List<InboxSms> parseInbox(String jsonl) {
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
        throw const FormatException('Incomplete SMS inbox tail; batch retained');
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
        continue;
      }
      out.add(InboxSms(
        sender: (decoded['sender'] as String?) ?? '',
        body: body,
        receivedAt: (decoded['received_at'] as String?) ?? '',
        parts: (decoded['parts'] as num?)?.toInt() ?? 1,
        source: (decoded['source'] as String?) ?? 'sms_receiver',
      ));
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
  });

  /// Records the importer reported as new.
  final int saved;

  /// Batches imported and acknowledged.
  final int batches;

  /// The failure that stopped the pass, or null when it ended cleanly.
  final Object? error;

  /// True when the pass stopped because the batch could not be acknowledged.
  final bool stoppedOnAckFailure;

  /// Records the importer rejected. The batch holding them is never
  /// acknowledged, so they stay on disk for a retry or a manual fix.
  final List<InboxSms> rejected;

  /// True when a record in the batch could not be imported.
  bool get hasRejected => rejected.isNotEmpty;

  /// True when the queue was drained without an error.
  bool get isClean => error == null && !stoppedOnAckFailure;

  @override
  String toString() =>
      'InboxDrainResult(saved: $saved, batches: $batches, error: $error, '
      'stoppedOnAckFailure: $stoppedOnAckFailure)';
}

/// Drains the native SMS queue until it is empty.
///
/// [take] returns the pending JSONL batch, [acknowledge] deletes it and
/// [importSms] stores one record. A batch is acknowledged only after every
/// record in it has been imported, and a torn or malformed batch is never
/// acknowledged: that would drop the good records sharing the file. When
/// [acknowledge] fails the pass stops instead of taking the same pending batch
/// again in a loop, and the batch stays on disk for the next launch.
Future<InboxDrainResult> drainInbox({
  required Future<String?> Function() take,
  required Future<bool> Function() acknowledge,
  required Future<InboxImportOutcome> Function(InboxSms sms) importSms,
  int maxBatches = 100,
}) async {
  var saved = 0;
  var batches = 0;
  while (batches < maxBatches) {
    final String? jsonl;
    try {
      jsonl = await take();
    } catch (error) {
      return InboxDrainResult(saved: saved, batches: batches, error: error);
    }
    if (jsonl == null || jsonl.trim().isEmpty) {
      return InboxDrainResult(saved: saved, batches: batches);
    }
    final List<InboxSms> messages;
    try {
      messages = parseInbox(jsonl);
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
      // Keep the whole batch: acknowledging it would delete the only copy of a
      // message the importer could not read.
      return InboxDrainResult(
        saved: saved,
        batches: batches,
        rejected: rejected,
      );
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
  return InboxDrainResult(saved: saved, batches: batches);
}
