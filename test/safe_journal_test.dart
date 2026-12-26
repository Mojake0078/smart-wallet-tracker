// Measures the two numbers behind "مفيش رسالة بتضيع لو التطبيق اتقفل":
// how many messages survive a kill, and what the append-first write costs.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/safe_journal.dart';

void main() {
  test('journal survives kills and torn writes', () {
    final dir = Directory.systemTemp.createTempSync('journal_test');
    final path = '${dir.path}/inbox.journal';

    // 1. 1000 messages through append -> commit -> ack, timing each append.
    final journal = SafeJournal(path);
    final appended = <int>[];
    final committed = <String>{};
    for (var i = 0; i < 1000; i++) {
      final id = 'msg-$i';
      final watch = Stopwatch()..start();
      journal.append(
        JournalRecord(id, <String, dynamic>{
          'amount': 100.0 + i,
          'sender': 'NBE',
        }),
      );
      watch.stop();
      appended.add(watch.elapsedMicroseconds);
      committed.add(id);
      journal.ack(id);
    }
    appended.sort();
    final totalUs = appended.fold<int>(0, (a, b) => a + b);
    debugPrint(
      'JOURNAL_PERF n=1000 total_ms=${(totalUs / 1000).round()} '
      'p50_us=${appended[500]} p95_us=${appended[950]} max_us=${appended.last}',
    );
    debugPrint(
      'JOURNAL_PERF pending_after_full_ack=${journal.replay().length}',
    );

    // 2. Kill in the middle: 3 messages appended, never acked, process drops.
    for (var i = 1000; i < 1003; i++) {
      journal.append(
        JournalRecord('msg-$i', <String, dynamic>{'amount': 1.0 * i}),
      );
    }
    // No ack, no close: this is the kill.
    final afterKill = SafeJournal(path);
    final replayed = afterKill.replay();
    debugPrint(
      'JOURNAL_KILL appended=1003 acked=1000 replayed=${replayed.length} '
      'ids=${replayed.map((r) => r.id).join(",")}',
    );

    // 3. Torn write: a half-written record as the last line.
    final raf = File(path).openSync(mode: FileMode.append);
    raf.writeStringSync('{"op":"put","id":"msg-torn","data":{"amo');
    raf.flushSync();
    raf.closeSync();
    final afterTorn = SafeJournal(path);
    final replayedAfterTorn = afterTorn.replay();
    debugPrint(
      'JOURNAL_TORN replayed=${replayedAfterTorn.length} '
      'torn_included=${replayedAfterTorn.any((r) => r.id == 'msg-torn')}',
    );

    // 4. Compact keeps only the pending records.
    afterTorn.compact();
    final afterCompact = SafeJournal(path);
    final pending = afterCompact.replay();
    final size = File(path).lengthSync();
    debugPrint('JOURNAL_COMPACT pending=${pending.length} file_bytes=$size');
    afterCompact.close();
    dir.deleteSync(recursive: true);

    expect(replayed.length, 3);
    expect(replayed.map((r) => r.id).toList(), <String>[
      'msg-1000',
      'msg-1001',
      'msg-1002',
    ]);
    expect(replayedAfterTorn.length, 3);
    expect(pending.length, 3);
    expect(size < 2000, isTrue);
  });
  test(
    'a CRC-valid malformed JSON row does not block later journal records',
    () {
      final dir = Directory.systemTemp.createTempSync('journal_bad_json_test');
      final path = '${dir.path}/inbox.journal';
      final journal = SafeJournal(path);
      journal.append(JournalRecord('before', <String, dynamic>{'amount': 1}));
      journal.close();

      const malformed = '{not-json';
      var crc = 0xFFFFFFFF;
      for (final unit in malformed.codeUnits) {
        crc ^= unit;
        for (var i = 0; i < 8; i++) {
          crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
        }
      }
      crc = (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
      File(path).writeAsStringSync('$malformed|$crc\n', mode: FileMode.append);

      final after = SafeJournal(path);
      after.append(JournalRecord('after', <String, dynamic>{'amount': 2}));
      final replayed = after.replay();
      after.close();
      dir.deleteSync(recursive: true);

      expect(replayed.map((record) => record.id).toList(), <String>[
        'before',
        'after',
      ]);
    },
  );
}
