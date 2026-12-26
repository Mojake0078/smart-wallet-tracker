/// دليل البنوك والمحافظ: سجل البنك المركزي المصري اللي في التطبيق، وبنوك
/// سبع دول عربية.
///
/// الشاشة بتقول الحقيقة عن العلامات: اللي عنده لوجو مرخّص بيتعرض بلوجو، واللي
/// مالهوش بياخد علامة محايدة (حرفين من اسمه على بلاطة)، ومفيش لوجو بيتحط من
/// غير حق استخدامه.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../bank_directory.dart' show kEgyptDirectory, BankEntry;
import '../../bank_logo.dart' show kBankLogos, BankLogo;
import '../data/banks_abroad.dart';
import '../data/labels.dart' show oraCount, oraCountLabel;

class OraBankDirectoryPage extends StatefulWidget {
  const OraBankDirectoryPage({super.key});

  @override
  State<OraBankDirectoryPage> createState() => _OraBankDirectoryPageState();
}

class _OraBankDirectoryPageState extends State<OraBankDirectoryPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  String? _country;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<_DirectoryRow> get _rows {
    final String needle = oraFoldArabic(_query);
    final List<_DirectoryRow> rows = <_DirectoryRow>[];

    if (_country == null || _country == 'EG') {
      for (final BankEntry entry in kEgyptDirectory) {
        final bool hasLogo = kBankLogos.containsKey(entry.number);
        final _DirectoryRow row = _DirectoryRow(
          nameAr: entry.nameAr,
          countryCode: 'EG',
          countryAr: 'مصر',
          subtitle: entry.number >= 101 ? 'محفظة أو شبكة دفع' : 'بنك',
          mark: hasLogo
              ? BankLogo(number: entry.number, height: 34)
              : _NeutralMark(letters: oraNeutralMark(entry.nameAr)),
          neutralMark: !hasLogo,
          registerNumber: entry.number,
          searchText: oraFoldArabic(
            '${entry.nameAr} ${entry.codes.join(' ')} مصر',
          ),
        );
        if (needle.isEmpty || row.searchText.contains(needle)) rows.add(row);
      }
    }

    for (final OraBankAbroad bank in kOraBanksAbroad) {
      if (_country != null && _country != bank.countryCode) continue;
      final _DirectoryRow row = _DirectoryRow(
        nameAr: bank.nameAr,
        countryCode: bank.countryCode,
        countryAr: bank.countryAr,
        subtitle: 'بنك',
        mark: _NeutralMark(letters: oraNeutralMark(bank.nameAr)),
        neutralMark: true,
        registerNumber: null,
        searchText: oraFoldArabic('${bank.nameAr} ${bank.countryAr}'),
      );
      if (needle.isEmpty || row.searchText.contains(needle)) rows.add(row);
    }

    rows.sort((_DirectoryRow a, _DirectoryRow b) {
      // مصر الأول بترتيب سجل البنك المركزي (البنوك وبعدها المحافظ)، وبعدها
      // الدول بترتيب الشيب، وكل دولة بالاسم.
      final int ia = _countryRank(a.countryCode);
      final int ib = _countryRank(b.countryCode);
      if (ia != ib) return ia.compareTo(ib);
      if (a.registerNumber != null && b.registerNumber != null) {
        return a.registerNumber!.compareTo(b.registerNumber!);
      }
      return a.nameAr.compareTo(b.nameAr);
    });
    return rows;
  }

  int _countryRank(String code) =>
      code == 'EG' ? -1 : kOraBankCountryOrder.indexOf(code);

  @override
  Widget build(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    final List<_DirectoryRow> rows = _rows;
    final int totalBanks = kEgyptDirectory.length + kOraBanksAbroad.length;
    final int logoCount = kEgyptDirectory
        .where((BankEntry e) => kBankLogos.containsKey(e.number))
        .length;
    final int neutralCount = totalBanks - logoCount;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('دليل البنوك والمحافظ')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: muted.withValues(alpha: 0.18)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextField(
                    key: const Key('ora-banks-search'),
                    controller: _search,
                    onChanged: (String value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(
                        AppIcons.magnifyingGlass,
                        size: 20,
                      ),
                      hintText: 'دوّر باسم البنك أو الدولة',
                      isDense: true,
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              key: const Key('ora-banks-clear'),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(AppIcons.x, size: 18),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ChoiceChip(
                        key: const Key('ora-banks-country-all'),
                        label: const Text('الكل'),
                        selected: _country == null,
                        onSelected: (_) => setState(() => _country = null),
                      ),
                      ChoiceChip(
                        key: const Key('ora-banks-country-EG'),
                        label: const Text('مصر'),
                        selected: _country == 'EG',
                        onSelected: (_) => setState(() => _country = 'EG'),
                      ),
                      for (final String code in oraBankCountries())
                        ChoiceChip(
                          key: Key('ora-banks-country-$code'),
                          label: Text(oraCountryNameAr(code)),
                          selected: _country == code,
                          onSelected: (_) => setState(() => _country = code),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${oraCount(totalBanks)} بنك ومحفظة في '
                    '${oraCountLabel(oraBankCountries().length + 1, 'دولة', 'دولتين', 'دول')} • '
                    '${oraCount(logoCount)} بلوجو رسمي • '
                    '${oraCount(neutralCount)} بعلامة محايدة',
                    key: const Key('ora-banks-stats'),
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'مفيش بنك بالاسم ده في الدليل.',
                  key: const Key('ora-banks-empty'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              )
            else
              for (final _DirectoryRow row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: muted.withValues(alpha: 0.14)),
                    ),
                    child: Row(
                      children: <Widget>[
                        row.mark,
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                row.nameAr,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${row.countryAr} • ${row.subtitle}'
                                '${row.neutralMark ? ' • علامة محايدة مش لوجو البنك' : ''}',
                                style: TextStyle(fontSize: 10.5, color: muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 10),
            Text(
              'المصدر: $kOraBanksAbroadSource، وسجل البنك المركزي المصري في '
              'التطبيق.\n'
              'اللوجوهات اللي بتتعرض متاخدة من مواقع البنوك نفسها وبمعاها ملف '
              'مصدر. البنوك اللي مالهاش لوجو مرخّص بتاخد علامة محايدة بحرفين '
              'من اسمها، ومفيش لوجو بيتحط من غير حق استخدامه.',
              key: const Key('ora-banks-source'),
              style: TextStyle(fontSize: 10.5, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// العلامة المحايدة: حرفين على بلاطة بنفس شكل مونوجرام التطبيق.
class _NeutralMark extends StatelessWidget {
  const _NeutralMark({required this.letters});

  final String letters;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 48,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF263338) : const Color(0xFFEFF2F4),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        letters,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: dark ? const Color(0xFFE5E7EB) : const Color(0xFF334155),
        ),
      ),
    );
  }
}

class _DirectoryRow {
  const _DirectoryRow({
    required this.nameAr,
    required this.countryCode,
    required this.countryAr,
    required this.subtitle,
    required this.mark,
    required this.neutralMark,
    required this.registerNumber,
    required this.searchText,
  });

  final String nameAr;
  final String countryCode;
  final String countryAr;
  final String subtitle;
  final Widget mark;
  final bool neutralMark;

  /// رقم السجل المصري، أو null لبنك بره مصر.
  final int? registerNumber;
  final String searchText;
}
