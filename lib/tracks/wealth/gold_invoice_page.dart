// شاشة «فاتورة الصاغة»: صورة الفاتورة + الأرقام اللي بيكتبها هو بإيده.
//
// الحقيقة اللي الشاشة بتقولها في أولها: التطبيق **مابيقراش** الفاتورة لوحده.
// قراية فاتورة صاغة مصرية (ورق مكتوب بالإيد، أرقام عربية، عيار ووزن ومصنعية)
// محتاجة موديل رؤية، ومفيش مسار مجاني على الجهاز بيقراها — فبدل ما ندّعي إننا
// بنقراها، بنربط الصورة بالعملية وهو بيكتب المبلغ والوزن.
//
// اللي البرنامج بيعمله فعلًا: بيفحص الأرقام على سعر الجرام اللي هو كتبه، ولو
// الحساب مش مطابق بيقول إيه اللي مش مطابق وبيسأله قبل الحفظ. مفيش تصحيح صامت.
library;

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../digits.dart';
import '../../money_format.dart';
import 'invoice_photo_store.dart';
import 'purchase_check.dart';
import 'wealth_store.dart';
import 'wealth_text.dart';
import 'wealth_widgets.dart';

class GoldInvoicePage extends StatefulWidget {
  const GoldInvoicePage({
    super.key,
    this.store,
    this.photoStore,
    this.now,
    this.pickImage,
  });

  final WealthStore? store;
  final InvoicePhotoStore? photoStore;
  final DateTime Function()? now;

  /// اختيار صورة من الجهاز. الاختبار بيحقن نسخة بترجّع بايتات معروفة بدل
  /// ما تفتح منتقي حقيقي.
  final Future<List<int>?> Function()? pickImage;

  @override
  State<GoldInvoicePage> createState() => _GoldInvoicePageState();
}

class _GoldInvoicePageState extends State<GoldInvoicePage> {
  late final WealthStore _store = widget.store ?? WealthStore();
  late final InvoicePhotoStore _photos =
      widget.photoStore ?? InvoicePhotoStore();
  late final DateTime Function() _now = widget.now ?? DateTime.now;

  bool _loading = true;
  List<GoldPurchase> _purchases = <GoldPurchase>[];
  GoldRate? _rate;
  String? _photoPath;
  DateTime? _date;
  int _karat = 21;

  final TextEditingController _amount = TextEditingController();
  final TextEditingController _grams = TextEditingController();
  final TextEditingController _making = TextEditingController();
  final TextEditingController _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _grams.dispose();
    _making.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final List<GoldPurchase> purchases = await _store.purchases();
    final GoldRate? rate = await _store.goldRate();
    if (!mounted) return;
    setState(() {
      _purchases = purchases;
      _rate = rate;
      _loading = false;
    });
  }

  void _notify(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  double? _number(TextEditingController controller) {
    final String raw = normalizeDigits(controller.text.trim());
    if (raw.isEmpty) return null;
    return double.tryParse(raw.replaceAll(',', ''));
  }

  Future<void> _pickPhoto() async {
    List<int>? bytes;
    try {
      if (widget.pickImage != null) {
        bytes = await widget.pickImage!();
      } else {
        final FilePickerResult? picked = await FilePicker.platform.pickFiles(
          type: FileType.image,
          withData: true,
        );
        bytes = picked?.files.singleOrNull?.bytes;
      }
    } catch (error) {
      if (!mounted) return;
      _notify('ما قدرناش نفتح الصور على الجهاز.');
      return;
    }
    if (bytes == null || bytes.isEmpty) return;
    final String path = await _photos.save(bytes, now: _now());
    if (!mounted) return;
    setState(() => _photoPath = path);
    _notify('الصورة اتربطت بالعملية.');
  }

  Future<void> _pickDate() async {
    final DateTime now = _now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 1),
      helpText: 'تاريخ الفاتورة',
    );
    if (picked == null) return;
    setState(() => _date = picked);
  }

  Future<void> _save() async {
    final double? amount = _number(_amount);
    final double grams = _number(_grams) ?? 0;
    final double? making = _number(_making);
    if (amount == null || amount <= 0) {
      _notify('اكتب المبلغ اللي في الفاتورة الأول.');
      return;
    }
    final PurchaseCheck check = checkPurchase(
      amount: amount,
      grams: grams,
      karat: _karat,
      makingCharge: making,
      rate: _rate,
    );
    if (!check.ok) {
      final bool? proceed = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            key: const Key('invoice-issues-dialog'),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text('الأرقام مش متسقة'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final String issue in check.issues)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(issue, style: const TextStyle(fontSize: 13)),
                  ),
                const Text(
                  'مش هعدّل حاجة من عندي. راجع الأرقام، أو احفظها زي ما هي.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                key: const Key('invoice-review'),
                onPressed: () => Navigator.pop(context, false),
                child: const Text('أراجع'),
              ),
              TextButton(
                key: const Key('invoice-save-anyway'),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('احفظ زي ما هي'),
              ),
            ],
          ),
        ),
      );
      if (proceed != true) return;
    }

    final DateTime at = _date ?? _now();
    await _store.addPurchase(
      amountEgp: amount,
      grams: grams,
      karat: _karat,
      at: at,
      photoPath: _photoPath,
      makingCharge: making,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      now: _now(),
    );
    // الوزن بيدخل الثروة على طول: الفاتورة مش ورق بيتحفظ وخلاص.
    if (grams > 0) {
      await _store.addGold(karat: _karat, grams: grams, now: _now());
    }
    if (!mounted) return;
    setState(() {
      _photoPath = null;
      _date = null;
      _amount.clear();
      _grams.clear();
      _making.clear();
      _note.clear();
    });
    await _load();
    if (!mounted) return;
    _notify(
      grams > 0 ? 'الفاتورة اتسجلت، والوزن اتضاف للثروة.' : 'الفاتورة اتسجلت.',
    );
  }

  Future<void> _delete(GoldPurchase purchase) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('تشيل الفاتورة دي؟'),
          content: Text(
            'هتتشال من القايمة، والصورة هتتشال معاها. '
            'الوزن اللي اتضاف للثروة مش بيتشال لوحده — شيله من شاشة الثروة لو '
            'عايز.',
            style: const TextStyle(fontSize: 13),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('سيبها'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                'شيلها',
                style: TextStyle(
                  color: AppColors.debit(context),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await _photos.delete(purchase.photoPath);
    await _store.deletePurchase(purchase.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('فاتورة الصاغة')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
                children: <Widget>[
                  _honestyCard(context),
                  const WealthSectionTitle('فاتورة جديدة'),
                  WealthCard(children: _formChildren(context)),
                  const WealthSectionTitle('فواتيرك'),
                  WealthCard(children: _purchaseChildren(context)),
                ],
              ),
      ),
    );
  }

  Widget _honestyCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const <Widget>[
          Icon(AppIcons.info, size: 18, color: Color(0xFFB45309)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'التطبيق مابيقراش الفاتورة لوحده. بتصوّرها، وتربطها بالعملية، '
              'وتكتب المبلغ والوزن بإيدك. ولو الأرقام مش متسقة مع سعرك، '
              'بيسألك قبل ما يحفظ.',
              key: Key('invoice-honesty'),
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _formChildren(BuildContext context) {
    return <Widget>[
      Row(
        children: <Widget>[
          OutlinedButton.icon(
            key: const Key('invoice-pick-photo'),
            onPressed: _pickPhoto,
            icon: const Icon(AppIcons.receipt, size: 18),
            label: Text(
              _photoPath == null ? 'صوّر أو اختار صورة' : 'غيّر الصورة',
            ),
          ),
          const SizedBox(width: 10),
          if (_photoPath != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(_photoPath!),
                key: const Key('invoice-photo-preview'),
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                errorBuilder: (
                  BuildContext context,
                  Object error,
                  StackTrace? stack,
                ) => const Icon(AppIcons.warning, size: 18),
              ),
            ),
        ],
      ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('invoice-amount'),
        controller: _amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textDirection: TextDirection.ltr,
        decoration: const InputDecoration(
          labelText: 'المبلغ اللي دفعته',
          helperText: 'من الفاتورة، بالجنيه',
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        key: const Key('invoice-grams'),
        controller: _grams,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textDirection: TextDirection.ltr,
        decoration: const InputDecoration(
          labelText: 'الوزن بالجرام',
          helperText: 'سيبه فاضي لو الفاتورة مش ذهب بالوزن',
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        children: <Widget>[
          for (final int karat in kPurchaseKarats)
            ChoiceChip(
              key: Key('invoice-karat-$karat'),
              label: Text('عيار $karat'),
              selected: _karat == karat,
              onSelected: (_) => setState(() => _karat = karat),
            ),
        ],
      ),
      const SizedBox(height: 10),
      TextField(
        key: const Key('invoice-making'),
        controller: _making,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textDirection: TextDirection.ltr,
        decoration: const InputDecoration(
          labelText: 'المصنعية (اختياري)',
          helperText: 'لو مكتوبة في الفاتورة',
        ),
      ),
      const SizedBox(height: 6),
      Row(
        children: <Widget>[
          TextButton.icon(
            key: const Key('invoice-date'),
            onPressed: _pickDate,
            icon: const Icon(AppIcons.calendarDots, size: 18),
            label: Text('التاريخ: ${dateLabel(_date ?? _now())}'),
          ),
        ],
      ),
      TextField(
        key: const Key('invoice-note'),
        controller: _note,
        decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
      ),
      if (_rate == null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'مفيش سعر جرام مكتوب، فمش هقدر أفحص الحساب. '
            'تقدر تكتبه من شاشة الثروة.',
            key: const Key('invoice-no-rate'),
            style: TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText(context),
            ),
          ),
        ),
      const SizedBox(height: 12),
      FilledButton(
        key: const Key('invoice-save'),
        onPressed: _save,
        child: const Text('احفظ الفاتورة'),
      ),
    ];
  }

  List<Widget> _purchaseChildren(BuildContext context) {
    if (_purchases.isEmpty) {
      return <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'لسه مفيش فواتير مسجّلة.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.secondaryText(context),
            ),
          ),
        ),
      ];
    }
    return <Widget>[
      for (final GoldPurchase purchase in _purchases)
        ListTile(
          key: Key('invoice-row-${purchase.id}'),
          contentPadding: EdgeInsets.zero,
          leading: _photos.exists(purchase.photoPath)
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    File(purchase.photoPath!),
                    width: 42,
                    height: 42,
                    fit: BoxFit.cover,
                    errorBuilder: (
                      BuildContext context,
                      Object error,
                      StackTrace? stack,
                    ) => const Icon(AppIcons.receipt, size: 20),
                  ),
                )
              : const Icon(AppIcons.receipt, size: 20),
          title: MoneyText(
            formatMoney(purchase.amountEgp),
            style: const TextStyle(fontSize: 14),
          ),
          subtitle: Text(
            '${gramsLabel(purchase.grams)} ${karatLabel(purchase.karat)} — '
            '${dateLabel(purchase.at)}',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText(context),
            ),
          ),
          trailing: IconButton(
            key: Key('invoice-delete-${purchase.id}'),
            tooltip: 'شيل',
            onPressed: () => _delete(purchase),
            icon: Icon(
              AppIcons.x,
              size: 16,
              color: AppColors.secondaryText(context),
            ),
          ),
        ),
    ];
  }
}
