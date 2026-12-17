/// الضغط على الحساب أو الكارت في الرئيسية بيفتح كشف حسابه — البند 62.
///
/// الملف ده هو المكان الوحيد في المسار اللي بيعرف `DatabaseService`؛ الشاشة
/// نفسها بتاخد دالة تحميل، فبتتختبر من غير قاعدة. و`lib/main.dart` بيلمس المسار
/// من نقطة واحدة بس: بينادي [openAccountStatement] بالحساب اللي المستخدم داس
/// عليه.
library;

import 'package:flutter/material.dart';

import '../../main.dart' show DatabaseService;
import 'account_statement.dart';
import 'account_statement_screen.dart';

/// بتفتح كشف حساب [account] (صف من `accounts` زي ما الشاشة شايفاه).
///
/// بترجع بعد ما المستخدم يقفل الشاشة، عشان اللي بينادي يقدر يحدّث أرقامه لو
/// احتاج. الضغط على صف مالوش معرّف بيتساب من غير أي حاجة بدل ما يفتح شاشة
/// فاضية.
Future<void> openAccountStatement(
  BuildContext context,
  Map<String, dynamic> account,
) async {
  final Object? id = account['id'];
  if (id is! int) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => AccountStatementScreen(
      accountTitle: (account['bank_name'] ?? '').toString(),
      load: (StatementMonth? month) async {
        final db = await DatabaseService.instance.database;
        return loadAccountStatement(db, accountId: id, month: month);
      },
    ),
  ));
}
