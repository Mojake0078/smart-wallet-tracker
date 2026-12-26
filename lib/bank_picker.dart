// منتقي البنك: القائمة الكاملة من سجل البنك المركزي (37 بنك) + المحافظ
// الإلكترونية، في قسمين، مع بحث بالعربي والإنجليزي والكود، وقائمة بتتحرك جوه
// نفسها.
//
// اللوجو بيتعرض من `BankLogoBadge`: لوجو البنك، أو مونوجرام، أو أول حرف عربي —
// ومفيش حالة مربع فاضي.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'bank_directory.dart';
import 'bank_logo.dart';

/// فلترة القائمة: بتطابق الاسم العربي، أو أي كود لاتيني، أو رقم البنك.
List<BankEntry> filterBanks(List<BankEntry> banks, String query) {
  final String q = query.trim();
  if (q.isEmpty) return banks;
  final String upper = q.toUpperCase();
  return banks.where((BankEntry b) {
    if (b.nameAr.contains(q)) return true;
    if (b.monogram.toUpperCase().contains(upper)) return true;
    if (b.number.toString() == q) return true;
    for (final String code in b.codes) {
      if (code.toUpperCase().contains(upper)) return true;
    }
    return false;
  }).toList();
}

/// اسم البنك اللي بيتخزن في الحساب: الاسم العربي + الكود القصير.
String bankEntryLabel(BankEntry entry) =>
    entry.code.isEmpty ? entry.nameAr : '${entry.nameAr} (${entry.code})';

/// بيفتح قائمة البنوك والمحافظ ويرجّع اللي المستخدم اختاره (أو null لو قفل).
Future<BankEntry?> showBankPicker(BuildContext context) {
  return showModalBottomSheet<BankEntry>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext context) => const Directionality(
      textDirection: TextDirection.rtl,
      child: BankPickerSheet(),
    ),
  );
}

class BankPickerSheet extends StatefulWidget {
  const BankPickerSheet({
    super.key,
    this.banks = kEgyptBanks,
    this.wallets = kEgyptWallets,
  });

  final List<BankEntry> banks;
  final List<BankEntry> wallets;

  @override
  State<BankPickerSheet> createState() => _BankPickerSheetState();
}

class _BankPickerSheetState extends State<BankPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final List<BankEntry> banks = filterBanks(widget.banks, _query);
    final List<BankEntry> wallets = filterBanks(widget.wallets, _query);
    final bool empty = banks.isEmpty && wallets.isEmpty;
    // ارتفاع محدد: القائمة بتتحرك جوه نفسها، وزرار الحفظ بره الشيت ما بيتغطاش.
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.75;
    return SizedBox(
      height: maxHeight,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'اختر البنك أو المحفظة',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              autofocus: false,
              onChanged: (String value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'دوّر بالاسم أو الكود (CIB، الأهلي…)',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: empty
                ? Center(
                    child: Text(
                      'مفيش بنك أو محفظة بالاسم ده',
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: <Widget>[
                      if (banks.isNotEmpty) _header(context, 'بنوك'),
                      for (final BankEntry bank in banks) _row(context, bank),
                      if (wallets.isNotEmpty)
                        _header(context, 'محافظ إلكترونية'),
                      for (final BankEntry wallet in wallets)
                        _row(context, wallet),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
      child: Text(
        title,
        style: TextStyle(
          color: AppColors.secondaryText(context),
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _row(BuildContext context, BankEntry bank) {
    return InkWell(
      onTap: () => Navigator.pop(context, bank),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: AppColors.secondaryText(context).withOpacity(0.12),
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: <Widget>[
            // البنك اللي لسه مالوش علامة موثقة بياخد صف بالاسم بس: مفيش مربع
            // فاضي (بيبان كصورة بايظة) ومفيش مونوجرام (بيبان كعلامة مخترعة).
            // المكان محجوز بعرض المربع نفسه عشان الصف ما يتحركش ولا يتزحلق.
            if (kBankLogos.containsKey(bank.number))
              BankLogoBadge(
                number: bank.number,
                monogram: bank.monogram,
                arabicName: bank.nameAr,
                size: 36,
                dark: Theme.of(context).brightness == Brightness.dark,
              )
            else
              const SizedBox(width: 36, height: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                bank.nameAr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              bank.monogram,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
