// Tests for drainInbox() in lib/sms_inbox.dart — the loop that imports the
// native SMS queue. Pure Dart with a fake queue, so no device is needed.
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

/// Stands in for the native queue: a list of pending JSONL batches.
class _FakeQueue {
  _FakeQueue(this.batches);

  final List<String> batches;
  final List<InboxSms> imported = <InboxSms>[];
  int takeCalls = 0;
  int ackCalls = 0;
  bool ackResult = true;
  bool ackThrows = false;
  Object? importError;
  InboxImportOutcome importOutcome = InboxImportOutcome.saved;
  final Set<String> rejectedBodies = <String>{};

  Future<String?> take() async {
    takeCalls++;
    return takeCalls <= batches.length ? batches[takeCalls - 1] : null;
  }

  Future<bool> acknowledge() async {
    ackCalls++;
    if (ackThrows) throw StateError('ack channel failed');
    return ackResult;
  }

  Future<InboxImportOutcome> importSms(InboxSms sms) async {
    final Object? error = importError;
    if (error != null) throw error;
    imported.add(sms);
    if (rejectedBodies.contains(sms.body)) return InboxImportOutcome.rejected;
    return importOutcome;
  }

  Future<InboxDrainResult> drain({int maxBatches = 100}) => drainInbox(
    take: take,
    acknowledge: acknowledge,
    importSms: importSms,
    maxBatches: maxBatches,
  );
}

void main() {
  test('drains every batch until the queue reports empty', () async {
    final queue = _FakeQueue(<String>[
      '${_line('CIB', 'أ')}\n${_line('CIB', 'ب')}\n',
      '${_line('NBE', 'ج')}\n',
    ]);

    final result = await queue.drain();

    expect(result.isClean, isTrue);
    expect(result.batches, 2);
    expect(result.saved, 3);
    expect(queue.imported.map((InboxSms s) => s.body).toList(), <String>[
      'أ',
      'ب',
      'ج',
    ]);
    expect(queue.ackCalls, 2);
  });

  test('an empty queue is a clean pass with nothing acknowledged', () async {
    final queue = _FakeQueue(<String>[]);
    final result = await queue.drain();
    expect(result.isClean, isTrue);
    expect(result.saved, 0);
    expect(queue.ackCalls, 0);
  });

  test('a failed acknowledgement stops the pass instead of retaking the same batch', () async {
    final queue = _FakeQueue(<String>['${_line('CIB', 'أ')}\n'])
      ..ackResult = false;

    final result = await queue.drain();

    expect(result.stoppedOnAckFailure, isTrue);
    expect(result.error, isNull);
    expect(result.saved, 1);
    // The pending batch is read once, not spun on.
    expect(queue.takeCalls, 1);
  });

  test('an acknowledgement that throws also stops the pass', () async {
    final queue = _FakeQueue(<String>['${_line('CIB', 'أ')}\n'])
      ..ackThrows = true;

    final result = await queue.drain();

    expect(result.stoppedOnAckFailure, isTrue);
    expect(result.error, isStateError);
    expect(queue.takeCalls, 1);
  });

  test('a torn batch is never acknowledged', () async {
    final queue = _FakeQueue(<String>[
      '${_line('CIB', 'رسالة كاملة')}\n{"sender":"NBE","body":"ناق',
    ]);

    final result = await queue.drain();

    expect(result.error, isFormatException);
    expect(result.isClean, isFalse);
    expect(result.batches, 0);
    expect(queue.ackCalls, 0);
  });

  test(
    'an import failure stops the pass before the batch is acknowledged',
    () async {
      final queue = _FakeQueue(<String>['${_line('CIB', 'أ')}\n'])
        ..importError = StateError('database is locked');

      final result = await queue.drain();

      expect(result.error, isStateError);
      expect(result.saved, 0);
      expect(queue.ackCalls, 0);
    },
  );

  test(
    'a duplicate-only batch is acknowledged and stores nothing twice',
    () async {
      final queue = _FakeQueue(<String>['${_line('CIB', 'مكرر')}\n'])
        ..importOutcome = InboxImportOutcome.duplicate;

      final result = await queue.drain();

      expect(result.isClean, isTrue);
      expect(result.saved, 0);
      expect(result.hasRejected, isFalse);
      expect(queue.ackCalls, 1);
    },
  );

  test('a batch with an unreadable record is never acknowledged', () async {
    final queue = _FakeQueue(<String>[
      '${_line('CIB', 'مقروءة')}\n${_line('NBE', 'غير مقروءة')}\n',
    ])..rejectedBodies.add('غير مقروءة');

    final result = await queue.drain();

    expect(
      result.hasRejected,
      isTrue,
      reason: 'the rejection must be reported',
    );
    expect(result.rejected.single.body, 'غير مقروءة');
    expect(result.stoppedOnAckFailure, isFalse);
    // The whole batch stays on disk: no acknowledgement.
    expect(queue.ackCalls, 0);
    expect(result.batches, 1);
  });

  test(
    'a rejected record keeps the readable ones in the same batch on disk',
    () async {
      final queue = _FakeQueue(<String>[
        '${_line('CIB', 'أولى')}\n${_line('CIB', 'تانية')}\n',
      ]);
      // First record imports, second is rejected.
      queue.rejectedBodies.add('تانية');

      final result = await queue.drain();

      expect(result.hasRejected, isTrue);
      expect(
        queue.ackCalls,
        0,
        reason: 'acking would delete the rejected record',
      );
      expect(queue.takeCalls, 1);
    },
  );

  test('the pending batch is retried before a newer one', () async {
    // The native store hands back the pending batch first, then the queue that
    // arrived while it was being imported.
    final queue = _FakeQueue(<String>[
      '${_line('CIB', 'قديمة', at: '2026-12-10T14:00:00.000+0200')}\n',
      '${_line('CIB', 'جديدة', at: '2026-12-10T16:00:00.000+0200')}\n',
    ]);

    await queue.drain();

    expect(queue.imported.first.body, 'قديمة');
    expect(queue.imported.last.body, 'جديدة');
  });

  test('the operator timestamp and source reach the importer unchanged', () async {
    final queue = _FakeQueue(<String>[
      '${_line('CIB', 'خصم', at: '2026-12-09T23:41:07.123+0200', parts: 2)}\n',
    ]);

    await queue.drain();

    final InboxSms sms = queue.imported.single;
    expect(sms.receivedAt, '2026-12-09T23:41:07.123+0200');
    expect(sms.source, 'sms_receiver');
    expect(sms.parts, 2);
  });

  test('maxBatches caps a queue that never reports empty', () async {
    final queue = _FakeQueue(<String>[
      for (int i = 0; i < 10; i++) '${_line('CIB', 'رسالة $i')}\n',
    ]);

    final result = await queue.drain(maxBatches: 3);

    expect(result.batches, 3);
    expect(queue.takeCalls, 3);
  });
}
