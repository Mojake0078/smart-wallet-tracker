// نسخة التطبيق في مكان واحد: الاختبار ده بيمسك أي انحراف بين
// `lib/app_info.dart` و`pubspec.yaml` و`CHANGELOG.md`.
//
// القاعدة: التصنيفات major/minor/patch هي اللي بتحرّك الرقم، ورقم البناء بيزيد
// واحد مع كل بناء. النسخة والبناء بيتكتبوا مع بعض دايماً: 1.2.0 (3).
// الاختبارات دي هي المكان الوحيد اللي بيمسك إن رقم مكتوب في مكانين مختلفين.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_info.dart';

void main() {
  test('app_info matches pubspec.yaml', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    final RegExpMatch? match =
        RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$',
                multiLine: true)
            .firstMatch(pubspec);
    expect(match, isNotNull, reason: 'مفيش سطر version في pubspec.yaml');
    final String pubspecVersion = match!.group(1)!;
    final String pubspecBuild = match.group(2)!;
    // الرسالة بتسمّي الرقمين، عشان اللي يشوف الفشل يعرف يصلّح مين.
    expect(kAppVersion, pubspecVersion,
        reason: 'pubspec.yaml بيقول $pubspecVersion و lib/app_info.dart بيقول '
            '$kAppVersion — لازم يبقوا نفس الرقم');
    expect(kAppBuild, pubspecBuild,
        reason: 'pubspec.yaml بيقول build $pubspecBuild و lib/app_info.dart بيقول '
            'build $kAppBuild — لازم يبقوا نفس رقم البناء');
  });

  test('the newest changelog entry matches the app version', () {
    expect(kAppChangelog, isNotEmpty);
    expect(kAppChangelog.first.version, kAppVersion,
        reason: 'CHANGELOG.md لازم يقول نفس نسخة pubspec');

    final String changelog = File('CHANGELOG.md').readAsStringSync();
    final RegExpMatch? newest =
        RegExp(r'^##\s*\[([0-9]+\.[0-9]+\.[0-9]+)\]', multiLine: true)
            .firstMatch(changelog);
    expect(newest, isNotNull, reason: 'CHANGELOG.md مفيهوش عنوان إصدار');
    final String changelogVersion = newest!.group(1)!;
    expect(changelogVersion, kAppVersion,
        reason: 'CHANGELOG.md بيفتح بـ $changelogVersion والتطبيق بيقول '
            '$kAppVersion — لازم يبقوا نفس الرقم');
    expect(kAppChangelog.first.version, changelogVersion,
        reason: 'أحدث سطر في kAppChangelog بيقول ${kAppChangelog.first.version} '
            'و CHANGELOG.md بيقول $changelogVersion');
  });

  test('every changelog entry has a date and at least one line', () {
    for (final AppChange change in kAppChangelog) {
      expect(change.date, matches(r'^\d{4}-\d{2}-\d{2}$'),
          reason: 'تاريخ غير صالح للإصدار ${change.version}');
      expect(change.lines, isNotEmpty);
    }
  });

  test('the version row prints what the package reported, not the constant',
      () {
    // الثوابت هي التوقّع اللي الاختبارات فوق بتقارنه بـpubspec وCHANGELOG،
    // وممنوع تبقى هي اللي الشاشة بتعرضها: لو الصف قرا الثابت، الرقم يفضل
    // قديم والحزمة تقول حاجة تانية.
    final String page = File('lib/settings_page.dart').readAsStringSync();
    expect(page, contains('appVersion.label'),
        reason: 'صف الإصدار لازم يعرض appVersion.label');
    expect(
        page.contains('kAppVersion') || page.contains('kAppBuild'), isFalse,
        reason: 'صف الإصدار ممنوع يقرا الثوابت المكتوبة في الكود');
  });

  test('appVersion follows what was loaded', () {
    setAppVersionForTesting(const AppVersion('9.9.9', '42'));
    addTearDown(resetAppVersionForTesting);
    expect(appVersion.label, '9.9.9 (42)');
    expect(appVersion.packed, '9.9.9+42');
  });
}
