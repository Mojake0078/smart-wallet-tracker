// المسار الكامل لاستقبال الرسايل: من الملف اللي الريسيفر بيكتبه، للمحلّل،
// للصف في القاعدة، للرصيد.
//
// الاختبارات دي بتشتغل على قاعدة حقيقية (sqlite في الميموري) وعلى نفس دالة
// الاستيراد اللي التطبيق بيستخدمها، مش على نسخة مزيّفة منها. اللي بيتحاسب هنا:
// رسالة واحدة بتتسجل مرة واحدة، والرصيد بيتحرك مرة واحدة، ورسالة مش مقروءة
// مابتضيّعش ومابتوقفش الطابور.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String _nbe = 'NBE';
const String _cib = 'CIB';

String _debit(String tail, String merchant, String amount) =>
    'تم خصم مبلغ $amount جم من بطاقتك ***$tail لدى $merchant.';

/// سجل JSONL زي اللي الريسيفر بيكتبه بالحرف.
String _record(String sender, String body, {DateTime? at, int parts = 1}) =>
    json.encode(<String, Object>{
      'sender': sender,
      'body': body,
      'received_at': (at ?? DateTime(2026, 12, 14, 20, 0)).toIso8601String(),
      'parts': parts,
      'source': 'sms_receiver',
    });

/// بديل الطابور الأصلي: بيحاكي الملفين اللي على الجهاز فعلاً —
/// `sms_inbox.jsonl` (الوارد) و`sms_inbox.processing.jsonl` (اللي بيتستورد).
///
/// `take` بيموّر الوارد للمعالجة ويرجّع المعالجة لو موجودة، فدفعة مش متأكدة
/// بترجع تاني بنفسها زي ما بيحصل على التليفون بالظبط. ده اللي بيخلي اختبار
/// «التطبيق اتقفل في النص» واختبار «الدفعة المش مؤكدة» يقيسوا السلوك الحقيقي.
class _NativeQueue {
  _NativeQueue([this.source = '']);

  String source;
  String? pending;
  bool ackFails = false;
  bool ackThrows = false;
  int takeCalls = 0;
  int ackCalls = 0;

  void append(String lines) => source += lines;

  Future<String?> take() async {
    takeCalls++;
    if (pending == null && source.isNotEmpty) {
      pending = source;
      source = '';
    }
    return pending ?? '';
  }

  Future<bool> acknowledge() async {
    ackCalls++;
    if (ackThrows) throw StateError('ack channel failed');
    if (ackFails) return false;
    pending = null;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  late DatabaseService db;

  setUp(() async => db = await DatabaseService.openForTesting());
  tearDown(() async => db.closeForTesting());

  Future<int> account({
    String bank = _nbe,
    String tail = '4512',
    double opening = 1000,
  }) async {
    await db.addAccount(
      bankName: bank,
      accountType: 'bank_account',
      last4: tail,
      initialBalance: opening,
    );
    final List<Map<String, dynamic>> rows = await db.getAccounts();
    return rows.last['id'] as int;
  }

  Future<double> balanceOf(int accountId) async {
    final List<Map<String, dynamic>> rows = await db.getAccounts();
    return (rows.firstWhere(
              (Map<String, dynamic> r) => r['id'] == accountId,
            )['balance']
            as num)
        .toDouble();
  }

  Future<InboxDrainResult> drain(
    _NativeQueue queue, {
    Future<int> Function(List<InboxSms>)? quarantine,
    int maxBatches = 100,
  }) => drainInbox(
    take: queue.take,
    acknowledge: queue.acknowledge,
    importSms: (InboxSms message) => db.importSms(
      message.sender,
      message.body,
      receivedAt: DateTime.tryParse(message.receivedAt),
    ),
    quarantine: quarantine,
    maxBatches: maxBatches,
  );

  group('dedupe: the composite key and the window', () {
    test(
      'the same message twice in one minute is stored once and costs once',
      () async {
        final int id = await account();
        final String sms = _debit('4512', 'CARREFOUR', '100.00');
        final DateTime at = DateTime(2026, 12, 14, 20, 0);

        expect(
          await db.importSms(_nbe, sms, receivedAt: at),
          InboxImportOutcome.saved,
        );
        expect(
          await db.importSms(_nbe, sms, receivedAt: at),
          InboxImportOutcome.duplicate,
        );
        expect(
          await db.importSms(_nbe, sms, receivedAt: at),
          InboxImportOutcome.duplicate,
        );

        expect(await db.getTransactions(), hasLength(1));
        expect(await balanceOf(id), 900.0);
        // نفس السجل بالظبط (نفس المفتاح) إعادة قراءة، مش حركة تانية: مفيش صف
        // «ممكن تكون مكررة»، وإلا كل إعادة محاولة لدفعة كانت هتزوّد القايمة.
        expect(await db.possibleDuplicateReviewMessages(), isEmpty);
      },
    );

    test('the same body inside the window but across a minute boundary is one message', () async {
      final int id = await account();
      final String sms = _debit('4512', 'CARREFOUR', '100.00');

      // 45 ثانية على 15:00 و15 ثانية على 15:01: المفتاح المركب بيختلف (دقيقة
      // تانية) والنافذة الزمنية هي اللي بتمسكها.
      expect(
        await db.importSms(
          _nbe,
          sms,
          receivedAt: DateTime(2026, 12, 14, 15, 0, 45),
        ),
        InboxImportOutcome.saved,
      );
      expect(
        await db.importSms(
          _nbe,
          sms,
          receivedAt: DateTime(2026, 12, 14, 15, 1, 15),
        ),
        InboxImportOutcome.duplicate,
      );

      // المعاملة واحدة، بس الرسالة التانية مابتتشالش: بتتحفظ «ممكن تكون
      // مكررة» ومستنية قراره، ومش داخلة في أي مجموع.
      expect(await db.getTransactions(), hasLength(1));
      expect(await balanceOf(id), 900.0);
      final List<ReviewMessage> possible = await db
          .possibleDuplicateReviewMessages();
      expect(possible, hasLength(1));
      expect(possible.single.status, ReviewStatus.possibleDuplicate);
      // البادچ بيعدّها: الصف اللي لازم يدوّر عليه هو صف مش هيلاقيه. الشاشة
      // هي اللي بتفرّق بين «محتاجة مراجعة» و«ممكن تكون مكررة».
      expect(await db.pendingReviewCount(), 1);
    });

    test('the same body two minutes later is a second purchase', () async {
      final int id = await account();
      final String sms = _debit('4512', 'CARREFOUR', '100.00');

      expect(
        await db.importSms(
          _nbe,
          sms,
          receivedAt: DateTime(2026, 12, 14, 15, 0, 45),
        ),
        InboxImportOutcome.saved,
      );
      expect(
        await db.importSms(
          _nbe,
          sms,
          receivedAt: DateTime(2026, 12, 14, 15, 2, 16),
        ),
        InboxImportOutcome.saved,
      );

      expect(await db.getTransactions(), hasLength(2));
      expect(await balanceOf(id), 800.0);
    });

    test('the same body on a different day is never deduped', () async {
      await account();
      final String sms = _debit('4512', 'CARREFOUR', '100.00');

      expect(
        await db.importSms(
          _nbe,
          sms,
          receivedAt: DateTime(2026, 12, 13, 20, 0),
        ),
        InboxImportOutcome.saved,
      );
      expect(
        await db.importSms(
          _nbe,
          sms,
          receivedAt: DateTime(2026, 12, 14, 20, 0),
        ),
        InboxImportOutcome.saved,
      );
      expect(await db.getTransactions(), hasLength(2));
    });

    test(
      'the sender is part of the key: same text, two banks, two rows',
      () async {
        await account(bank: _nbe);
        await account(bank: _cib);
        final String sms = _debit('4512', 'CARREFOUR', '100.00');
        final DateTime at = DateTime(2026, 12, 14, 20, 0);

        expect(
          await db.importSms(_nbe, sms, receivedAt: at),
          InboxImportOutcome.saved,
        );
        expect(
          await db.importSms(_cib, sms, receivedAt: at),
          InboxImportOutcome.saved,
        );
        expect(await db.getTransactions(), hasLength(2));
      },
    );
  });

  group('a possible duplicate is his decision, never money', () {
    const String body = 'تم خصم مبلغ 40.00 جم من بطاقتك ***4512 لدى COSTA';

    Future<int> seedWindowDuplicate() async {
      final int id = await account();
      expect(
        await db.importSms(
          _nbe,
          body,
          receivedAt: DateTime(2026, 12, 14, 15, 0, 45),
        ),
        InboxImportOutcome.saved,
      );
      // ٣٠ ثانية بعدها: جوّه النافذة، فمكررة محتملة.
      expect(
        await db.importSms(
          _nbe,
          body,
          receivedAt: DateTime(2026, 12, 14, 15, 1, 15),
        ),
        InboxImportOutcome.duplicate,
      );
      return id;
    }

    test(
      'it is stored, and it is not counted anywhere until he decides',
      () async {
        final int id = await seedWindowDuplicate();

        final List<Map<String, dynamic>> rows = await db.getTransactions();
        expect(rows, hasLength(1), reason: 'a transaction total cannot see it');
        expect(
          await balanceOf(id),
          960.0,
          reason: 'one charge moved the balance, not two',
        );
        final List<ReviewMessage> possible = await db
            .possibleDuplicateReviewMessages();
        expect(possible.single.body, contains('COSTA'));
        expect(possible.single.sender, _nbe.toLowerCase());
      },
    );

    test(
      'confirming adds exactly its amount once and leaves the queue',
      () async {
        final int id = await seedWindowDuplicate();
        final ReviewMessage row =
            (await db.possibleDuplicateReviewMessages()).single;

        final int txId = await db.createTransactionFromReviewMessage(
          reviewId: row.id,
          title: 'COSTA',
          type: 'debit',
          amount: 40,
          category: 'مصاريف عامة',
          date: DateTime(2026, 12, 14),
          accountId: id,
        );

        expect(txId, greaterThan(0));
        expect(await db.getTransactions(), hasLength(2));
        expect(await balanceOf(id), 920.0, reason: 'exactly one more 40');
        expect(await db.possibleDuplicateReviewMessages(), isEmpty);
        expect(
          await db.pendingReviewCount(),
          0,
          reason: 'confirmed: it is a transaction now, not review work',
        );
      },
    );

    test('rejecting it leaves the total and the balance untouched', () async {
      final int id = await seedWindowDuplicate();
      final ReviewMessage row =
          (await db.possibleDuplicateReviewMessages()).single;

      await db.dismissReviewMessage(row.id, 'رسالة مكررة');

      expect(await db.getTransactions(), hasLength(1));
      expect(await balanceOf(id), 960.0);
      expect(await db.possibleDuplicateReviewMessages(), isEmpty);
      final List<Map<String, Object?>> all = await (await db.database).query(
        'sms_review_queue',
      );
      expect(
        all.single['status'],
        'dismissed',
        reason: 'archived, never deleted',
      );
      expect(await db.pendingReviewCount(), 0);
    });

    test('a second decision on the same row is refused', () async {
      final int id = await seedWindowDuplicate();
      final ReviewMessage row =
          (await db.possibleDuplicateReviewMessages()).single;
      await db.createTransactionFromReviewMessage(
        reviewId: row.id,
        title: 'COSTA',
        type: 'debit',
        amount: 40,
        category: 'مصاريف عامة',
        date: DateTime(2026, 12, 14),
        accountId: id,
      );
      await expectLater(
        db.createTransactionFromReviewMessage(
          reviewId: row.id,
          title: 'COSTA',
          type: 'debit',
          amount: 40,
          category: 'مصاريف عامة',
          date: DateTime(2026, 12, 14),
          accountId: id,
        ),
        throwsA(isA<StateError>()),
      );
      expect(await balanceOf(id), 920.0);
    });
  });

  group('receive time versus record time', () {
    test(
      'received_at keeps the operator time and created_at the import time',
      () async {
        await account();
        final DateTime event = DateTime(2026, 12, 10, 15, 0);
        await db.importSms(
          _nbe,
          _debit('4512', 'CARREFOUR', '100.00'),
          receivedAt: event,
        );

        final Map<String, dynamic> row = (await db.getTransactions()).single;
        expect(DateTime.parse(row['received_at'] as String), event);
        final DateTime created = DateTime.parse(row['created_at'] as String);
        expect(
          created.isAfter(event),
          isTrue,
          reason:
              'created_at is when the app imported, not when the SMS happened',
        );
        expect(created.difference(event).inDays, greaterThan(0));
      },
    );

    test('a list shows event chronology, not insertion order', () async {
      await account();
      // الأقدم بيتستورد بعد الأحدث: الترتيب لازم يفضل بوقت الرسالة.
      await db.importSms(
        _nbe,
        _debit('4512', 'LATE', '30.00'),
        receivedAt: DateTime(2026, 12, 14, 21, 0),
      );
      await db.importSms(
        _nbe,
        _debit('4512', 'EARLY', '20.00'),
        receivedAt: DateTime(2026, 12, 14, 9, 0),
      );

      final List<Map<String, dynamic>> rows = await db.getTransactions();
      expect(
        rows.map((Map<String, dynamic> r) => r['title']).toList(),
        <String>['LATE', 'EARLY'],
      );
    });
  });

  group('a live message versus a historical import', () {
    test(
      'a historical import records the row without touching the balance',
      () async {
        final int id = await account();
        final InboxImportOutcome outcome = await db.importSms(
          _nbe,
          _debit('4512', 'CARREFOUR', '100.00'),
          receivedAt: DateTime(2026, 12, 1, 10, 0),
          isHistoricalImport: true,
        );

        expect(outcome, InboxImportOutcome.saved);
        expect(await db.getTransactions(), hasLength(1));
        expect(await balanceOf(id), 1000.0);
      },
    );

    test('a live message that arrives late still moves the balance', () async {
      final int id = await account();
      final InboxImportOutcome outcome = await db.importSms(
        _nbe,
        _debit('4512', 'CARREFOUR', '100.00'),
        receivedAt: DateTime(2026, 12, 1, 10, 0),
        isHistoricalImport: false,
      );

      expect(outcome, InboxImportOutcome.saved);
      // العمر لوحده مش دليل إن الأثر محسوب: اللي بيقرر هو العلامة الصريحة.
      expect(await balanceOf(id), 900.0);
    });

    test('the same message historical then live is stored once', () async {
      final int id = await account();
      final String sms = _debit('4512', 'CARREFOUR', '100.00');
      final DateTime event = DateTime(2026, 12, 1, 10, 0);

      expect(
        await db.importSms(
          _nbe,
          sms,
          receivedAt: event,
          isHistoricalImport: true,
        ),
        InboxImportOutcome.saved,
      );
      expect(
        await db.importSms(
          _nbe,
          sms,
          receivedAt: event,
          isHistoricalImport: false,
        ),
        InboxImportOutcome.duplicate,
      );

      expect(await db.getTransactions(), hasLength(1));
      // التاريخي ما حرّكش الرصيد، والمكرر ما حرّكوش برضه: المفتاح بيمنع
      // الخصم مرتين، حتى لما المسارين يتقابلوا على نفس الرسالة.
      expect(await balanceOf(id), 1000.0);
    });
  });

  group('take and ack', () {
    test('a batch whose ack fails is imported once and retried without double counting', () async {
      final int id = await account();
      final _NativeQueue queue = _NativeQueue(
        '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'))}\n',
      )..ackFails = true;

      final InboxDrainResult first = await drain(queue);
      expect(first.saved, 1);
      expect(first.stoppedOnAckFailure, isTrue);
      expect(
        queue.pending,
        isNotNull,
        reason: 'the batch stays for the next pass',
      );
      expect(await balanceOf(id), 900.0);

      // إعادة تشغيل: نفس الدفعة بترجع تاني، والمستورد بيشوفها مكررة.
      queue.ackFails = false;
      final InboxDrainResult second = await drain(queue);
      expect(second.saved, 0);
      expect(second.batches, 1);
      expect(queue.pending, isNull);
      expect(await db.getTransactions(), hasLength(1));
      expect(await balanceOf(id), 900.0);
    });

    test(
      'an app killed between the import and the ack keeps the message',
      () async {
        final int id = await account();
        final _NativeQueue queue = _NativeQueue(
          '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'))}\n',
        )..ackThrows = true;

        final InboxDrainResult crashed = await drain(queue);
        expect(crashed.error, isNotNull);
        expect(await db.getTransactions(), hasLength(1));

        queue.ackThrows = false;
        final InboxDrainResult afterRestart = await drain(queue);
        expect(
          afterRestart.saved,
          0,
          reason: 'already imported before the crash',
        );
        expect(queue.pending, isNull);
        expect(await balanceOf(id), 900.0);
      },
    );

    test('a new message that arrives while a batch is pending is imported after it', () async {
      await account();
      final _NativeQueue queue = _NativeQueue(
        '${_record(_nbe, _debit('4512', 'FIRST', '10.00'))}\n',
      )..ackFails = true;

      await drain(queue);
      // رسالة جديدة بتوصل والدفعة القديمة لسه منتظرة: بتروح للوارد مش للمعالجة.
      queue.append('${_record(_nbe, _debit('4512', 'SECOND', '20.00'))}\n');
      queue.ackFails = false;

      final InboxDrainResult pass = await drain(queue);
      expect(pass.batches, 2);
      expect(await db.getTransactions(), hasLength(2));
    });
  });

  group('a corrupt or partial batch', () {
    test(
      'a torn last record keeps the whole batch on disk and imports nothing',
      () async {
        final _NativeQueue queue = _NativeQueue(
          '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'))}\n'
          '{"sender":"NBE","body":"تم خصم مبلغ 100.00 جم من بطاقتك ***4512 ل',
        );

        final InboxDrainResult result = await drain(queue);
        expect(result.error, isA<FormatException>());
        expect(result.saved, 0);
        expect(queue.ackCalls, 0);
        expect(queue.pending, isNotNull);
        expect(await db.getTransactions(), isEmpty);
      },
    );

    test(
      'an unreadable record does not stop the queue once it can be quarantined',
      () async {
        await account();
        // الدفعة اللي فيها الرسالة المش مقروءة بتتعطل الأول (الفتحة اللي قبل
        // الإصلاح)، وبعدين بتوصل رسالة جديدة وهي لسه منتظرة.
        final _NativeQueue queue = _NativeQueue(
          '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'))}\n'
          '${_record(_nbe, 'كود التحقق الخاص بك 123456، متشاركوش مع حد')}\n',
        )..ackFails = true;
        await drain(queue);
        queue.ackFails = false;
        queue.append('${_record(_nbe, _debit('4512', 'SHOP', '25.00'))}\n');

        // الفتحة اللي بعدها: الرسالة المش مقروءة بتروح المراجعة، الدفعة بتتفك،
        // والرسالة اللي وصلت بعدها بتتستورد في نفس الفتحة.
        final InboxDrainResult result = await drain(
          queue,
          quarantine: db.quarantineRejectedMessages,
        );

        expect(result.rejected, hasLength(1));
        expect(result.quarantined, 1);
        expect(result.error, isNull);
        expect(result.batches, 2);
        expect(queue.pending, isNull);
        expect(queue.source.isEmpty, isTrue);
        expect(await db.getTransactions(), hasLength(2));
        // الرسالة اللي المحلّل رفضها محفوظة بنصها في قايمة المراجعة.
        expect(await db.pendingReviewCount(), 1);
        final List<ReviewMessage> review = await db.pendingReviewMessages();
        expect(review.single.body, contains('123456'));
      },
    );

    test(
      'without a quarantine handler the batch stays and later messages wait',
      () async {
        await account();
        final _NativeQueue queue = _NativeQueue(
          '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'))}\n'
          '${_record(_nbe, 'كود التحقق الخاص بك 123456')}\n',
        )..ackFails = true;
        await drain(queue);
        queue.ackFails = false;
        queue.append('${_record(_nbe, _debit('4512', 'SHOP', '25.00'))}\n');

        // من غير معالج: الدفعة بتفضل هي اللي بتترجع كل فتحة، والرسالة الجديدة
        // بتقعد في الوارد ومحدش بياخدها.
        final InboxDrainResult result = await drain(queue);
        expect(result.hasRejected, isTrue);
        expect(result.quarantined, 0);
        expect(result.batches, 1);
        expect(queue.pending, isNotNull);
        expect(
          queue.source.isNotEmpty,
          isTrue,
          reason: 'the newer batch is still in the inbound file',
        );
        expect(await db.getTransactions(), hasLength(1));
      },
    );

    test(
      'a quarantine that fails keeps the batch instead of dropping it',
      () async {
        await account();
        final _NativeQueue queue = _NativeQueue(
          '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'))}\n'
          '${_record(_nbe, 'كود التحقق الخاص بك 123456')}\n',
        );

        final InboxDrainResult result = await drain(
          queue,
          quarantine: (List<InboxSms> rejected) async =>
              throw StateError('review queue unavailable'),
        );

        expect(result.error, isNotNull);
        expect(result.hasRejected, isTrue);
        expect(queue.ackCalls, 0);
        expect(queue.pending, isNotNull);
      },
    );

    test(
      'a batch with no readable record at all is not acknowledged',
      () async {
        await account();
        final _NativeQueue queue = _NativeQueue('not json at all\n');
        final InboxDrainResult result = await drain(
          queue,
          quarantine: db.quarantineRejectedMessages,
        );
        expect(result.error, isA<FormatException>());
        expect(queue.ackCalls, 0);
        expect(queue.pending, isNotNull);
      },
    );
  });

  group('a record with no body is counted, not dropped in silence', () {
    test('an empty-body record is reported and the batch still drains', () async {
      await account();
      final _NativeQueue queue = _NativeQueue(
        '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'))}\n'
        '${json.encode(<String, Object>{'sender': _nbe, 'body': '', 'received_at': '2026-12-14T20:00:00.000', 'parts': 1, 'source': 'sms_receiver'})}\n',
      );

      final InboxDrainResult result = await drain(
        queue,
        quarantine: db.quarantineRejectedMessages,
      );

      expect(result.malformed, 1);
      expect(result.error, isNull);
      expect(result.saved, 1);
      expect(queue.pending, isNull);
      expect(await db.getTransactions(), hasLength(1));
    });

    test('a batch of nothing but empty bodies is counted and released', () async {
      final _NativeQueue queue = _NativeQueue(
        '${json.encode(<String, Object>{'sender': _nbe, 'body': '', 'received_at': '2026-12-14T20:00:00.000', 'parts': 1, 'source': 'sms_receiver'})}\n',
      );
      final InboxDrainResult result = await drain(
        queue,
        quarantine: db.quarantineRejectedMessages,
      );
      expect(result.malformed, 1);
      expect(result.saved, 0);
      expect(queue.pending, isNull);
      expect(await db.getTransactions(), isEmpty);
    });
  });

  group('quarantine: what was kept is what decides', () {
    // رسالة فيها مبلغ حقيقي وكلمة بتمنع الاستيراد («رمز التحقق»): المحلّل
    // بيرفضها، وهي بالظبط اللي مينفعش تضيع.
    const String otpWithAmount =
        'رمز التحقق 123456 لخصم مبلغ 100.00 جم من بطاقتك ***4512 لدى CARREFOUR';

    test(
      'a message with a blocking keyword is kept and marked ignored',
      () async {
        await account();
        final _NativeQueue queue = _NativeQueue(
          '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'))}\n'
          '${_record(_nbe, otpWithAmount)}\n',
        );

        final InboxDrainResult result = await drain(
          queue,
          quarantine: db.quarantineRejectedMessages,
        );

        expect(result.rejected, hasLength(1));
        expect(result.quarantined, 1);
        expect(queue.pending, isNull, reason: 'the queue keeps moving');
        expect(await db.getTransactions(), hasLength(1));

        final Database raw = await db.database;
        final List<Map<String, Object?>> rows = await raw.query(
          'sms_review_queue',
        );
        expect(rows, hasLength(1));
        expect(rows.single['body'], otpWithAmount);
        expect(
          rows.single['status'],
          'ignored',
          reason: 'a copy exists without cluttering the review queue',
        );
        expect(await db.pendingReviewCount(), 0);
      },
    );

    test('an ignored row maps as ignored, not as pending work', () async {
      await account();
      final _NativeQueue queue = _NativeQueue(
        '${_record(_nbe, otpWithAmount)}\n',
      );
      await drain(queue, quarantine: db.quarantineRejectedMessages);

      final Database raw = await db.database;
      final ReviewMessage mapped = ReviewMessage.fromRow(
        (await raw.query('sms_review_queue')).single,
      );
      expect(mapped.status, ReviewStatus.ignored);
      expect(
        mapped.status,
        isNot(ReviewStatus.pending),
        reason: 'a kept copy must not read as work waiting for him',
      );
      expect(mapped.body, otpWithAmount);
      expect(await db.pendingReviewCount(), 0);
    });

    test('a handler that stores nothing does not release the batch', () async {
      await account();
      final _NativeQueue queue = _NativeQueue(
        '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'))}\n'
        '${_record(_nbe, otpWithAmount)}\n',
      );

      final InboxDrainResult result = await drain(
        queue,
        quarantine: (List<InboxSms> rejected) async => 0,
      );

      expect(result.error, isA<InboxQuarantineIncomplete>());
      expect(result.quarantined, 0);
      expect(
        queue.ackCalls,
        0,
        reason: 'nothing was kept, so nothing is deleted',
      );
      expect(queue.pending, isNotNull);
      final Database raw = await db.database;
      expect(await raw.query('sms_review_queue'), isEmpty);
    });

    test('a partial handler does not release the batch either', () async {
      await account();
      final _NativeQueue queue = _NativeQueue(
        '${_record(_nbe, otpWithAmount)}\n${_record(_nbe, otpWithAmount, at: DateTime(2026, 12, 14, 20, 1))}\n',
      );

      final InboxDrainResult result = await drain(
        queue,
        quarantine: (List<InboxSms> rejected) async => rejected.length - 1,
      );

      expect(result.error, isA<InboxQuarantineIncomplete>());
      expect(result.quarantined, 1);
      expect(queue.ackCalls, 0);
      expect(queue.pending, isNotNull);
    });

    test(
      'a crash between quarantine and ack leaves one row per message',
      () async {
        await account();
        final _NativeQueue queue = _NativeQueue(
          '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'))}\n'
          '${_record(_nbe, otpWithAmount)}\n',
        )..ackFails = true;

        final InboxDrainResult first = await drain(
          queue,
          quarantine: db.quarantineRejectedMessages,
        );
        expect(first.quarantined, 1);
        expect(first.stoppedOnAckFailure, isTrue);
        expect(queue.pending, isNotNull, reason: 'the batch was not released');
        final Database raw = await db.database;
        expect(await raw.query('sms_review_queue'), hasLength(1));

        // إعادة تشغيل: الصف موجود بالفعل، فالعدّاد كامل والدفعة بتتفك، ومفيش
        // صف تاني بيتكتب لنفس الرسالة.
        queue.ackFails = false;
        final InboxDrainResult second = await drain(
          queue,
          quarantine: db.quarantineRejectedMessages,
        );
        expect(
          second.quarantined,
          1,
          reason: 'a row already there still counts as kept',
        );
        expect(second.stoppedOnAckFailure, isFalse);
        expect(queue.pending, isNull);
        expect(await raw.query('sms_review_queue'), hasLength(1));
        expect(await db.getTransactions(), hasLength(1));
      },
    );
  });

  group('two senders at once', () {
    test(
      'one batch from two senders imports both, each on its own account',
      () async {
        final int nbe = await account(bank: _nbe, tail: '4512');
        final int cib = await account(bank: _cib, tail: '4512');
        final DateTime at = DateTime(2026, 12, 14, 20, 0);
        final _NativeQueue queue = _NativeQueue(
          '${_record(_nbe, _debit('4512', 'CARREFOUR', '100.00'), at: at)}\n'
          '${_record(_cib, _debit('4512', 'CARREFOUR', '100.00'), at: at)}\n',
        );

        final InboxDrainResult result = await drain(queue);

        expect(result.saved, 2);
        expect(await db.getTransactions(), hasLength(2));
        expect(await balanceOf(nbe), 900.0);
        expect(await balanceOf(cib), 900.0);
      },
    );

    test('the same sender and body in two separate segments stays one record', () async {
      // رسالة متعددة الأجزاء: سجل واحد بأجزاء ٣، مش ٣ رسايل.
      final List<InboxSms> parsed = parseInbox(
        '${_record(_nbe, 'تم خصم مبلغ 100.00 جم من بطاقتك ***4512 لدى CARREFOUR', parts: 3)}\n',
      );
      expect(parsed, hasLength(1));
      expect(parsed.single.parts, 3);
    });
  });

  group('base64url message ids', () {
    test('an id round-trips the exact body, including Arabic and symbols', () {
      const String body = 'تم خصم 100.00 جم / رصيدك 900.00 جم؟ ✓';
      final InboxSms sms = parseInbox('${_record(_nbe, body)}\n').single;
      final String encoded = sms.id.split('|').last;
      expect(utf8.decode(base64Url.decode(encoded)), body);
    });

    test('ids never carry +, / or padding', () {
      // النصوص دي بتطلع + و / في base64 العادي، والـbase64url بيستبدلهم.
      for (final String body in <String>[
        '~~~~>>>>????',
        'تم خصم 100.00 جم لدى CARREFOUR?>>~',
        'a?b~c>d',
      ]) {
        final String id = parseInbox('${_record(_nbe, body)}\n').single.id;
        expect(id.contains('+'), isFalse, reason: body);
        expect(id.contains('/'), isFalse, reason: body);
        // آخر جزء من المعرّف هو نص الرسالة بترميز base64url بالحرف.
        expect(id.split('|').last, base64Url.encode(utf8.encode(body)));
      }
    });

    test(
      'ids differ for a different sender, a different time or a different body',
      () {
        final DateTime at = DateTime(2026, 12, 14, 20, 0);
        final String a = parseInbox('${_record(_nbe, 'x', at: at)}\n')
            .single
            .id;
        final String b = parseInbox('${_record(_cib, 'x', at: at)}\n')
            .single
            .id;
        final String c = parseInbox(
          '${_record(_nbe, 'x', at: at.add(const Duration(seconds: 1)))}\n',
        ).single.id;
        final String d = parseInbox('${_record(_nbe, 'x ', at: at)}\n')
            .single
            .id;
        expect(<String>{a, b, c, d}, hasLength(4));
      },
    );

    test('the same batch parsed twice gives the same ids', () {
      final String batch =
          '${_record(_nbe, 'تم خصم 100.00 جم')}\n${_record(_cib, 'تم خصم 100.00 جم')}\n';
      expect(
        parseInbox(batch).map((InboxSms m) => m.id).toList(),
        parseInbox(batch).map((InboxSms m) => m.id).toList(),
      );
    });

    test(
      'a duplicate is recognised from the id alone, without the database',
      () {
        final String batch = '${_record(_nbe, 'تم خصم 100.00 جم')}\n';
        final List<InboxSms> first = parseInbox(batch);
        final List<InboxSms> second = parseInbox(batch);
        expect(
          newOnly(second, first.map((InboxSms m) => m.id).toSet()),
          isEmpty,
        );
      },
    );
  });
}
