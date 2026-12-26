// شاشة الاختبار اليدوي أداة تطوير، لكن البيانات اللي فيها والحفظ لازم يكونوا
// سليمين: كل اختبار كامل، والمفاتيح متطابقة، والنتايج بتفضل بعد القفل.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/manual_tests_data.dart';
import 'package:smart_bank_tracker_egypt/manual_tests_screen.dart';

void main() {
  test('the generated test list is complete', () {
    expect(kManualTests.length, 45);
    expect(kManualTestSections.length, 10);
    expect(kManualTestSections.first, 'لو عندك 10 دقايق - أهم 10');

    final Set<String> ids = <String>{};
    for (final ManualTest t in kManualTests) {
      expect(ids.add(t.id), isTrue, reason: 'id مكرر: ${t.id}');
      expect(t.title.trim(), isNotEmpty, reason: '${t.id} بلا عنوان');
      expect(t.does.trim(), isNotEmpty, reason: '${t.id} بلا خطوات');
      expect(t.expected.trim(), isNotEmpty, reason: '${t.id} بلا متوقع');
      expect(t.where.trim(), isNotEmpty, reason: '${t.id} بلا مكان');
      expect(
        kManualTestSections.contains(t.section),
        isTrue,
        reason: '${t.id} في قسم غير معروف: ${t.section}',
      );
    }
    // كل قسم فيه اختبار واحد على الأقل.
    for (final String section in kManualTestSections) {
      expect(
        kManualTests.any((ManualTest t) => t.section == section),
        isTrue,
        reason: 'قسم فاضي: $section',
      );
    }
  });

  test('results survive a save and a reload', () async {
    final Directory dir = await Directory.systemTemp.createTemp('manual-tests');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final String path = '${dir.path}/results.json';

    final ManualTestResultsStore store = ManualTestResultsStore(path: path);
    expect(await store.load(), isEmpty);

    final ManualTest first = kManualTests.first;
    await store.save(<String, ManualTestResult>{
      first.id: const ManualTestResult(
        status: ManualTestStatus.failed,
        note: 'الرصيد طلع 0.00',
      ),
      kManualTests[1].id: const ManualTestResult(
        status: ManualTestStatus.passed,
      ),
    });

    final Map<String, ManualTestResult> reloaded = await ManualTestResultsStore(
      path: path,
    ).load();
    expect(reloaded.length, 2);
    expect(reloaded[first.id]!.status, ManualTestStatus.failed);
    expect(reloaded[first.id]!.note, 'الرصيد طلع 0.00');
    expect(reloaded[kManualTests[1].id]!.status, ManualTestStatus.passed);
  });

  test('a corrupt results file does not break the screen', () async {
    final Directory dir = await Directory.systemTemp.createTemp('manual-tests');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final String path = '${dir.path}/results.json';
    await File(path).writeAsString('{not json');

    expect(await ManualTestResultsStore(path: path).load(), isEmpty);
  });

  test('the copied report counts every state and names the failures', () {
    final ManualTest failed = kManualTests.first;
    final ManualTest passed = kManualTests[1];
    final String report = buildManualTestsReport(<String, ManualTestResult>{
      failed.id: const ManualTestResult(
        status: ManualTestStatus.failed,
        note: 'شاشة بيضا',
      ),
      passed.id: const ManualTestResult(status: ManualTestStatus.passed),
      kManualTests[2].id: const ManualTestResult(
        status: ManualTestStatus.skipped,
      ),
    }, now: DateTime(2026, 12, 12, 0, 55));

    expect(report, contains('عدّى: 1 · فشل: 1 · متبقي: 43'));
    expect(report, contains(failed.number));
    expect(report, contains('ملاحظة: شاشة بيضا'));
    expect(report, contains('12/12/2026 00:55'));
    expect(report, isNot(contains(passed.number)));
  });
}
