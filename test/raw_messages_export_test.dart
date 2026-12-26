// تصدير الرسايل الخام: الشكل اللي الملف بيخرج بيه، وإن مفيش رسالة بتضيع.
//
// الملف ده هو مصدر الكوربس اللي بيتسلّم لصاحب المشروع، فالمهم هنا إن السطر بيفضل سطر
// واحد مهما كان في نص الرسالة (فواصل، علامات تنصيص، سطور جديدة)، وإن الرسالة
// اللي المحلّل رفضها موجودة برضه، وإن المحاكاة معلّمة.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/raw_messages_export.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

RawMessage _tx(int id, String raw, {bool simulated = false}) => RawMessage(
  kind: 'transaction',
  id: id,
  simulated: simulated,
  sender: 'CIB',
  receivedAt: '2026-12-10T18:20:00.000',
  recordedAt: '2026-12-10T18:20:49.713',
  raw: raw,
  parsed: <String, Object?>{
    'title': 'CARREFOUR EGYPT',
    'type': 'debit',
    'amount': 1240.5,
    'category': 'طعام وبقالة',
    'account_last4': '6520',
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('the first line names the file: version, time and count', () {
    final RawMessagesFile file = buildRawMessagesFile(
      <RawMessage>[_tx(1, 'تم خصم 100 جم'), _tx(2, 'تم خصم 200 جم')],
      appVersion: '1.6.0 (7)',
      exportedAt: DateTime(2026, 12, 13, 8, 30),
    );
    final List<String> lines = const LineSplitter().convert(file.parts.single);
    expect(lines, hasLength(3)); // سطر التعريف + رسالتين
    final Map<String, Object?> header =
        jsonDecode(lines.first) as Map<String, Object?>;
    expect(header['kind'], 'header');
    expect(header['app_version'], '1.6.0 (7)');
    expect(header['messages'], 2);
    expect(header['exported_at'], startsWith('2026-12-13T08:30'));
    expect(header['format'], 'jsonl/1');
  });

  test('a message with commas, quotes and newlines stays one line', () {
    const String raw =
        'تم خصم 1,240.50 جم، "كارفور"\nفرع الهرم\r\nرصيدك 48,759.50 جم';
    final RawMessagesFile file = buildRawMessagesFile(<RawMessage>[
      _tx(7, raw),
    ]);
    final List<String> lines = const LineSplitter().convert(file.parts.single);
    expect(lines, hasLength(1), reason: 'رسالة واحدة = سطر واحد');
    final Map<String, Object?> row =
        jsonDecode(lines.single) as Map<String, Object?>;
    expect(row['raw'], raw);
    expect(row['kind'], 'transaction');
    expect(row['sender'], 'CIB');
    expect(row['received_at'], '2026-12-10T18:20:00.000');
    final Map<String, Object?> parsed = row['parsed']! as Map<String, Object?>;
    expect(parsed['title'], 'CARREFOUR EGYPT');
    expect(parsed['amount'], 1240.5);
    expect(parsed['account_last4'], '6520');
  });

  test('a simulated row is marked, and a rejected message keeps its kind', () {
    final RawMessagesFile file = buildRawMessagesFile(<RawMessage>[
      _tx(1, 'رسالة محاكاة', simulated: true),
      const RawMessage(
        kind: 'review_queue',
        id: 9,
        simulated: false,
        sender: 'NBE',
        receivedAt: '2026-12-10T14:30:00.000',
        raw: 'رسالة المحلّل ما قدرش يقراها',
        status: 'pending',
      ),
    ]);
    final List<Map<String, Object?>> rows = const LineSplitter()
        .convert(file.parts.single)
        .map((String l) => jsonDecode(l) as Map<String, Object?>)
        .toList();
    expect(rows[0]['simulated'], isTrue);
    expect(rows[1]['kind'], 'review_queue');
    expect(rows[1]['status'], 'pending');
    expect(rows[1]['parsed'], isNull);
    expect(rows[1]['simulated'], isFalse);
  });

  test('a large set splits into parts and loses nothing', () {
    final List<RawMessage> many = <RawMessage>[
      for (var i = 1; i <= 40; i++) _tx(i, 'رسالة رقم $i'),
    ];
    final RawMessagesFile file = buildRawMessagesFile(
      many,
      partBytes: 600,
      appVersion: '1.6.0 (7)',
      exportedAt: DateTime(2026, 12, 13),
    );
    expect(file.parts.length, greaterThan(1), reason: 'المفروض يتقسّم');
    expect(file.messageCount, 40);
    final List<Map<String, Object?>> rows = <Map<String, Object?>>[
      for (final String part in file.parts)
        for (final String line in const LineSplitter().convert(part))
          jsonDecode(line) as Map<String, Object?>,
    ];
    final List<Map<String, Object?>> messages = rows
        .where((Map<String, Object?> r) => r['kind'] != 'header')
        .toList();
    expect(messages, hasLength(40));
    expect(
      messages.map((Map<String, Object?> r) => r['id']).toSet(),
      hasLength(40),
    );
    expect(file.byteCount, greaterThan(0));
  });

  test('the file name carries the date, and parts are numbered', () {
    final DateTime when = DateTime(2026, 12, 13);
    expect(rawMessagesFileName(1, 1, when), 'raw-messages-2026-12-13.jsonl');
    expect(
      rawMessagesFileName(2, 3, when),
      'raw-messages-2026-12-13-part-2-of-3.jsonl',
    );
  });

  test(
    'the database export carries every stored message and the flag',
    () async {
      final db = await DatabaseService.openForTesting();
      addTearDown(db.closeForTesting);
      expect(
        await db.processIncomingSms(
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
        ),
        isTrue,
      );
      expect(
        await db.processIncomingSms(
          'NBE',
          'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
        ),
        isTrue,
      );
      final List<RawMessage> before = await db.rawMessagesForExport();
      expect(before, hasLength(2));
      expect(before.every((RawMessage m) => m.simulated == false), isTrue);
      expect(before.first.sender, isNotEmpty);
      expect(before.first.raw, contains('CARREFOUR EGYPT'));
      expect(before.first.parsed?['title'], 'CARREFOUR EGYPT');
    },
  );
}
