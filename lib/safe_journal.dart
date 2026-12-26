// Append-first journal: a message is only treated as handled after its record
// is on disk. If the process dies between the append and the database commit,
// the next start replays the record instead of losing it.
//
// New file. Nothing in lib/main.dart is touched.
import 'dart:convert';
import 'dart:io';

class JournalRecord {
  JournalRecord(this.id, this.payload);
  final String id;
  final Map<String, dynamic> payload;
}

class SafeJournal {
  SafeJournal(this.path);

  final String path;
  RandomAccessFile? _raf;

  RandomAccessFile get _file {
    final open = _raf;
    if (open != null) return open;
    final file = File(path);
    file.parent.createSync(recursive: true);
    final raf = file.openSync(mode: FileMode.append);
    _raf = raf;
    return raf;
  }

  static int _crc(String text) {
    var crc = 0xFFFFFFFF;
    for (final unit in utf8.encode(text)) {
      crc ^= unit;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
      }
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  /// Durably appends one message. Returns only after the bytes are flushed.
  void append(JournalRecord record) {
    final body = jsonEncode(<String, dynamic>{
      'op': 'put',
      'id': record.id,
      'data': record.payload,
    });
    final line = '$body|${_crc(body)}\n';
    final file = _file;
    file.writeStringSync(line);
    file.flushSync();
  }

  /// Marks a message as fully written to the database.
  void ack(String id) {
    final body = jsonEncode(<String, dynamic>{'op': 'ack', 'id': id});
    final file = _file;
    file.writeStringSync('$body|${_crc(body)}\n');
    file.flushSync();
  }

  /// Rewrites the journal with only the records that still need replay.
  void compact() {
    final pending = replay();
    final tmp = File('$path.tmp');
    final sink = tmp.openSync(mode: FileMode.write);
    for (final r in pending) {
      final body = jsonEncode(<String, dynamic>{
        'op': 'put',
        'id': r.id,
        'data': r.payload,
      });
      sink.writeStringSync('$body|${_crc(body)}\n');
    }
    sink.flushSync();
    sink.closeSync();
    close();
    tmp.renameSync(path);
  }

  /// Records that were appended but never acked. A torn or corrupted line is
  /// skipped: it was never durable, so nothing acknowledged depends on it.
  List<JournalRecord> replay() {
    final file = File(path);
    if (!file.existsSync()) return <JournalRecord>[];
    final pending = <String, Map<String, dynamic>>{};
    for (final raw in file.readAsLinesSync()) {
      final sep = raw.lastIndexOf('|');
      if (sep <= 0) continue;
      final body = raw.substring(0, sep);
      final crc = int.tryParse(raw.substring(sep + 1));
      if (crc == null || crc != _crc(body)) continue;
      // A CRC-valid but malformed JSON record must not prevent later
      // durable records from being replayed.
      Object? decoded;
      try {
        decoded = jsonDecode(body);
      } on FormatException {
        continue;
      }
      if (decoded is! Map<String, dynamic>) continue;
      final id = decoded['id'];
      if (id is! String) continue;
      if (decoded['op'] == 'put') {
        final data = decoded['data'];
        if (data is Map<String, dynamic>) pending[id] = data;
      } else if (decoded['op'] == 'ack') {
        pending.remove(id);
      }
    }
    return pending.entries.map((e) => JournalRecord(e.key, e.value)).toList();
  }

  void close() {
    _raf?.closeSync();
    _raf = null;
  }
}
