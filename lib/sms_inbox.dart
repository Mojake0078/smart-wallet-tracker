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

/// Parses the JSONL file. A non-empty trailing fragment is treated as an
/// integrity error: callers must not acknowledge/delete the durable batch,
/// otherwise a torn SMS record could be silently lost.
List<InboxSms> parseInbox(String jsonl) {
  if (jsonl.isNotEmpty && !jsonl.endsWith('\\n')) {
    final int lastNewline = jsonl.lastIndexOf('\\n');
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
