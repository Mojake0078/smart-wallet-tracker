// نسخة التطبيق في مكان واحد: الاختبار ده بيمسك أي انحراف بين
// `lib/app_info.dart` و`pubspec.yaml` و`CHANGELOG.md`.
//
// القاعدة: التصنيفات major/minor/patch هي اللي بتحرّك الرقم، والاسم هو الرقم
// لوحده (1.7.0) من غير رقم بناء في أقواس. رقم البناء اللي أندرويد بيحتاجه
// بيتحسب في android/app/build.gradle من الاسم، مش مكتوب في مكان تاني.
// الاختبارات دي هي المكان الوحيد اللي بيمسك إن رقم مكتوب في مكانين مختلفين.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_info.dart';

void main() {
  // سجل التغييرات بيتقرا من CHANGELOG.md نفسه (نفس اللي التطبيق بيعمله وقت
  // الفتح)، مش من نسخة مكتوبة بإيد في الكود.
  setUpAll(() {
    setAppChangelogForTesting(
      parseChangelog(File('CHANGELOG.md').readAsStringSync()),
    );
  });

  test('app_info matches pubspec.yaml', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    // الاسم هو النسخة لوحدها: مفيش +N في pubspec، ورقم البناء بيتحسب في
    // gradle من الاسم ده (الاختبار اللي تحت بيمسك ده).
    final RegExpMatch? match = RegExp(
      r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(
      match,
      isNotNull,
      reason:
          'سطر version في pubspec.yaml لازم يكون major.minor.patch '
          'من غير +N — رقم البناء بيتحسب في gradle من الاسم',
    );
    final String pubspecVersion = match!.group(1)!;
    expect(
      kAppVersion,
      pubspecVersion,
      reason:
          'pubspec.yaml بيقول $pubspecVersion و lib/app_info.dart بيقول '
          '$kAppVersion — لازم يبقوا نفس الرقم',
    );
  });

  test('the newest changelog entry matches the app version', () {
    expect(appChangelog, isNotEmpty);
    expect(
      appChangelog.first.version,
      kAppVersion,
      reason: 'CHANGELOG.md لازم يقول نفس نسخة pubspec',
    );

    final String changelog = File('CHANGELOG.md').readAsStringSync();
    final RegExpMatch? newest = RegExp(
      r'^##\s*\[([0-9]+\.[0-9]+\.[0-9]+)\]',
      multiLine: true,
    ).firstMatch(changelog);
    expect(newest, isNotNull, reason: 'CHANGELOG.md مفيهوش عنوان إصدار');
    final String changelogVersion = newest!.group(1)!;
    expect(
      changelogVersion,
      kAppVersion,
      reason:
          'CHANGELOG.md بيفتح بـ $changelogVersion والتطبيق بيقول '
          '$kAppVersion — لازم يبقوا نفس الرقم',
    );
    expect(
      appChangelog.first.version,
      changelogVersion,
      reason:
          'أحدث سطر في appChangelog بيقول ${appChangelog.first.version} '
          'و CHANGELOG.md بيقول $changelogVersion',
    );
  });

  test('every changelog entry has a date and at least one line', () {
    for (final AppChange change in appChangelog) {
      expect(
        change.date,
        matches(r'^\d{4}-\d{2}-\d{2}$'),
        reason: 'تاريخ غير صالح للإصدار ${change.version}',
      );
      expect(change.lines, isNotEmpty);
    }
  });

  test(
    'the version row prints what the package reported, not the constant',
    () {
      // الثوابت هي التوقّع اللي الاختبارات فوق بتقارنه بـpubspec وCHANGELOG،
      // وممنوع تبقى هي اللي الشاشة بتعرضها: لو الصف قرا الثابت، الرقم يفضل
      // قديم والحزمة تقول حاجة تانية.
      final String page = File('lib/settings_page.dart').readAsStringSync();
      expect(
        page,
        contains('appVersion.label'),
        reason: 'صف الإصدار لازم يعرض appVersion.label',
      );
      expect(
        page.contains('kAppVersion'),
        isFalse,
        reason: 'صف الإصدار ممنوع يقرا الثوابت المكتوبة في الكود',
      );
    },
  );

  test('appVersion follows what was loaded', () {
    setAppVersionForTesting(const AppVersion('9.9.9', '42'));
    addTearDown(resetAppVersionForTesting);
    // اللي بيتعرض الاسم بس؛ رقم البناء بيتبعت في سجل الأعطال لوحده.
    expect(appVersion.label, '9.9.9');
    expect(appVersion.packed, '9.9.9+42');
  });

  test('versionCode is derived from the version name in build.gradle', () {
    // رقم البناء مكانه واحد: gradle، محسوب من اسم النسخة. لو رجع يتكتب
    // بإيد في مكان تاني (أو من flutter.versionCode اللي بيقرا +N من
    // pubspec) الاختبار ده بيمسكه.
    final String gradle = File('android/app/build.gradle').readAsStringSync();
    // بنقارن سطور الإسناد نفسها مش كلمة `flutter.versionName` في أي مكان:
    // الاسم ده مذكور في تعليق بيشرح ليه مش مستخدم، والقارئ النصّي مش فاهم
    // الفرق بين تعليق وكود.
    expect(
      gradle.contains('versionCode = flutter.versionCode'),
      isFalse,
      reason: 'رقم البناء ممنوع يجي من flutter.versionCode',
    );
    expect(
      gradle.contains('versionName = flutter.versionName'),
      isFalse,
      reason: 'flutter.versionName بتبقى "1.0" لما gradlew يتشغّل لوحده',
    );
    expect(
      gradle,
      contains('versionName = pubspecVersionName'),
      reason: 'الاسم لازم يجي من pubspec.yaml نفسه',
    );
    expect(
      gradle,
      contains('versionCode = pubspecVersionCode'),
      reason: 'رقم البناء لازم يجي من pubspec.yaml نفسه',
    );
    expect(
      gradle,
      contains('* 1000000'),
      reason: 'القاعدة major×1000000 + minor×1000 + patch',
    );
    expect(
      gradle.contains('* 10000 '),
      isFalse,
      reason: 'المسافة الضيقة (×100) بتخلي 1.7.100 نفس رقم 1.8.0',
    );
  });
}
