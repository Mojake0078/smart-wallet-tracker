// لقطات صفحة الاشتراكات بعد إضافة الخصم المتطابق وتذكير التجديد، في الثيمين.
//
// الصفحة بتاخد كل حاجة كـparameter، فالصور بتتقارن من غير قاعدة ولا رسالة بنك.
// الثيم هنا نسخة من ألوان التطبيق (نفس الخلفية والكارت والأساسي) لأن دالة
// الثيم نفسها جوّه main.dart.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/renewal_notifications.dart';
import 'package:smart_bank_tracker_egypt/subscriptions_page.dart';

import 'shot_helper.dart';

final DateTime _now = DateTime(2026, 12, 14, 12);

const List<Map<String, dynamic>> _saved = <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 1,
    'merchant_key': 'NETFLIX',
    'label': 'نتفليكس',
    'amount': 165.0,
    'cadence_days': 30,
    'next_due_at': '2026-12-20T00:00:00.000',
    'enabled': 1,
    'reminder_enabled': 1,
    'reminder_days_before': 2,
  },
  <String, dynamic>{
    'id': 2,
    'merchant_key': 'SPOTIFY',
    'label': 'سبوتيفاي',
    'amount': 79.0,
    'cadence_days': 30,
    'next_due_at': '2026-12-03T00:00:00.000',
    'enabled': 1,
    'reminder_enabled': 0,
    'reminder_days_before': 2,
  },
];

Map<String, dynamic> _charge({
  required int subscriptionId,
  required double amount,
  required double expected,
  required String status,
  required String chargedAt,
}) =>
    <String, dynamic>{
      'id': 100 + subscriptionId,
      'subscription_id': subscriptionId,
      'transaction_id': 50 + subscriptionId,
      'amount': amount,
      'expected_amount': expected,
      'status': status,
      'charged_at': chargedAt,
      'title': 'NETFLIX',
    };

ThemeData _theme(Brightness brightness) {
  final bool dark = brightness == Brightness.dark;
  return ThemeData(
    brightness: brightness,
    useMaterial3: false,
    fontFamily: AppTheme.fontFamily,
    scaffoldBackgroundColor:
        dark ? const Color(0xFF0B1315) : const Color(0xFFF8FAFC),
    cardColor: dark ? const Color(0xFF132024) : Colors.white,
    colorScheme: ColorScheme.fromSeed(
      seedColor: dark ? const Color(0xFF10B981) : const Color(0xFF065F46),
      brightness: brightness,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor:
          dark ? const Color(0xFF0B1315) : const Color(0xFFF8FAFC),
      foregroundColor: dark ? Colors.white : const Color(0xFF0F172A),
      elevation: 0,
    ),
  );
}

Widget _page({
  required Brightness brightness,
  required Map<int, Map<String, dynamic>> charges,
}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _theme(brightness),
      home: SubscriptionsPage(
        suggestions: const <dynamic>[].cast(),
        saved: _saved,
        lastCharges: charges,
        now: _now,
        onConfirm: (_) async {},
        onDismiss: (String key) async {},
        onRemoveSaved: (int id) async {},
        onSetReminder: (int id, bool enabled) async => ReminderToggleResult.granted,
        onSetReminderDays: (int id, int days) async {},
        onUnlinkCharge: (int subscriptionId, int chargeId) async => null,
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAlexandria();
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    for (final String path in <String>[
      '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
      '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
    ]) {
      final Uint8List bytes = File(path).readAsBytesSync();
      final FontLoader loader = FontLoader('Roboto')
        ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
    final Uint8List icons = File(
            '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytesSync();
    final FontLoader iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future<ByteData>.value(ByteData.view(icons.buffer)));
    await iconLoader.load();
  });

  Future<void> shot(WidgetTester tester, String path) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await captureShot(tester, path);
  }

  testWidgets('الاشتراكات، ثيم غامق', (WidgetTester tester) async {
    await tester.pumpWidget(_page(
      brightness: Brightness.dark,
      charges: <int, Map<String, dynamic>>{
        1: _charge(
            subscriptionId: 1,
            amount: 165,
            expected: 165,
            status: 'matched',
            chargedAt: '2026-12-06T10:00:00.000'),
      },
    ));
    await shot(tester, 'shots/subs-01-dark.png');
  });

  testWidgets('الاشتراكات، ثيم فاتح', (WidgetTester tester) async {
    await tester.pumpWidget(_page(
      brightness: Brightness.light,
      charges: <int, Map<String, dynamic>>{
        1: _charge(
            subscriptionId: 1,
            amount: 165,
            expected: 165,
            status: 'matched',
            chargedAt: '2026-12-06T10:00:00.000'),
      },
    ));
    await shot(tester, 'shots/subs-02-light.png');
  });

  testWidgets('المبلغ اتغيّر، ثيم غامق', (WidgetTester tester) async {
    await tester.pumpWidget(_page(
      brightness: Brightness.dark,
      charges: <int, Map<String, dynamic>>{
        1: _charge(
            subscriptionId: 1,
            amount: 199,
            expected: 165,
            status: 'amount_changed',
            chargedAt: '2026-12-06T10:00:00.000'),
      },
    ));
    await shot(tester, 'shots/subs-03-changed-dark.png');
  });

  testWidgets('المبلغ اتغيّر، ثيم فاتح', (WidgetTester tester) async {
    await tester.pumpWidget(_page(
      brightness: Brightness.light,
      charges: <int, Map<String, dynamic>>{
        1: _charge(
            subscriptionId: 1,
            amount: 199,
            expected: 165,
            status: 'amount_changed',
            chargedAt: '2026-12-06T10:00:00.000'),
      },
    ));
    await shot(tester, 'shots/subs-04-changed-light.png');
  });
}
