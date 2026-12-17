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
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'db_isolation.dart';

/// إشعار بنك عادي: خصم بمبلغ متغيّر، عشان كل إشعار يبقى عملية مختلفة ومفيش
/// تكرار يتلغي.
String bankNotificationBody(int amount) =>
    'تم خصم مبلغ $amount.00 جم من بطاقتك ***1234 لدى CARREFOUR. '
    'رصيدك الحالي 9,000.00 جم';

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
        expect(bank, isNotNull,
            reason: '${row.key}: رقم ${row.value.bankNumber} مش على السجل');
        expect(bank!.nameAr.trim(), isNotEmpty,
            reason: '${row.key}: البنك رقم ${row.value.bankNumber} من غير اسم');
        expect(bank.codes, isNotEmpty,
            reason: '${row.key}: البنك من غير أي كود لاتيني');
        expect(row.value.appName.trim(), isNotEmpty,
            reason: '${row.key}: التطبيق من غير اسم من المتجر');
      }
    });

    test('الحزم مكتوبة بصيغة حزمة أندرويد', () {
      final RegExp pattern =
          RegExp(r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$');
      for (final String packageName in kBankNotificationSources.keys) {
        expect(pattern.hasMatch(packageName), isTrue,
            reason: '«$packageName» مش اسم حزمة أندرويد');
      }
    });

    test('البنوك المختلفة ليها أرقام من السجل، والمحافظ فوق السجل', () {
      for (final MapEntry<String, BankNotificationSource> row
          in kBankNotificationSources.entries) {
        final int number = row.value.bankNumber;
        expect(number >= 1 && number <= 107, isTrue, reason: row.key);
      }
    });

    test('إنستاباي لسه في القايمة — كان الشغّال الوحيد قبل الإصلاح', () {
      expect(bankNotificationSource('com.egyptianbanks.instapay'), isNotNull);
      expect(
        bankNotificationSource('com.egyptianbanks.instapay')!.bankNumber,
        105,
      );
    });
  });

  group('الفلترة', () {
    test('إشعار من كل تطبيق بنك مؤكد بيتقرا في الحالتين', () {
      for (final String packageName in kBankNotificationSources.keys) {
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
      final BankNotificationSource cib =
          bankNotificationSource('com.cibeg.ddc1.digitalbanking.live')!;
      expect(notificationSenderName(cib, 'تنبيه'), 'CIB');
      expect(notificationSenderName(cib, 'معاملة جديدة'), 'CIB');
      expect(notificationSenderName(cib, null), 'CIB');
      expect(bankEntryFor(notificationSenderName(cib, 'تنبيه'))!.number, 10);
    });

    test('العنوان اللي بيسمّي بنك بيفضل زي ما هو', () {
      final BankNotificationSource nbe =
          bankNotificationSource('com.ofss.obdx.and.nbe.com.eg')!;
      expect(notificationSenderName(nbe, 'NBE'), 'NBE');
      expect(notificationSenderName(nbe, 'CIB'), 'CIB',
          reason: 'التطبيق اللي بيقول اسم بنك بيتصدّق، مش بنستبدله');
    });

    test('كل حزمة في الخريطة ليها مُرسل بيتعرّف على السجل', () {
      for (final MapEntry<String, BankNotificationSource> row
          in kBankNotificationSources.entries) {
        final String sender = notificationSenderName(row.value, 'تنبيه');
        expect(sender.trim(), isNotEmpty, reason: row.key);
        final BankEntry? bank = bankEntryFor(sender);
        expect(bank, isNotNull, reason: '${row.key}: «$sender» مش على السجل');
        expect(bank!.number, row.value.bankNumber,
            reason: '${row.key}: المُرسل «$sender» رجع لبنك تاني');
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
          save: db.processIncomingSms,
        );
        expect(saved, isTrue, reason: '${row.key} ماسجّلش معاملة');
      }
      final List<Map<String, dynamic>> rows = await db.getTransactions();
      expect(rows.length, kBankNotificationSources.length,
          reason: 'كل حزمة = معاملة واحدة، مفيش صف زيادة ولا ناقص');
      // كل مبلغ مرة واحدة: مفيش حزمة سجّلت مرتين ومبلغها اتكرر.
      final Set<Object?> amounts =
          rows.map((Map<String, dynamic> r) => r['amount']).toSet();
      expect(amounts.length, rows.length);
    });

    test('نفس الإشعار مرتين بيسجّل معاملة واحدة', () async {
      for (int i = 0; i < 2; i += 1) {
        await NotificationTrackerService.handleNotification(
          'com.cibeg.ddc1.digitalbanking.live',
          title: 'CIB',
          content: bankNotificationBody(500),
          smsPermissionGranted: true,
          save: db.processIncomingSms,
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
          return true;
        },
      );
      expect(saved, isFalse);
      expect(sent, isEmpty, reason: 'النص مايتقراش أصلًا، مش يتقرا ويتفلتر');
      expect(await db.getTransactions(), isEmpty);
    });

    test('إشعار تطبيق رسايل بيتساب للصندوق لما الصلاحية موجودة', () async {
      final List<String> sent = <String>[];
      Future<bool> spy(String sender, String body) async {
        sent.add('$sender|$body');
        return true;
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
      expect(sent.single, startsWith('CIB|'),
          reason: 'تطبيق الرسايل بيسيب المُرسل زي ما التطبيق قاراه');
    });

    test('إشعار بنك بيتسجّل على بنكه، مش على كلمة «تنبيه»', () async {
      await NotificationTrackerService.handleNotification(
        'com.ofss.obdx.and.nbe.com.eg',
        title: 'تنبيه',
        content: bankNotificationBody(900),
        smsPermissionGranted: true,
        save: db.processIncomingSms,
      );
      final Map<String, dynamic> row = (await db.getTransactions()).single;
      // التطبيق بيخزّن المُرسل بحروف صغيرة، فالمقارنة بتتطوّل من الحالتين.
      expect('${row['source_sender']}'.toUpperCase(), 'NBE');
      expect(bankNumberFor('${row['source_sender']}'), 2);
    });
  });
}
