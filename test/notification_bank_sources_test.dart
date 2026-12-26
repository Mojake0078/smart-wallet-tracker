// إشعارات تطبيقات البنوك: القايمة والمسار.
//
// المشكلة اللي الملف ده بيقفلها: القايمة القديمة كانت فيها إنستاباي وثلاث
// تطبيقات رسايل وبس، فأي إشعار من تطبيق بنك حقيقي (الأهلي، مصر، CIB...) كان
// بيرجع false وبيتساب. الميزة باسم «قراءة إشعارات تطبيقات البنوك» وكانت
// بتشتغل مع إنستاباي لوحده.
//
// وكل اختبار هنا بيمشي المسار الحقيقي (`handleNotification`)، مش بيسأل القايمة
// لوحدها: الفلترة والمُرسل والتسجيل كلهم في نفس الطريق.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/notification_sources.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

/// إشعار بنك عادي: خصم بمبلغ متغيّر، عشان كل إشعار يبقى عملية مختلفة ومفيش
/// تكرار يتلغي.
String bankNotificationBody(int amount) =>
    'تم خصم مبلغ $amount.00 جم من بطاقتك ***1234 لدى CARREFOUR. '
    'رصيدك الحالي 9,000.00 جم';

/// حفظ حقيقي في قاعدة الاختبار، بنفس توقيع handleNotification في التطبيق.
Future<InboxImportOutcome> Function(String sender, String body) _saveInto(
  DatabaseService db,
) =>
    (String sender, String body) async =>
        await db.processIncomingSms(sender, body)
        ? InboxImportOutcome.saved
        : InboxImportOutcome.duplicate;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('القايمة', () {
    test('كل حزمة في الخريطة ليها بنك باسم على سجل البنك المركزي', () {
      expect(kBankNotificationSources, isNotEmpty);
      for (final MapEntry<String, BankNotificationSource> row
          in kBankNotificationSources.entries) {
        final BankEntry? bank = bankEntryByNumber(row.value.bankNumber);
        expect(
          bank,
          isNotNull,
          reason: '${row.key}: رقم ${row.value.bankNumber} مش على السجل',
        );
        expect(
          bank!.nameAr.trim(),
          isNotEmpty,
          reason: '${row.key}: البنك رقم ${row.value.bankNumber} من غير اسم',
        );
        expect(
          bank.codes,
          isNotEmpty,
          reason: '${row.key}: البنك من غير أي كود لاتيني',
        );
        expect(
          row.value.appName.trim(),
          isNotEmpty,
          reason: '${row.key}: التطبيق من غير اسم من المتجر',
        );
      }
    });

    test('الحزم مكتوبة بصيغة حزمة أندرويد', () {
      final RegExp pattern = RegExp(
        r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$',
      );
      for (final String packageName in kBankNotificationSources.keys) {
        expect(
          pattern.hasMatch(packageName),
          isTrue,
          reason: '«$packageName» مش اسم حزمة أندرويد',
        );
      }
      for (final String packageName in kUnattributedNotificationPackages) {
        expect(
          pattern.hasMatch(packageName),
          isTrue,
          reason: '«$packageName» مش اسم حزمة أندرويد',
        );
      }
    });

    test('حزمة مش منسوبة لبنك مالهاش سطر في الخريطة', () {
      for (final String packageName in kUnattributedNotificationPackages) {
        expect(
          kBankNotificationSources.containsKey(packageName),
          isFalse,
          reason: '$packageName: يا منسوبة يا لأ، مش الاتنين',
        );
      }
    });

    test('إنستاباي بيتقرا بس مابيتنسبش لبنك', () {
      const String instapay = 'com.egyptianbanks.instapay';
      expect(isUnattributedNotificationPackage(instapay), isTrue);
      expect(
        bankNotificationSource(instapay),
        isNull,
        reason: 'إنستاباي شبكة بين البنوك، والحزمة مابتقولش بنك',
      );
    });

    test('تطبيقات الشركة اللي فيها محفظة مش في القايمة', () {
      // فودافون كاش واتصالات كاش وأورنج كاش محفظتهم جوه تطبيق الشركة اللي
      // بيبعت فواتير وعروض كمان — الحزمة دي مش معزولة، فمابتدخلش.
      for (final String packageName in <String>[
        'com.emeint.android.myservices',
        'com.etisalat.flous',
        'com.orange.mobinilandme',
      ]) {
        expect(
          bankNotificationSource(packageName),
          isNull,
          reason: packageName,
        );
        expect(
          isUnattributedNotificationPackage(packageName),
          isFalse,
          reason: packageName,
        );
        expect(
          NotificationTrackerService.shouldReadNotification(
            packageName,
            smsPermissionGranted: false,
          ),
          isFalse,
          reason: '$packageName: تطبيق شركة، مش تطبيق بنك',
        );
      }
    });
  });

  group('الفلترة', () {
    test('إشعار من كل تطبيق بنك مؤكد بيتقرا في الحالتين', () {
      final Set<String> readable = <String>{
        ...kBankNotificationSources.keys,
        ...kUnattributedNotificationPackages,
      };
      expect(readable.length, 36, reason: '35 تطبيق بنك/محفظة + إنستاباي');
      for (final String packageName in readable) {
        for (final bool granted in <bool>[true, false]) {
          expect(
            NotificationTrackerService.shouldReadNotification(
              packageName,
              smsPermissionGranted: granted,
            ),
            isTrue,
            reason: '$packageName اتساب (صلاحية الرسايل: $granted)',
          );
        }
      }
    });

    test('تطبيق مش في القايمة مايتقراش — مش «أي حزمة»', () {
      for (final String packageName in <String>[
        'com.whatsapp',
        'com.example.fakebank',
        'com.android.chrome',
        '',
      ]) {
        expect(
          NotificationTrackerService.shouldReadNotification(
            packageName,
            smsPermissionGranted: false,
          ),
          isFalse,
          reason: packageName,
        );
      }
    });
  });

  group('المُرسل', () {
    test('عنوان الإشعار اللي مش اسم بنك بياخد كود البنك من الحزمة', () {
      final BankNotificationSource cib = bankNotificationSource(
        'com.cibeg.ddc1.digitalbanking.live',
      )!;
      expect(notificationSenderName(cib, 'تنبيه'), 'CIB');
      expect(notificationSenderName(cib, 'معاملة جديدة'), 'CIB');
      expect(notificationSenderName(cib, null), 'CIB');
      expect(bankEntryFor(notificationSenderName(cib, 'تنبيه'))!.number, 10);
    });

    test('العنوان اللي بيسمّي بنك بيفضل زي ما هو', () {
      final BankNotificationSource nbe = bankNotificationSource(
        'com.ofss.obdx.and.nbe.com.eg',
      )!;
      expect(notificationSenderName(nbe, 'NBE'), 'NBE');
      expect(
        notificationSenderName(nbe, 'CIB'),
        'CIB',
        reason: 'التطبيق اللي بيقول اسم بنك بيتصدّق، مش بنستبدله',
      );
    });

    test('كل حزمة في الخريطة ليها مُرسل بيتعرّف على السجل', () {
      for (final MapEntry<String, BankNotificationSource> row
          in kBankNotificationSources.entries) {
        final String sender = notificationSenderName(row.value, 'تنبيه');
        expect(sender.trim(), isNotEmpty, reason: row.key);
        final BankEntry? bank = bankEntryFor(sender);
        expect(bank, isNotNull, reason: '${row.key}: «$sender» مش على السجل');
        expect(
          bank!.number,
          row.value.bankNumber,
          reason: '${row.key}: المُرسل «$sender» رجع لبنك تاني',
        );
      }
    });
  });

  group('التسجيل', () {
    late DatabaseService db;

    setUp(() async {
      db = await DatabaseService.openForTesting();
    });

    tearDown(() async {
      await db.closeForTesting();
    });

    test('إشعار من كل تطبيق بنك بيسجّل معاملة واحدة بالظبط', () async {
      int amount = 100;
      for (final MapEntry<String, BankNotificationSource> row
          in kBankNotificationSources.entries) {
        amount += 1;
        final bool saved = await NotificationTrackerService.handleNotification(
          row.key,
          title: 'تنبيه',
          content: bankNotificationBody(amount),
          smsPermissionGranted: true,
          save: _saveInto(db),
        );
        expect(saved, isTrue, reason: '${row.key} ماسجّلش معاملة');
      }
      final List<Map<String, dynamic>> rows = await db.getTransactions();
      expect(
        rows.length,
        kBankNotificationSources.length,
        reason: 'كل حزمة = معاملة واحدة، مفيش صف زيادة ولا ناقص',
      );
      // كل مبلغ مرة واحدة: مفيش حزمة سجّلت مرتين ومبلغها اتكرر.
      final Set<Object?> amounts = rows
          .map((Map<String, dynamic> r) => r['amount'])
          .toSet();
      expect(amounts.length, rows.length);
    });

    test('إشعار إنستاباي بيتسجّل مرة واحدة ومن غير بنك من عندنا', () async {
      const String instapay = 'com.egyptianbanks.instapay';
      final bool saved = await NotificationTrackerService.handleNotification(
        instapay,
        title: 'InstaPay',
        content:
            'تم تنفيذ معاملة تحويل لحظي بمبلغ 2,500.00 جم إلى '
            'ahmed.ali@instapay بنجاح. رقم المرجع 610948271.',
        smsPermissionGranted: true,
        save: _saveInto(db),
      );
      expect(saved, isTrue);
      final Map<String, dynamic> row = (await db.getTransactions()).single;
      expect(
        '${row['source_sender']}'.toLowerCase(),
        'instapay',
        reason: 'الشبكة مش بنك: المُرسل هو اللي الإشعار قاله',
      );
      expect(
        bankNumberFor('${row['source_sender']}'),
        105,
        reason: 'التحليل بيعرف إنها محفظة من السجل، من غير ما الحزمة تقول',
      );
    });

    test('نفس الإشعار مرتين بيسجّل معاملة واحدة', () async {
      for (int i = 0; i < 2; i += 1) {
        await NotificationTrackerService.handleNotification(
          'com.cibeg.ddc1.digitalbanking.live',
          title: 'CIB',
          content: bankNotificationBody(500),
          smsPermissionGranted: true,
          save: _saveInto(db),
        );
      }
      expect((await db.getTransactions()).length, 1);
    });

    test('إشعار من حزمة مش في القايمة مابيوصلش للمحلل خالص', () async {
      final List<String> sent = <String>[];
      final bool saved = await NotificationTrackerService.handleNotification(
        'com.whatsapp',
        title: 'CIB',
        content: bankNotificationBody(300),
        smsPermissionGranted: false,
        save: (String sender, String body) async {
          sent.add('$sender|$body');
          return InboxImportOutcome.saved;
        },
      );
      expect(saved, isFalse);
      expect(sent, isEmpty, reason: 'النص مايتقراش أصلًا، مش يتقرا ويتفلتر');
      expect(await db.getTransactions(), isEmpty);
    });

    test('إشعار تطبيق رسايل بيتساب للصندوق لما الصلاحية موجودة', () async {
      final List<String> sent = <String>[];
      Future<InboxImportOutcome> spy(String sender, String body) async {
        sent.add('$sender|$body');
        return InboxImportOutcome.saved;
      }

      final bool withPermission =
          await NotificationTrackerService.handleNotification(
            'com.google.android.apps.messaging',
            title: 'CIB',
            content: bankNotificationBody(700),
            smsPermissionGranted: true,
            save: spy,
          );
      expect(withPermission, isFalse);
      expect(sent, isEmpty, reason: 'الرسالة دي واصلة من الصندوق');

      final bool withoutPermission =
          await NotificationTrackerService.handleNotification(
            'com.google.android.apps.messaging',
            title: 'CIB',
            content: bankNotificationBody(800),
            smsPermissionGranted: false,
            save: spy,
          );
      expect(withoutPermission, isTrue);
      expect(
        sent.single,
        startsWith('CIB|'),
        reason: 'تطبيق الرسايل بيسيب المُرسل زي ما التطبيق قاراه',
      );
    });

    test('إشعار بنك بيتسجّل على بنكه، مش على كلمة «تنبيه»', () async {
      await NotificationTrackerService.handleNotification(
        'com.ofss.obdx.and.nbe.com.eg',
        title: 'تنبيه',
        content: bankNotificationBody(900),
        smsPermissionGranted: true,
        save: _saveInto(db),
      );
      final Map<String, dynamic> row = (await db.getTransactions()).single;
      // التطبيق بيخزّن المُرسل بحروف صغيرة، فالمقارنة بتتطوّل من الحالتين.
      expect('${row['source_sender']}'.toUpperCase(), 'NBE');
      expect(bankNumberFor('${row['source_sender']}'), 2);
    });
  });
}
