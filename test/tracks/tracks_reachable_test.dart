// كل مسار في ORA لازم يكون مفتوح من التطبيق نفسه، مش موجود في الكود بس.
//
// الاختبار بيدخل من شاشة الإعدادات زي المستخدم: يفتح التطبيق، يروح للإعدادات،
// يلاقي صف المسار، يدوس عليه، ويتأكد إن شاشة المسار ظهرت. صف مش موجود = المسار
// مش متسجل في `oraTracks`، ودوسة مش بتفتح حاجة = الصف متسجل بشاشة غلط.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/tracks/assistant/assistant_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/data_hub_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/hub_screen.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_track.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/obligations_home_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/track_registry.dart';
import 'package:smart_bank_tracker_egypt/settings_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart';

const List<String> _mockedChannels = <String>[
  'x-slayer/notifications_channel',
  'x-slayer/notifications_event',
  'flutter.baseflow.com/permissions/methods',
  'dev.fluttercommunity.plus/connectivity',
  'dev.fluttercommunity.plus/connectivity_plus',
  'flutter_sms_inbox',
  'smart_wallet/sms_inbox_events',
];

Future<void> _settle(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.pumpWidget(const app.SmartBankTrackerApp());
  await _settle(tester, frames: 10);
  await tester.tap(find.text('الإعدادات').last);
  await _settle(tester, frames: 3);
}

/// بيدوّر على الصف في الإعدادات ويدوس عليه. الصف في آخر الصفحة، فالتمرير جزء من
/// الطريق اللي المستخدم بيمشيه.
Future<void> _tapSettingsRow(WidgetTester tester, Key key) async {
  final Finder row = find.byKey(key);
  final Finder list = find.descendant(
      of: find.byType(SettingsPage), matching: find.byType(ListView));
  for (var i = 0; i < 20 && row.evaluate().isEmpty; i++) {
    await tester.drag(list.first, const Offset(0, -320));
    await tester.pump(const Duration(milliseconds: 120));
  }
  await _settle(tester, frames: 2);
  expect(row, findsOneWidget,
      reason: 'صف الإعدادات $key مش موجود - المسار مش مسجل في oraTracks');
  await tester.ensureVisible(row);
  await tester.pump(const Duration(milliseconds: 120));
  await tester.tap(row);
  await _settle(tester, frames: 6);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  test('the registry holds every track that ships', () {
    expect(oraTracks.map((OraTrack t) => t.id).toList(),
        containsAll(<String>['ingest_a', 'insight', 'data', 'obligations', 'assistant']),
        reason: 'المسارات الأربعة لازم يكونوا في oraTracks');
    for (final OraTrack track in oraTracks) {
      expect(track.arabicTitle.trim(), isNotEmpty,
          reason: 'مسار ${track.id} مالوش عنوان عربي');
    }
  });

  testWidgets('ingest_a opens from settings', (WidgetTester tester) async {
    await _openSettings(tester);
    await _tapSettingsRow(tester, const Key('settings-ora-ingest-a'));
    expect(find.byType(OraIngestHubScreen), findsOneWidget);
  });

  testWidgets('insight opens from settings', (WidgetTester tester) async {
    await _openSettings(tester);
    await _tapSettingsRow(tester, const Key('insight-settings-row'));
    expect(find.byType(InsightHubScreen), findsOneWidget);
  });

  testWidgets('data opens from settings', (WidgetTester tester) async {
    await _openSettings(tester);
    await _tapSettingsRow(tester, const Key('settings-ora-data'));
    expect(find.byType(OraDataHubPage), findsOneWidget);
  });

  testWidgets('obligations opens from settings', (WidgetTester tester) async {
    await _openSettings(tester);
    await _tapSettingsRow(tester, const Key('settings-ora-obligations'));
    expect(find.byType(ObligationsHomePage), findsOneWidget);
  });

  testWidgets('assistant opens from settings', (WidgetTester tester) async {
    await _openSettings(tester);
    await _tapSettingsRow(tester, const Key('settings-ora-assistant'));
    expect(find.byType(AssistantPage), findsOneWidget);
  });
}
