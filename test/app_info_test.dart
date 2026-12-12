// نسخة التطبيق في مكان واحد: الاختبار ده بيمسك أي انحراف بين
// `lib/app_info.dart` و`pubspec.yaml` و`CHANGELOG.md`.
//
// صاحب المشروع قرر إن أول إصدار هو 1، فالسجل لازم يقول 1.0.0 زي الـpubspec بالظبط.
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
    expect(kAppVersion, match!.group(1));
    expect(kAppBuild, match.group(2));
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
    expect(newest!.group(1), kAppVersion);
    expect(kAppChangelog.first.version, newest.group(1));
  });

  test('every changelog entry has a date and at least one line', () {
    for (final AppChange change in kAppChangelog) {
      expect(change.date, matches(r'^\d{4}-\d{2}-\d{2}$'),
          reason: 'تاريخ غير صالح للإصدار ${change.version}');
      expect(change.lines, isNotEmpty);
    }
  });
}
