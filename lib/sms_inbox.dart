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

/// Parses the JSONL file. A torn last line (the app died mid-write) is dropped
/// instead of throwing, so one bad write cannot block the whole inbox.
List<InboxSms> parseInbox(String jsonl) {
  final List<InboxSms> out = <InboxSms>[];
  for (final String raw in const LineSplitter().convert(jsonl)) {
    final String line = raw.trim();
    if (line.isEmpty || !line.startsWith('{') || !line.endsWith('}')) {
      continue;
    }
    try {
      final Object? decoded = json.decode(line);
      if (decoded is! Map<String, dynamic>) {
        continue;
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
    } catch (_) {
      // A malformed or partially written row must not block later messages.
      continue;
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
