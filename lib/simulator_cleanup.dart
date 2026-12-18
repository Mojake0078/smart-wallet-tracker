import 'package:flutter/material.dart';
import 'arabic_plural.dart';

class SimulatorCleanupPreview {
  SimulatorCleanupPreview(List<int> ids, this.markedCount)
      : ids = List.unmodifiable(ids);

  final List<int> ids;
  final int markedCount;
  int get retained => markedCount - ids.length;
}

class SimulatorCleanupDialog extends StatelessWidget {
  const SimulatorCleanupDialog({super.key, required this.preview});

  final SimulatorCleanupPreview preview;

  @override
  Widget build(BuildContext context) {
    final count = preview.ids.length;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        scrollable: true,
        title: const Text('حذف معاملات المحاكاة'),
        content: Text(
          '${count == 0 ? 'مفيش معاملات نقدر نحذفها بأمان.' : 'هيتحذف ${arabicTransactionsCount(count)} من المحاكاة ما ارتبطتش بحساب قبل كده. الحذف نهائي.'}\n\n'
          'هيفضل ${preview.retained} من معاملات المحاكاة اللي ارتبطت بحساب قبل كده. '
          'المعاملات القديمة اللي مش متعلّمة كمحاكاة هتفضل زي ما هي. الحسابات والأرصدة مش هتتغيّر.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(count == 0 ? 'تمام' : 'إلغاء'),
          ),
          if (count > 0)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Text('احذف ${arabicTransactionsCountObject(count)}'),
            ),
        ],
      ),
    );
  }
}
