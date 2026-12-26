// تحذير صيغة النسخة القديمة: الملفات القديمة اللي مش بتحمل حقول التصنيف
// والمطابقة بترجع صفوفها فاضية في الحقول دي، والاستعادة كانت بتقول «تمت»
// من غير ما تقول إن فيه حقول ضاعت.
//
// القاعدة هنا دقيقة: الحقل بيتحسب ناقص لو **مفيش ولا صف** فيه المفتاح خالص.
// لو المفتاح موجود وقيمته null، يعني الصيغة بتعرفه والقيمة فاضية أصلًا، ومفيش
// داعي لتحذير. كده التحذير بيطلع على الصيغة اللي فعلًا مش شايلة الحقل بس.
import 'dart:convert';

import 'package:flutter/material.dart';

/// حقول الحركة اللي بتتحفظ في النسخ الحديثة، وبتضيع في الصيغ الأقدم.
const List<String> legacyTransactionFields = <String>[
  'category_rule',
  'account_tail',
  'counterparty',
  'reference',
  'keyword_word',
];

/// نتيجة فحص ملف JSON قديم قبل الاستعادة.
class LegacyBackupScan {
  const LegacyBackupScan({
    required this.transactionCount,
    required this.missingFields,
  });

  /// عدد الحركات في الملف (صفر لو الملف مش مقروء أو مش نسخة).
  final int transactionCount;

  /// الحقول اللي الصيغة مش شايلاها.
  final List<String> missingFields;

  /// محتاج تحذير وتأكيد قبل الاستعادة؟
  bool get needsWarning => missingFields.isNotEmpty;
}

/// بيفحص JSON قبل الاستعادة. مابيرميش على ملف تالف: بيرجّع نتيجة فاضية
/// عشان مسار الاستعادة نفسه هو اللي يقول للمستخدم إن الملف مش نسخة.
LegacyBackupScan scanLegacyBackupJson(String jsonString) {
  const LegacyBackupScan none =
      LegacyBackupScan(transactionCount: 0, missingFields: <String>[]);
  Object? decoded;
  try {
    decoded = jsonDecode(jsonString);
  } catch (_) {
    return none;
  }
  if (decoded is! Map) return none;
  // النسخة الحديثة بتعلن نفسها: مفتاح backup_format أو جداول. مسارها مش هنا.
  if (decoded.containsKey('backup_format') || decoded.containsKey('tables')) {
    return none;
  }
  final Object? rows = decoded['transactions'];
  if (rows is! List) return none;

  final Set<String> present = <String>{};
  for (final Object? row in rows) {
    if (row is! Map) continue;
    for (final String field in legacyTransactionFields) {
      if (row.containsKey(field)) present.add(field);
    }
  }
  return LegacyBackupScan(
    transactionCount: rows.length,
    missingFields: legacyTransactionFields
        .where((String field) => !present.contains(field))
        .toList(),
  );
}

/// حوار التحذير: بيقول بوضوح إيه اللي مش في الملف، وبيطلب تأكيد.
///
/// بيرجّع true لما المستخدم يقول «أكمل»، وfalse أو null لما يلغي.
class LegacyBackupWarningDialog extends StatelessWidget {
  const LegacyBackupWarningDialog({super.key, required this.scan});

  final LegacyBackupScan scan;

  static const Key proceedKey = Key('legacy-backup-proceed');
  static const Key cancelKey = Key('legacy-backup-cancel');
  static const Key bodyKey = Key('legacy-backup-warning-body');

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('النسخة دي من صيغة قديمة'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'الملف فيه ${scan.transactionCount} حركة، وصيغته مش بتحمل '
              'الحقول دي:',
              key: bodyKey,
            ),
            const SizedBox(height: 8),
            for (final String field in scan.missingFields)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $field'),
              ),
            const SizedBox(height: 8),
            const Text(
              'لو كملت، الحركات دي هتترجع والحقول اللي فوق هتفضل فاضية فيها. '
              'لو الحقول دي مهمة عندك، الغي وصدّر نسخة جديدة من الجهاز الأول.',
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: cancelKey,
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          key: proceedKey,
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('أكمل الاستعادة'),
        ),
      ],
    );
  }
}
