// ربط مسار «سجّل مصروف» في التطبيق: صف الإعدادات، إذن الميكروفون، والقناة.
//
// المسار نفسه متختبر في ingest_b_flow_test، وده بيثبت الحاجات التلاتة اللي
// الربط بضيفها: الصف في السجل، الإذن في الـmanifest ووقت التشغيل، والقناة
// الأندرويدية متوصلة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/track.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/voice_intake.dart';
import 'package:smart_bank_tracker_egypt/tracks/track_registry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('التسجيل في السجل', () {
    test('المسار مسجّل في oraTracks', () {
      expect(oraTracks.map((OraTrack t) => t.id), contains('ingest-b'));
    });

    testWidgets('الصف اللي في الإعدادات بيرسم ويفتح الشاشة', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) =>
                  buildIngestBSettingsRow(context),
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('settings-ora-ingest-b')), findsOneWidget);
      expect(find.text('سجّل مصروف'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings-ora-ingest-b')));
      await tester.pumpAndSettle();
      expect(
        find.text('سجّل مصروف'),
        findsWidgets,
        reason: 'الشاشة اتفتحت من الصف',
      );
    });
  });

  group('إذن الميكروفون', () {
    test('الإذن مكتوب في الـmanifest', () {
      final String manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(
        manifest,
        contains('android.permission.RECORD_AUDIO'),
        reason: 'من غير السطر ده النظام بيرفض السماع حتى لو المستخدم وافق',
      );
    });

    test('القناة الأندرويدية متوصلة في MainActivity', () {
      final String activity = File(
        'android/app/src/main/kotlin/com/example/smart_bank_tracker_egypt/MainActivity.kt',
      ).readAsStringSync();
      expect(
        activity,
        contains('OraIngestBVoice.attach(flutterEngine, this)'),
        reason: 'القناة من غير attach بترجع MissingPluginException',
      );
    });
  });

  group('طلب الإذن وقت التشغيل', () {
    test('إذن مرفوض: رسالة عربية والقناة ما بتتناداش', () async {
      int calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(PlatformSpeechRecognizer.channel, (
            MethodCall call,
          ) async {
            calls += 1;
            return 'تم خصم 50 جم';
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(PlatformSpeechRecognizer.channel, null),
      );

      const PlatformSpeechRecognizer recognizer = PlatformSpeechRecognizer(
        ensurePermission: _denied,
      );
      final SpeechOutcome outcome = await recognizer.listenOnce();

      expect(outcome.hasText, isFalse);
      expect(outcome.error, contains('إذن الميكروفون'));
      expect(calls, 0, reason: 'مافيش سماع من غير إذن');
    });

    test('إذن ممنوح: بيتكلم مع القناة ويرجّع النص', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(PlatformSpeechRecognizer.channel, (
            MethodCall call,
          ) async {
            expect(call.method, 'recognize');
            expect((call.arguments as Map)['locale'], 'ar-EG');
            return 'تم خصم 50 جم من كارفور';
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(PlatformSpeechRecognizer.channel, null),
      );

      const PlatformSpeechRecognizer recognizer = PlatformSpeechRecognizer(
        ensurePermission: _granted,
      );
      final SpeechOutcome outcome = await recognizer.listenOnce();

      expect(outcome.hasText, isTrue);
      expect(outcome.text, 'تم خصم 50 جم من كارفور');
    });

    test('طلب الإذن نفسه بيرمي: رسالة الإذن مش رسالة عامة', () async {
      const PlatformSpeechRecognizer recognizer = PlatformSpeechRecognizer(
        ensurePermission: _throws,
      );
      final SpeechOutcome outcome = await recognizer.listenOnce();
      expect(outcome.error, contains('إذن الميكروفون'));
    });
  });
}

Future<bool> _denied() async => false;
Future<bool> _granted() async => true;
Future<bool> _throws() async => throw PlatformException(code: 'x');
