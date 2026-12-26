import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/simulator_cleanup.dart';

import 'shot_helper.dart';

void main() {
  testWidgets(
    'preview shows the eligible and retained counts, with explicit confirm',
    (tester) async {
      await loadAlexandria();
      tester.view.physicalSize = const Size(720, 1440);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      var applied = 0;
      var preview = SimulatorCleanupPreview([1, 2, 3], 5);
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: harnessTheme(Brightness.dark),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    if (await showDialog<bool>(
                          context: context,
                          builder: (_) =>
                              SimulatorCleanupDialog(preview: preview),
                        ) ==
                        true) {
                      applied++;
                    }
                  },
                  child: const Text('معاينة'),
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tap(find.text('معاينة'));
        await tester.pumpAndSettle();
      }

      await open();
      expect(find.textContaining('هيفضل 2'), findsOneWidget);
      expect(find.textContaining('الأرصدة مش هتتغيّر'), findsOneWidget);
      expect(find.text('احذف 3 معاملات'), findsOneWidget);
      expect(applied, 0);
      if (Platform.environment['SIMULATOR_CLEANUP_CAPTURE'] == '1') {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          await File('/downloads/simulator-cleanup-preview.png')
              .writeAsBytes(bytes.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(applied, 0);
      await open();
      await tester.tap(find.text('احذف 3 معاملات'));
      await tester.pumpAndSettle();
      expect(applied, 1);
      preview = SimulatorCleanupPreview([], 5);
      await open();
      expect(find.textContaining('مفيش معاملات نقدر نحذفها'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);

      // تحميل الخطوط بيوصل كرسالة نظام بعد ما الشجرة بتتبني، وبيسيب frame
      // callback معلّق بعد الاختبار فبيوقع «An animation is still running».
      // بنفك الشجرة، ونسيب رسالة النظام توصل في الوقت الحقيقي، ونصوّر فريم.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    },
  );
}
