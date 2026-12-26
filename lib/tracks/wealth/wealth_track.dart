// تسجيل المسار: السطر الوحيد اللي مسار الدمج بيحطه في `oraTracks`.
//
// المسار بيملك ملفاته، والسطر اللي بيدخل بيه الإعدادات مكتوب هنا — مش في
// `track_registry.dart` ولا في `settings_page.dart`. مسار الدمج بياخد
// `wealthTrack` ويحطه في القايمة، وخلاص.
import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../track_registry.dart';
import 'wealth_page.dart';

/// صف الإعدادات: بيفتح شاشة الثروة.
Widget buildWealthSettingsRow(BuildContext context) {
  return ListTile(
    key: const Key('settings-wealth'),
    leading: Icon(
      AppIcons.chartLineUp,
      color: Theme.of(context).colorScheme.primary,
    ),
    title: const Text('الثروة'),
    subtitle: Text(
      'صافي الثروة والزكاة وفواتير الصاغة',
      style: TextStyle(fontSize: 12, color: AppColors.secondaryText(context)),
    ),
    trailing: const Icon(AppIcons.caretLeft, size: 16),
    onTap: () => openWealth(context),
  );
}

/// بيفتح شاشة الثروة.
Future<void> openWealth(BuildContext context) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext context) => const WealthPage(),
    ),
  );
}

/// السطر اللي بيتحط في `oraTracks` (مسار الدمج بيضيفه).
const OraTrack wealthTrack = OraTrack(
  id: 'wealth',
  arabicTitle: 'الثروة',
  buildSettingsRow: buildWealthSettingsRow,
);
