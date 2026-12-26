// قرار صاحب المشروع: التواصل عبر GitHub Issues، والسجل بيتجهّز للمشاركة (مش إيميل).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:smart_bank_tracker_egypt/contact_screen.dart';
import 'package:smart_bank_tracker_egypt/crash_log.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the contact destination is the repo new-issue page', () {
    expect(kContactDestination.isSet, isTrue);
    expect(kContactDestination.kind, ContactKind.url);
    expect(
      kContactDestination.value,
      'https://github.com/Mojake0078/smart-wallet-tracker/issues/new',
    );
    expect(Uri.parse(kContactDestination.value).isScheme('https'), isTrue);
    expect(
      kContactDestination.value,
      isNot(contains('@')),
      reason: 'مفيش أي بريد في التطبيق',
    );
  });

  test(
    'the default transport is the share sheet, not email or a file save',
    () {
      const ContactScreen screen = ContactScreen();
      expect(screen.transport, isA<ShareSheetCrashLogTransport>());
      expect(screen.transport.label, contains('مشاركة'));
    },
  );

  test('the share transport writes the log and hands it over', () async {
    List<XFile>? shared;
    String? subject;
    final ShareSheetCrashLogTransport transport = ShareSheetCrashLogTransport(
      share: (List<XFile> files, String s) async {
        shared = files;
        subject = s;
      },
    );

    final bool ok = await transport.deliver(
      // ignore: unnecessary_cast
      _FakeContext() as BuildContext,
      'سطر السجل',
    );

    expect(ok, isTrue);
    expect(shared, isNotNull);
    expect(shared!.length, 1);
    expect(subject, contains('محفظتي'));
    final File sharedFile = File(shared!.single.path);
    expect(await sharedFile.exists(), isTrue);
    expect(await sharedFile.readAsString(), 'سطر السجل');
    expect(sharedFile.path, endsWith('.txt'));
    await sharedFile.parent.delete(recursive: true);
  });
}

class _FakeContext implements BuildContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
