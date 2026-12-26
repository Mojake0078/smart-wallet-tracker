// شاشة «الجديد» على الشاشة الحقيقية: بتظهر بعد التحديث، ومابتظهرش على تثبيت
// جديد، وبتقفل.
//
// الفحص بيبني نفس `SmartBankTrackerApp` اللي بيتبني على الجهاز، مش نسخة
// مبسطة من الشاشة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_info.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/whats_new.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';
import 'shot_helper.dart';

const List<String> _mockedChannels = <String>[
  'x-slayer/notifications_channel',
  'x-slayer/notifications_event',
  'flutter.baseflow.com/permissions/methods',
  'dev.fluttercommunity.plus/connectivity',
  'dev.fluttercommunity.plus/connectivity_status',
  'dev.fluttercommunity.plus/connectivity_plus',
  'flutter_sms_inbox',
  'smart_wallet/sms_inbox_events',
];

/// التطبيق بيعمل poller كل ٥ ثواني، فـ`pumpAndSettle` عمره ما بيستقر. بنقدّم
/// زمن حقيقي مع كل دورة لحد ما قراءة القاعدة تخلص.
Future<void> _settle(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

Future<void> _forgetSeenVersion() async {
  final dynamic raw = await app.DatabaseService.instance.database;
  await raw.delete(
    'app_meta',
    where: 'key = ?',
    whereArgs: <Object?>[WhatsNewStore.seenVersionKey],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  final String changelogText = File('CHANGELOG.md').readAsStringSync();

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
    setAppChangelogForTesting(parseChangelog(changelogText));
  });

  testWidgets('the sheet prints the changelog lines and closes on «تمام»', (
    WidgetTester tester,
  ) async {
    final List<AppChange> changes = changelogForVersion('1.7.0');
    expect(changes, isNotEmpty);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        // الورقة بتختار لغة سجل التغييرات من لغة الواجهة، فلازم الـMaterialApp
        // يقول اللغة دي زي ما التطبيق الحقيقي بيعمل. من غير الـdelegates اللغة
        // بترجع إنجليزي مهما كتبنا فوق.
        supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => Center(
              child: ElevatedButton(
                onPressed: () => showWhatsNewSheet(
                  context,
                  version: '1.7.0',
                  changes: changes,
                ),
                child: const Text('افتح'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('whats-new-sheet')), findsOneWidget);
    expect(find.text('الجديد في 1.7.0'), findsOneWidget);
    expect(find.text(formatChangelogDate(changes.first.date)), findsOneWidget);
    for (final String line
        in changes.expand((AppChange c) => c.lines).toList()) {
      expect(
        find.text(line),
        findsOneWidget,
        reason: 'كل بند في CHANGELOG لازم يبان في الشاشة: $line',
      );
    }

    await tester.tap(find.byKey(const Key('whats-new-dismiss')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  testWidgets('an upgrade shows it once, and never again for that version', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await _forgetSeenVersion();
      await app.DatabaseService.instance.writeMeta(
        WhatsNewStore.seenVersionKey,
        '1.6.0',
      );
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, rounds: 10);

    expect(
      find.byKey(const Key('whats-new-sheet')),
      findsOneWidget,
      reason: 'أول فتحة بعد التحديث لازم تعرض «الجديد»',
    );
    expect(find.text('الجديد في $kAppVersion'), findsOneWidget);

    await tester.tap(find.byKey(const Key('whats-new-dismiss')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);

    final String? seen = await tester.runAsync<String?>(
      () => app.DatabaseService.instance.readMeta(WhatsNewStore.seenVersionKey),
    );
    expect(
      seen,
      kAppVersion,
      reason: 'النسخة اتسجلت، فمش هتظهر تاني في الفتحة الجاية',
    );

    // فتحة تانية بنفس النسخة: مفيش شاشة.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, rounds: 10);
    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  testWidgets('a fresh install shows no changelog at all', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(_forgetSeenVersion);

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, rounds: 10);

    expect(
      find.byKey(const Key('whats-new-sheet')),
      findsNothing,
      reason: 'أول تثبيت مفيش فيه نسخة قديمة، فمفيش «جديد»',
    );
    final String? seen = await tester.runAsync<String?>(
      () => app.DatabaseService.instance.readMeta(WhatsNewStore.seenVersionKey),
    );
    expect(
      seen,
      kAppVersion,
      reason: 'النسخة اتسجلت عشان أول تحديث حقيقي يعرض',
    );
  });
}
