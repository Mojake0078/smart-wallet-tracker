// Tests for lib/sms_inbox.dart — the Dart side of the SMS inbox that
// SmsReceiver.kt fills while the app is closed. Pure Dart, no device needed.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';

String _line(
  String sender,
  String body, {
  String at = '2026-12-10T15:00:00.000+0200',
  int parts = 1,
}) => json.encode(<String, Object>{
  'sender': sender,
  'body': body,
  'received_at': at,
  'parts': parts,
  'source': 'sms_receiver',
});

void main() {
  test('parses normal lines', () {
    final String jsonl =
        '${_line('CIB', 'تم خصم 250.00 ج.م من حسابك 6520')}\n'
        '${_line('VodafoneCash', 'تم استلام 1,499.00 ج.م')}\n';
    final List<InboxSms> got = parseInbox(jsonl);
    expect(got.length, 2);
    expect(got.first.sender, 'CIB');
    expect(got.first.body, contains('250.00'));
    expect(got.first.parts, 1);
  });

  test(
    'rejects a torn last line so the caller cannot acknowledge the batch',
    () {
      final String jsonl =
          '${_line('CIB', 'رسالة كاملة')}\n{"sender":"NBE","body":"ناق';
      expect(() => parseInbox(jsonl), throwsFormatException);
    },
  );

  test('rejects a malformed complete line instead of silently dropping it', () {
    final String jsonl = '${_line('CIB', 'رسالة كاملة')}\nnot-json\n';
    expect(() => parseInbox(jsonl), throwsFormatException);
  });

  test('rejects a valid JSON value that is not an object', () {
    expect(() => parseInbox('[]\n'), throwsFormatException);
  });

  test('accepts a complete final JSON record without a trailing newline', () {
    final List<InboxSms> got = parseInbox(_line('CIB', 'رسالة مكتملة'));
    expect(got.single.body, 'رسالة مكتملة');
  });

  test('drops empty bodies and blank lines', () {
    final String jsonl = '\n\n${_line('CIB', '')}\n${_line('CIB', 'ok')}\n\n';
    final List<InboxSms> got = parseInbox(jsonl);
    expect(got.length, 1);
    expect(got.single.body, 'ok');
  });

  test('keeps a multipart message as one record', () {
    final List<InboxSms> got = parseInbox(
      _line('CIB', 'جزء أول جزء ثاني', parts: 2),
    );
    expect(got.length, 1);
    expect(got.single.parts, 2);
  });

  test('newOnly drops messages already seen, keeps the rest in order', () {
    final List<InboxSms> inbox = parseInbox(
      '${_line('CIB', 'أ')}\n${_line('CIB', 'ب')}\n${_line('NBE', 'ج')}\n',
    );
    final Set<String> seen = <String>{inbox[1].id};
    final List<InboxSms> fresh = newOnly(inbox, seen);
    expect(fresh.map((InboxSms s) => s.body).toList(), <String>['أ', 'ج']);
  });

  test(
    'message identifiers are deterministic and distinguish exact bodies',
    () {
      final first = parseInbox(_line('CIB', 'تم خصم 250.00')).single;
      final same = parseInbox(_line('CIB', 'تم خصم 250.00')).single;
      final different = parseInbox(_line('CIB', 'تم خصم 251.00')).single;
      expect(first.id, same.id);
      expect(first.id, isNot(different.id));
    },
  );

  test(
    'identifiers carry a Base64url payload that round-trips the exact body',
    () {
      const bodies = <String>[
        'تم خصم 250.00 ج.م من حسابك 6520',
        'CIB: Your card 4456 was charged for EGP 3,399.00',
        'body with a newline\nand | pipe and ?query=1&x=2',
        'رموز مختلفة: ?>> ~~~',
      ];
      for (final body in bodies) {
        final InboxSms sms = InboxSms(
          sender: 'CIB',
          body: body,
          receivedAt: '2026-12-10T15:00:00.000+0200',
          parts: 1,
          source: 'sms_receiver',
        );
        final List<String> segments = sms.id.split('|');
        expect(segments.length, 3, reason: 'id is sender|receivedAt|payload');
        expect(segments.first, 'CIB');
        expect(segments[1], '2026-12-10T15:00:00.000+0200');
        final String payload = segments.last;
        // Base64url never emits the standard-alphabet characters '+', '/'.
        expect(payload, isNot(contains('+')));
        expect(payload, isNot(contains('/')));
        expect(utf8.decode(base64Url.decode(payload)), body);
      }
    },
  );

  test('Base64url is used where standard Base64 would emit + or /', () {
    const String body = '??>';
    final InboxSms sms = InboxSms(
      sender: 'X',
      body: body,
      receivedAt: 't',
      parts: 1,
      source: 's',
    );
    expect(base64.encode(utf8.encode(body)), 'Pz8+');
    expect(sms.id.split('|').last, 'Pz8-');
  });

  test('the same message written twice is imported once', () {
    final String one = _line('CIB', 'تم خصم 250.00');
    final List<InboxSms> inbox = parseInbox('$one\n$one\n');
    expect(inbox.length, 2);
    expect(newOnly(inbox, <String>{}).length, 1);
  });

  test('1000 lines parse quickly and completely', () {
    final StringBuffer sb = StringBuffer();
    for (int i = 0; i < 1000; i++) {
      sb.writeln(
        _line(
          'CIB',
          'تم خصم ${i + 1}.00 ج.م من حسابك 6520',
          at: '2026-12-10T15:00:${(i % 60).toString().padLeft(2, '0')}.000+0200',
        ),
      );
    }
    final Stopwatch sw = Stopwatch()..start();
    final List<InboxSms> got = parseInbox(sb.toString());
    sw.stop();
    // ignore: avoid_print
    print('INBOX_PERF n=${got.length} ms=${sw.elapsedMilliseconds}');
    expect(got.length, 1000);
    expect(sw.elapsedMilliseconds, lessThan(2000));
  });
}
