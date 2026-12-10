// Reads the SMS inbox that SmsReceiver.kt writes when an SMS arrives while the
// app is closed. Nothing in lib/main.dart imports this file: main.dart is
// Mohamed's code and is not changed. Wiring it in is his call.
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

  /// Stable id for de-duplication: sender + timestamp + a content hash.
  ///
  /// Not `String.hashCode`: Dart does not promise the same value across
  /// versions, and this id is written to the database and compared on a later
  /// run. An id that changes after an app update re-imports every message as
  /// new. FNV-1a over the UTF-8 bytes is fixed forever, and the test pins one
  /// known id so a change to this function cannot pass silently.
  String get id => '$sender|$receivedAt|${fnv1a(body)}';

  /// FNV-1a 32-bit, hex. Deterministic across runs, platforms and versions.
  static String fnv1a(String text) {
    var hash = 0x811C9DC5;
    for (final int byte in utf8.encode(text)) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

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
    } on FormatException {
      continue;
    } on TypeError {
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
