import 'package:flutter/material.dart';

import 'arabic_plural.dart';

/// تأكيد حذف حساب، باللي بيحصل بالظبط.
///
/// الحساب بيروح، ورسايله (معاملاته) بتفضل موجودة ومن غير حساب. الجملة هنا
/// بتقول ده بالنص — الحساب اللي بيروح، والمعاملات اللي بتفضل، والمجاميع اللي
/// هتفضل محسوبة بيها — عشان المستخدم مايتفاجئش بمصروف فضل بعد ما مسح الحساب.
class AccountDeleteDialog extends StatelessWidget {
  const AccountDeleteDialog({
    super.key,
    required this.bankName,
    required this.last4,
    required this.transactionCount,
  });

  final String bankName;
  final String last4;
  final int transactionCount;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: const Text('حذف الحساب'),
        content: Text(
          'هيتحذف «$bankName — ***$last4» بس.\n\n'
          '${transactionCount == 0 ? 'مفيش معاملات مربوطة بيه، فمش هيفضل حاجة من غير حساب.' : '${arabicTransactionsCount(transactionCount)} كانت عليه هتفضل موجودة ومن غير حساب. مجاميع الصرف والدخل هتفضل محسوبة بيها لحد ما تربطها بحساب تاني أو تمسحها من «معاملات من غير حساب».'}',
          key: const Key('account-delete-body'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }
}
