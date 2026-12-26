// حوار يوم المرتب: رقم واحد، من ١ لـ٣١، ومسح.
//
// يوم المرتب مش تخمين التطبيق: هو اللي المستخدم بيقوله، وغيابه معناه «مش
// محدد» — والرقم في الرئيسية بيتحسب ساعتها على الشهر ويقول كده صريح. عشان
// كده الحوار بيقبل ١..٣١ بس، و«مسح» بيرجّع صفر = مفيش يوم محدد.
import 'package:flutter/material.dart';

import 'app_colors.dart';

class PaydayDialog extends StatefulWidget {
  const PaydayDialog({super.key, required this.initialDay});

  /// اليوم المحفوظ، أو null لو مش محدد.
  final int? initialDay;

  @override
  State<PaydayDialog> createState() => _PaydayDialogState();
}

class _PaydayDialogState extends State<PaydayDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialDay == null ? '' : '${widget.initialDay}',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pop(int? value) => Navigator.pop(context, value);

  /// الحفظ: ١..٣١ بس. أي حاجة تانية بتوقف الحفظ وبتقول للمستخدم المدى، بدل
  /// ما تتخزن كصفر وتخلي العدّاد يحسب على حاجة تانية من غير ما حد يعرف.
  void _save() {
    final String raw = _controller.text.trim();
    if (raw.isEmpty) {
      _pop(0);
      return;
    }
    final int? day = int.tryParse(raw);
    if (day == null || day < 1 || day > 31) {
      setState(() => _error = 'اكتب يوم من ١ لـ٣١، أو امسح الخانة.');
      return;
    }
    _pop(day);
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).primaryColor;
    final Color onPrimary =
        ThemeData.estimateBrightnessForColor(primary) == Brightness.dark
        ? Colors.white
        : Colors.black87;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        key: const Key('payday-dialog'),
        title: const Text('يوم المرتب'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'النهاردة اللي المرتب بينزل فيه. «تقدر تصرف النهاردة» بيقسم '
              'الفاضي على الأيام الباقية لحد اليوم ده.',
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('payday-field'),
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              maxLength: 2,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'اليوم في الشهر',
                hintText: 'مثال: 25',
                errorText: _error,
              ),
              onSubmitted: (_) => _save(),
            ),
            Text(
              'لو المرتب بييجي في آخر الشهر، اكتب ٣١ وهو هيبقى آخر يوم في '
              'الشهور القصيرة.',
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontSize: 11,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('payday-clear'),
            onPressed: () => _pop(0),
            child: const Text('مسح'),
          ),
          TextButton(
            key: const Key('payday-cancel'),
            onPressed: () => _pop(null),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('payday-save'),
            style: FilledButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: onPrimary,
            ),
            onPressed: _save,
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}
