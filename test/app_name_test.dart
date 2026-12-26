// اسم التطبيق من مكان واحد.
//
// الاختبار ده بيحرس الحاجة اللي صاحب المشروع طلبها: تغيير الاسم يبقى تعديل قيمة
// واحدة. فبيلقط أي ملف في lib/ بيكتب الاسم بنفسه بدل ما يقرا `kAppName`،
// وبيمسك لو اسم أندرويد اختلف عن الاسم اللي في الكود.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_name.dart';

void main() {
  test('الاسم معرّف في مكان واحد', () {
    expect(kAppName.trim(), isNotEmpty);
    expect(kAppNameEn.trim(), isNotEmpty);
  });

  test('مفيش ملف في lib بيكتب الاسم بنفسه', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity entity in Directory(
      'lib',
    ).listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.endsWith('app_name.dart')) continue;
      final String text = entity.readAsStringSync();
      if (text.contains(kAppName) || text.contains(kAppNameEn)) {
        offenders.add(entity.path);
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'الاسم لازم ييجي من kAppName، مش مكتوب في الشاشة',
    );
  });

  test('اسم أندرويد هو نفس الاسم', () {
    final File strings = File('android/app/src/main/res/values/strings.xml');
    expect(strings.existsSync(), isTrue);
    final String xml = strings.readAsStringSync();
    expect(xml, contains('<string name="app_name">$kAppName</string>'));
    // اللانشر وخدمة الإشعارات بيقروا نفس المورد.
    final String manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect('@string/app_name'.allMatches(manifest).length, 2);
    expect(manifest.contains('android:label="Smart Bank Tracker"'), isFalse);
  });
}
