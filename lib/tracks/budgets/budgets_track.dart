// تسجيل المسار في نقطة التسجيل.
//
// مسار الدمج بياخد `budgetsTrack` ويحطها في قايمة `oraTracks` في
// lib/ora/track_registry.dart — سطر واحد، ومحدش بيعدّل الملف ده غيره.
import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../track_registry.dart';
import 'budget_home_page.dart';

/// المسار: شاشة واحدة في الإعدادات بتفتح الميزانيات والأهداف.
const OraTrack budgetsTrack = OraTrack(
  id: 'budgets',
  arabicTitle: 'الميزانيات والأهداف',
  buildSettingsRow: buildBudgetsSettingsRow,
);

/// صف الإعدادات. بيبني الشاشة بمخزنها الحقيقي؛ الاختبارات بتبني
/// [BudgetHomePage] بمخزن في الذاكرة على طول.
Widget buildBudgetsSettingsRow(BuildContext context) => ListTile(
      key: const Key('ora-budgets-row'),
      leading: const Icon(AppIcons.chartLineUp, color: Color(0xFF10B981)),
      title: const Text('الميزانيات والأهداف'),
      subtitle: Text(
        'حدود الفئات، أساسي وكمالي، وأهداف الادخار',
        style: TextStyle(color: AppColors.secondaryText(context), fontSize: 11),
      ),
      trailing: const Icon(AppIcons.caretLeft),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const BudgetHomePage()),
      ),
    );
