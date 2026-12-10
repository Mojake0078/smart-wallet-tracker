// Item 9 numbers: no message is lost when the app is closed, and a pathological
// date or a corrupt body cannot hang the reader.
//
// The Android side (SmsReceiver.kt) writes each SMS to files/sms_inbox.jsonl
// before any Dart code runs; lib/safe_journal.dart appends the record before
// the database commit and only acks after it. These tests drive that pair the
// way a process death drives it: append, die before ack, restart, replay.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/safe_journal.dart';
import 'package:smart_bank_tracker_egypt/sms_date.dart';
import 'package:smart_bank_tracker_egypt/sms_direction.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:smart_bank_tracker_egypt/sms_reader_v2.dart';

String _line(int i) => jsonEncode(<String, Object>{
      'sender': i.isEven ? 'NBE' : 'CIB',
      'body': 'تم خصم مبلغ ${(100 + i).toStringAsFixed(2)} جم من بطاقتك ***${4512 + i % 4} بتاريخ 10/12/2026.',
      'received_at': '2026-12-10T18:${(i % 60).toString().padLeft(2, '0')}:00',
      'parts': 1,
      'source': 'sms_receiver',
    });

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('item9'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('500 messages: process dies before the database commit, nothing lost', () {
    const int total = 500;
    const int acked = 200;

    // The receiver wrote all 500 to the inbox file.
    final inboxFile = File('${dir.path}/sms_inbox.jsonl');
    inboxFile.writeAsStringSync(
      List<String>.generate(total, _line).map((String l) => '$l\n').join(),
    );

    // The app started, committed the first 200, and was killed before the rest.
    final journalPath = '${dir.path}/journal.jsonl';
    final firstRun = SafeJournal(journalPath);
    for (var i = 0; i < total; i++) {
      firstRun.append(JournalRecord('msg-$i', <String, dynamic>{'amount': 100.0 + i}));
      if (i < acked) firstRun.ack('msg-$i');
    }
    firstRun.close(); // the process is gone here; nothing was compacted

    // Restart: replay what was never acked.
    final replay = SafeJournal(journalPath).replay();
    final inbox = parseInbox(inboxFile.readAsStringSync());
    final committed = <String>{};
    for (var i = 0; i < acked; i++) {
      committed.add('msg-$i');
    }
    for (final JournalRecord r in replay) {
      committed.add(r.id);
    }
    debugPrint('LOSS inbox=${inbox.length} replayed=${replay.length} committed=${committed.length} '
        'lost=${total - committed.length}');

    expect(inbox.length, total);
    expect(replay.length, total - acked);
    expect(committed.length, total, reason: 'every message must be committed exactly once');

    // Second restart after the replay was committed and acked: nothing pending.
    final after = SafeJournal(journalPath);
    for (final JournalRecord r in replay) {
      after.ack(r.id);
    }
    expect(after.replay().length, 0);
    after.close();
  });

  test('a torn last line is dropped, every complete line survives', () {
    final file = File('${dir.path}/sms_inbox.jsonl');
    final good = List<String>.generate(50, _line).map((String l) => '$l\n').join();
    file.writeAsStringSync('$good{"sender":"NBE","body":"تم خصم 1');
    final inbox = parseInbox(file.readAsStringSync());
    debugPrint('TORN lines=50 parsed=${inbox.length}');
    expect(inbox.length, 50);
  });

  test('de-duplication id is pinned across versions', () {
    const InboxSms sms = InboxSms(
      sender: 'NBE',
      body: 'تم خصم مبلغ 100.00 جم من بطاقتك ***4512.',
      receivedAt: '2026-12-10T18:20:00',
      parts: 1,
      source: 'sms_receiver',
    );
    debugPrint('ID ${sms.id}');
    // Written to the database and compared on a later run. If this changes,
    // every stored message re-imports as new.
    expect(sms.id, 'NBE|2026-12-10T18:20:00|80977904');

    final seen = <String>{sms.id};
    expect(newOnly(<InboxSms>[sms, sms], seen).length, 0);
  });

  test('a corrupt or huge body cannot hang the reader', () {
    final cases = <String, String>{
      'long digits': 'تم خصم مبلغ ${'9' * 20000} جم من بطاقتك ***4512.',
      'many commas': 'تم خصم مبلغ ${'9,' * 8000} جم.',
      'many stars': '***${'4' * 20000}',
      'repeated date': 'بتاريخ ${'10/12/2026 ' * 3000}',
      'big year': 'تم خصم مبلغ 100.00 جم بتاريخ 99/99/9999.',
      'huge epoch': 'تم خصم مبلغ 100.00 جم بتاريخ 99999999999999999999.',
      'newlines': 'تم خصم${'\n' * 20000}مبلغ 100 جم',
      'normal': 'تم خصم مبلغ 100.00 جم من بطاقتك ***4512 بتاريخ 10/12/2026.',
    };
    var worst = 0.0;
    var worstName = '';
    cases.forEach((String name, String sms) {
      final watch = Stopwatch()..start();
      final parsed = SmsReaderV2.parse('NBE', sms);
      SmsDirection.decide(sms);
      SmsDate.extract(sms);
      final ms = watch.elapsedMicroseconds / 1000.0;
      if (ms > worst) {
        worst = ms;
        worstName = name;
      }
      debugPrint('HANG ${name.padRight(14)} len=${sms.length} ms=${ms.toStringAsFixed(1)} amount=${parsed?.amount}');
      expect(ms, lessThan(200), reason: '$name took ${ms.toStringAsFixed(0)} ms');
      if (parsed != null) {
        expect(parsed.amount.isFinite, isTrue, reason: '$name produced ${parsed.amount}');
      }
    });
    debugPrint('HANG_WORST $worstName ${worst.toStringAsFixed(1)}ms');
  });

  test('1000 messages with a big date stay inside the time budget', () {
    final bodies = List<String>.generate(
      1000,
      (int i) => 'تم خصم مبلغ ${(50 + i).toStringAsFixed(2)} جم من بطاقتك ***4512 '
          'بتاريخ ${i % 2 == 0 ? '99/99/9999' : '10/12/2026'} الساعة 18:${(i % 60).toString().padLeft(2, '0')}.',
    );
    final watch = Stopwatch()..start();
    var dates = 0;
    for (final String body in bodies) {
      final parsed = SmsReaderV2.parse('NBE', body);
      expect(parsed, isNotNull);
      if (SmsDate.extract(body) != null) dates++;
    }
    final ms = watch.elapsedMilliseconds;
    debugPrint('BIGDATE n=1000 ms=$ms dates_read=$dates dates_rejected=${1000 - dates}');
    expect(ms, lessThan(3000));
  });

  test('impossible dates are refused, real dates are read', () {
    final cases = <String, String?>{
      'تم خصم 100 جم بتاريخ 10/12/2026.': '2026-12-10',
      'charged on 01/12/26 20:34': '2026-12-01',
      'on 10-DEC-2026 18:20': '2026-12-10',
      'date 2026-12-10 16:04': '2026-12-10',
      'بتاريخ 31/02/2026': null,
      'بتاريخ 99/99/9999': null,
      'بتاريخ 10/12/1899': null,
      'بتاريخ 10/12/275760': null,
      'بتاريخ 10/13/2026': null,
      'بدون تاريخ خالص': null,
    };
    var ok = 0;
    cases.forEach((String body, String? want) {
      final got = SmsDate.extract(body);
      final gotText = got == null
          ? null
          : '${got.year.toString().padLeft(4, '0')}-${got.month.toString().padLeft(2, '0')}-${got.day.toString().padLeft(2, '0')}';
      final pass = gotText == want;
      if (pass) ok++;
      debugPrint('DATE ${pass ? 'OK  ' : 'FAIL'} ${body.padRight(34)} got=$gotText want=$want');
      expect(gotText, want, reason: body);
    });
    debugPrint('DATE_TOTAL n=${cases.length} ok=$ok');
  });
}
