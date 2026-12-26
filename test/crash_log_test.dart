// القيد الصارم: سجل الأعطال هيسافر في إيميل، فممنوع يحتوي على أي بيانات
// شخصية. الاختبارات دي بتثبت التنضيف والحجم والكتابة.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/crash_log.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('digits, amounts, emails and phone numbers never reach the log', () {
    final String dirty =
        'تم خصم 2,500.00 جم من بطاقتك 6520 لدى CARREFOUR. '
        'الرصيد 18450.00 EGP. راسل support@bank.example أو 01012345678. '
        'رقم العملية 610948990';
    final String clean = sanitizeForLog(dirty);

    expect(clean, isNot(contains('6520')));
    expect(clean, isNot(contains('18450')));
    expect(clean, isNot(contains('2,500')));
    expect(clean, isNot(contains('610948990')));
    expect(clean, isNot(contains('support@bank.example')));
    expect(clean, isNot(contains('01012345678')));
    expect(clean, contains('[أرقام]'));
  });

  test('amounts are stripped in both directions and in Arabic digits', () {
    // «٢٥٠ ج.م» و«EGP 250» و«250» لوحدها — كلها مبالغ حقيقية من رسالة بنك.
    for (final String dirty in <String>[
      'تم خصم ٢٥٠ ج.م من بطاقتك',
      'تم خصم ٢٥٠٫٠٠ ج.م من بطاقتك',
      'EGP 250 withdrawal',
      'تم خصم 250 من حسابك',
      'amount 250.00 rejected',
    ]) {
      final String clean = sanitizeForLog(dirty);
      expect(clean, isNot(contains('250')), reason: dirty);
      expect(clean, isNot(contains('٢٥٠')), reason: dirty);
    }
  });

  test('the stack keeps line numbers so the log stays useful', () {
    final String entry = formatCrashEntry(
      when: DateTime(2026, 12, 12, 1, 2, 3),
      screen: 'الرئيسية',
      kind: 'platform',
      detail: 'Bad state: card 4512 for amount 250.00',
      stack: '#0 main (package:smart_bank_tracker_egypt/main.dart:1768:3)',
    );
    expect(entry, contains('main.dart:1768:3'));
    expect(entry, isNot(contains('4512')));
    expect(entry, isNot(contains('250.00')));
  });

  test('a long message body is cut down', () {
    final String longText = 'أ' * 5000;
    final String clean = sanitizeForLog(longText);
    expect(clean.length, lessThan(5000));
  });

  test('an entry carries time, version, screen and kind', () {
    final String entry = formatCrashEntry(
      when: DateTime(2026, 12, 12, 1, 2, 3),
      screen: 'المحفظة',
      kind: 'framework',
      detail: 'Null check operator used on a null value for card 4512',
      stack: '#0 main (package:app/main.dart:10:3)',
    );
    expect(entry, contains('2026-12-12 01:02:03'));
    expect(entry, contains('v$kAppVersion'));
    expect(entry, contains('framework'));
    expect(entry, contains('المحفظة'));
    expect(entry, contains('Null check operator'));
    expect(entry, isNot(contains('4512')));
  });

  test('entries are appended and the file is trimmed when it grows', () async {
    final Directory dir = await Directory.systemTemp.createTemp('crash-log');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final String path = '${dir.path}/crash_log.txt';
    final CrashLogger logger = CrashLogger(path: path, maxBytes: 4000);

    for (var i = 0; i < 40; i++) {
      await logger.record(
        kind: 'platform',
        detail: 'خطأ رقم $i مع أرقام 1234567890 في السطر',
        stack: '#0 frame',
      );
    }

    final File file = File(path);
    expect(await file.exists(), isTrue);
    final int size = await file.length();
    expect(
      size,
      lessThanOrEqualTo(4000 + 4000),
      reason: 'الملف لازم يتقصّر بدل ما يكبر من غير حد',
    );

    final String content = await logger.read();
    expect(
      content,
      contains('تم قصير السجل'.replaceAll('قصير', 'تقصير')),
      reason: 'علامة التقصير بتتكتب',
    );
    expect(content, isNot(contains('1234567890')));
    // آخر خطأ لازم يكون موجود، والأقدم اتشال.
    expect(content, contains('خطأ رقم 39'));
    expect(content, isNot(contains('خطأ رقم 0 ')));
  });

  test('an empty log reads as empty text', () async {
    final Directory dir = await Directory.systemTemp.createTemp('crash-log');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final CrashLogger logger = CrashLogger(path: '${dir.path}/none.txt');
    expect(await logger.read(), isEmpty);
  });

  test(
    'the file transport writes the log through the injected saver',
    () async {
      String? savedName;
      Uint8List? savedBytes;
      final FileSaveCrashLogTransport transport = FileSaveCrashLogTransport(
        saver: ({required String fileName, required Uint8List bytes}) async {
          savedName = fileName;
          savedBytes = bytes;
          return '/tmp/$fileName';
        },
      );

      final bool ok = await transport.deliver(
        // ignore: unnecessary_cast
        _FakeContext() as BuildContext,
        'سطر سجل',
      );
      expect(ok, isTrue);
      expect(savedName, endsWith('.txt'));
      expect(utf8.decode(savedBytes!), 'سطر سجل');
    },
  );
}

/// سياق وهمي: النقل ده مش بيستخدم context فعلياً.
class _FakeContext implements BuildContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
