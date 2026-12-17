// فحوصات الجهاز: الحاجات اللي لازم تشوفها بعينك على الشاشة.
//
// الملف ده بيتشغّل من device-checks.sh بعد ما الـAPK المنشور (1.11.0) اتحط فوق
// 1.10.0 والبيانات اتعملت. اللي هنا بيكمّل: شاشة الاسم، النسخة الاحتياطية،
// والقفل. كل خطوة بتاخد صورة، واللي مابيشتغلش بيتكتب في اللوج بدل ما يوقف الرن.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:smart_bank_tracker_egypt/main.dart' as app;

late IntegrationTestWidgetsFlutterBinding binding;
bool _surfaceConverted = false;

Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle(const Duration(milliseconds: 300));
}

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() done, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (done()) return;
  }
}

Future<void> shot(String name) async {
  try {
    await binding.takeScreenshot(name);
    print('SHOT $name ok');
  } catch (e) {
    print('SHOT $name failed: $e');
  }
}


/// The first launch after an update puts the what's-new sheet in front of the
/// app, and a fresh install puts the name dialog on top of that. Both block
/// every tap below, so they are cleared here before anything else.
Future<void> dismissOverlays(WidgetTester tester) async {
  final Finder ok = find.text('تمام');
  if (ok.evaluate().isNotEmpty) {
    print('RESULT overlay: what\'s-new sheet present, tapping «تمام»');
    await tester.tap(ok.last);
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
  } else {
    print('RESULT overlay: no what\'s-new sheet');
  }
  final Finder field = find.byKey(const Key('user-name-field'));
  if (field.evaluate().isNotEmpty) {
    print('RESULT overlay: name dialog present, saving a name');
    await tester.enterText(field, 'Mohamed');
    await settle(tester);
    final Finder save = find.byKey(const Key('user-name-save'));
    if (save.evaluate().isNotEmpty) {
      await tester.tap(save);
      await settle(tester);
    }
  } else {
    print('RESULT overlay: no name dialog');
  }
}

Future<void> openSettings(WidgetTester tester) async {
  await tester.tap(find.text('الإعدادات').last);
  await settle(tester);
  expect(find.text('الوضع الليلي'), findsOneWidget,
      reason: 'the Settings tab did not open');
}

Future<void> scrollTo(WidgetTester tester, Finder row) async {
  await tester.scrollUntilVisible(
    row,
    300,
    scrollable: find.descendant(
      of: find.byKey(const Key('settings-list')),
      matching: find.byType(Scrollable),
    ),
  );
  await settle(tester);
}

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('name prompt on first run of the upgraded app', (tester) async {
    print('STAGE launch');
    app.main();
    await settle(tester);
    await pumpUntil(
      tester,
      () => find.byTooltip('استيراد من الرسايل القديمة').evaluate().isNotEmpty,
      timeout: const Duration(seconds: 60),
    );
    if (!_surfaceConverted) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
      _surfaceConverted = true;
    }
    await dismissOverlays(tester);
    await shot('10-launch-after-upgrade');

    final dialog = find.byKey(const Key('user-name-dialog'));
    if (dialog.evaluate().isEmpty) {
      print('RESULT name-prompt: no dialog on this launch '
          '(the flag user_name_asked is already set — see the DB)');
      return;
    }
    print('RESULT name-prompt: dialog shown');
    await shot('11-name-prompt');

    await tester.enterText(find.byKey(const Key('user-name-field')), 'محمد');
    await settle(tester);
    await tester.tap(find.byKey(const Key('user-name-save')));
    await settle(tester);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    await shot('12-after-name-save');

    final greeting = find.textContaining('محمد');
    print('RESULT name-greeting: ${greeting.evaluate().isEmpty ? "name not found on screen" : "name shown on screen"}');
    await shot('13-greeting');
  });

  testWidgets('backup switch and run-now', (tester) async {
    print('STAGE backup');
    app.main();
    await settle(tester);
    await pumpUntil(
      tester,
      () => find.byTooltip('استيراد من الرسايل القديمة').evaluate().isNotEmpty,
      timeout: const Duration(seconds: 60),
    );
    await dismissOverlays(tester);
    await openSettings(tester);
    final tile = find.byKey(const Key('settings-auto-backup'));
    await scrollTo(tester, tile);
    await shot('20-settings-backup-tile');

    final switchTile = find.byKey(const Key('settings-auto-backup'));
    final isOn = tester.widget<SwitchListTile>(switchTile).value;
    print('RESULT backup-switch: was ${isOn ? "on" : "off"}');
    if (!isOn) {
      await tester.tap(switchTile);
      await settle(tester);
    }
    await shot('21-backup-switch-on');

    final runNow = find.byKey(const Key('auto-backup-run-now'));
    if (runNow.evaluate().isEmpty) {
      print('RESULT backup-run-now: button not on screen');
      return;
    }
    await tester.tap(runNow);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    final result = find.byKey(const Key('auto-backup-result'));
    final text = result.evaluate().isEmpty
        ? ''
        : (tester.widget(result).runtimeType.toString());
    print('RESULT backup-run-now: tapped, result widget present=${result.evaluate().isNotEmpty} $text');
    await shot('22-backup-run-now');
  });

  testWidgets('app lock on background and foreground', (tester) async {
    print('STAGE lock');
    app.main();
    await settle(tester);
    await pumpUntil(
      tester,
      () => find.byTooltip('استيراد من الرسايل القديمة').evaluate().isNotEmpty,
      timeout: const Duration(seconds: 60),
    );
    await dismissOverlays(tester);
    await openSettings(tester);
    final lockSwitch = find.byKey(const Key('settings-app-lock'));
    await scrollTo(tester, lockSwitch);
    final on = tester.widget<SwitchListTile>(lockSwitch).value;
    print('RESULT lock-switch: was ${on ? "on" : "off"}');
    if (!on) {
      await tester.tap(lockSwitch);
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      // Setting the lock asks for the device credential first; if the system
      // sheet is up we cannot drive it from here.
      if (find.byKey(const Key('lock-screen')).evaluate().isNotEmpty) {
        print('RESULT lock-enable: lock screen shown right after enabling');
      }
    }
    await shot('30-settings-lock-tile');

    // Send the app to the background and bring it back.
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 2));
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    final lockScreen = find.byKey(const Key('lock-screen'));
    print('RESULT lock-on-resume: ${lockScreen.evaluate().isNotEmpty ? "lock screen shown" : "no lock screen"}');
    await shot('31-after-resume');

    if (lockScreen.evaluate().isNotEmpty) {
      final unlock = find.byKey(const Key('lock-unlock'));
      if (unlock.evaluate().isNotEmpty) {
        await tester.tap(unlock);
        await settle(tester);
        print('RESULT lock-unlock: tapped');
      }
      await shot('32-after-unlock-tap');
    }
  });
}
