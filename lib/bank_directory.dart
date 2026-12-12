// The 37 banks on the Central Bank of Egypt's register, keyed by the same
// number `assets/logos/bank-NN.png` uses — the Sr. No. column of the CBE
// "Registered Banks with the Central Bank of Egypt & licensed to operate"
// list (read 11 Dec 2026, English and Arabic editions).
//
// `codes` are the Latin marks the bank puts in its own logo, so the row can
// find the bank from a stored name like «البنك التجاري الدولي - CIB» without
// printing that Latin tail next to the name. A bank we cannot identify still
// renders (monogram, then first Arabic letter); it just has no logo to show.
class BankEntry {
  const BankEntry(this.number, this.codes, this.nameAr, this.monogram);

  /// The bank's number in the Central Bank of Egypt register.
  final int number;

  /// Latin codes as the bank's own logo spells them.
  final List<String> codes;

  /// The bank's name in Arabic, as the CBE's Arabic edition writes it.
  final String nameAr;

  /// Two or three letters the square shows when the logo is too wide to read.
  /// Taken from the bank's own short code where it has one that fits.
  final String monogram;
}

const List<BankEntry> kEgyptBanks = <BankEntry>[
  BankEntry(1, <String>['BANQUE MISR', 'BANQUEMISR', 'BM'], 'بنك مصر', 'BM'),
  BankEntry(2, <String>['NATIONAL BANK OF EGYPT', 'NBE'], 'البنك الأهلي المصري', 'NBE'),
  BankEntry(3, <String>['EGYPTIAN ARAB LAND BANK', 'EALB'], 'البنك العقاري المصري العربي', 'EAL'),
  BankEntry(4, <String>['AGRICULTURAL BANK OF EGYPT', 'ABE'], 'البنك الزراعي المصري', 'ABE'),
  BankEntry(5, <String>['INDUSTRIAL DEVELOPMENT BANK', 'IDB'], 'بنك التنمية الصناعية', 'IDB'),
  BankEntry(6, <String>['BANQUE DU CAIRE', 'BDC'], 'بنك القاهرة', 'BDC'),
  BankEntry(7, <String>['THE UNITED BANK', 'UNITED BANK'], 'المصرف المتحد', 'UB'),
  BankEntry(8, <String>['BANK OF ALEXANDRIA', 'ALEXBANK'], 'بنك الإسكندرية', 'ALX'),
  BankEntry(9, <String>['MIDBANK'], 'ميد بنك', 'MID'),
  BankEntry(10, <String>['COMMERCIAL INTERNATIONAL BANK', 'CIB'], 'البنك التجاري الدولي - مصر', 'CIB'),
  BankEntry(11, <String>['ATTIJARIWAFA', 'ATTIJARI WAFA BANK'], 'التجاري وفا بنك إيجيبت', 'AWB'),
  BankEntry(12, <String>['SOCIETE ARABE INTERNATIONALE DE BANQUE', 'SAIB'], 'بنك الشركة المصرفية العربية الدولية', 'SAI'),
  BankEntry(13, <String>['CREDIT AGRICOLE'], 'بنك كريدي أجريكول - مصر', 'CA'),
  BankEntry(14, <String>['EMIRATES NBD'], 'بنك الإمارات دبي الوطني', 'ENB'),
  BankEntry(15, <String>['SUEZ CANAL BANK'], 'بنك قناة السويس', 'SCB'),
  BankEntry(16, <String>['QATAR NATIONAL BANK', 'QNB'], 'بنك قطر الوطني', 'QNB'),
  BankEntry(17, <String>['BANK NXT', 'NXT'], 'بنك نكست التجاري', 'NXT'),
  BankEntry(18, <String>['AL AHLI BANK OF KUWAIT', 'ABK'], 'البنك الأهلي الكويتي - مصر', 'ABK'),
  BankEntry(19, <String>['FIRST ABU DHABI BANK', 'FABMISR', 'FAB MISR'], 'بنك أبوظبي الأول - مصر', 'FAB'),
  BankEntry(20, <String>['KUWAIT FINANCE HOUSE', 'KFH'], 'بنك بيت التمويل الكويتي - مصر', 'KFH'),
  BankEntry(21, <String>['FAISAL ISLAMIC BANK'], 'بنك فيصل الإسلامي المصري', 'FIB'),
  BankEntry(22, <String>['HOUSING AND DEVELOPMENT BANK', 'HDB'], 'بنك التعمير والإسكان', 'HDB'),
  BankEntry(23, <String>['AL BARAKA', 'BARAKA'], 'بنك البركة - مصر', 'BRK'),
  BankEntry(24, <String>['NATIONAL BANK OF KUWAIT', 'NBK'], 'بنك الكويت الوطني - مصر', 'NBK'),
  BankEntry(25, <String>['ABU DHABI ISLAMIC BANK', 'ADIB'], 'مصرف أبوظبي الإسلامي - مصر', 'ADI'),
  BankEntry(26, <String>['ABU DHABI COMMERCIAL BANK', 'ADCB'], 'بنك أبوظبي التجاري - مصر', 'ADC'),
  BankEntry(27, <String>['EGYPTIAN GULF BANK', 'EGB'], 'البنك المصري الخليجي', 'EGB'),
  BankEntry(28, <String>['ARAB AFRICAN INTERNATIONAL BANK', 'AAIB'], 'البنك العربي الإفريقي الدولي', 'AAI'),
  BankEntry(29, <String>['HSBC'], 'بنك إتش إس بي سي مصر', 'HSB'),
  BankEntry(30, <String>['ARAB BANKING CORPORATION', 'BANK ABC'], 'بنك المؤسسة العربية المصرفية - مصر', 'ABC'),
  BankEntry(31, <String>['EXPORT DEVELOPMENT BANK OF EGYPT', 'EDBE'], 'البنك المصري لتنمية الصادرات', 'EDB'),
  BankEntry(32, <String>['ARAB INTERNATIONAL BANK', 'AIB'], 'المصرف العربي الدولي', 'AIB'),
  BankEntry(33, <String>['CITI BANK', 'CITIBANK', 'CITI'], 'سيتي بنك - مصر', 'CIT'),
  BankEntry(34, <String>['ARAB BANK PLC', 'ARAB BANK'], 'البنك العربي', 'ARB'),
  BankEntry(35, <String>['MASHREQ'], 'بنك المشرق', 'MSH'),
  BankEntry(36, <String>['STANDARD CHARTERED'], 'بنك ستاندرد تشارترد', 'SC'),
  BankEntry(37, <String>['ONEBANK', 'ONE BANK'], 'ون بنك', 'ONE'),
];

/// The Egyptian wallets the app tracks. They are not banks and have no number
/// on the Central Bank of Egypt register, so they carry numbers above it
/// (101+) and their own assets under `assets/logos/wallet-NNN.png`.
const List<BankEntry> kEgyptWallets = <BankEntry>[
  BankEntry(101, <String>['VODAFONE CASH', 'VODAFONE', 'VF-CASH', 'VFCASH'], 'فودافون كاش', 'VFC'),
  BankEntry(102, <String>['ETISALAT CASH', 'ETISALAT'], 'اتصالات كاش', 'ETI'),
  BankEntry(103, <String>['ORANGE CASH', 'ORANGE'], 'أورنج كاش', 'ORA'),
  BankEntry(104, <String>['WE PAY', 'WEPAY'], 'WE Pay', 'WE'),
  BankEntry(105, <String>['INSTAPAY', 'INSTA PAY'], 'إنستاباي', 'INS'),
  BankEntry(106, <String>['MEEZA'], 'ميزة', 'MEE'),
  BankEntry(107, <String>['NBE PHONECASH', 'PHONECASH', 'AHLY CASH'], 'أهلي كاش', 'AHL'),
];

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');

/// The name as the row should print it: the Arabic part only. «بنك مصر -
/// Banque Misr» becomes «بنك مصر» and «البنك التجاري الدولي - CIB» becomes
/// «البنك التجاري الدولي», because the Latin is the logo's job, not the
/// name's. A name that is Latin only is left alone, since dropping it would
/// leave nothing to read.
String bankDisplayName(String raw) {
  final String name = raw.trim();
  final int split = name.lastIndexOf(' - ');
  if (split <= 0) return name;
  final String tail = name.substring(split + 3).trim();
  if (tail.isEmpty || _arabic.hasMatch(tail)) return name;
  final String head = name.substring(0, split).trim();
  return head.isEmpty ? name : head;
}

/// The Latin code stored with the name («CIB» in «البنك التجاري الدولي - CIB»),
/// or the bank's own code from the register when the name carries none.
String bankLatinCode(String raw) {
  final String tail = _tailCode(raw);
  if (tail.isNotEmpty) return tail;
  final BankEntry? entry = bankEntryFor(raw);
  return entry == null ? '' : entry.codes.first;
}

/// The bank's number in the Central Bank of Egypt register, or null when the
/// name matches no bank on it.
int? bankNumberFor(String raw) => bankEntryFor(raw)?.number;

/// Two or three Latin letters for the monogram state: the Latin code stored
/// with the name when it fits («CIB»), otherwise the bank's own code from the
/// register. A name we cannot place gets '', and the square falls to the first
/// Arabic letter.
String bankMonogram(String raw) {
  final String tail = _lettersOnly(_tailCode(raw));
  if (tail.isNotEmpty) return tail.length <= 3 ? tail : tail.substring(0, 3);
  return bankEntryFor(raw)?.monogram ?? '';
}

String _lettersOnly(String value) =>
    value.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();

BankEntry? bankEntryFor(String raw) {
  final BankEntry? byArabic = _entryByArabicName(raw);
  if (byArabic != null) return byArabic;
  final String name = raw.toUpperCase();
  BankEntry? best;
  int bestLength = 0;
  for (final BankEntry entry in _allEntries) {
    for (final String code in entry.codes) {
      if (code.length <= bestLength) continue;
      if (code.length <= 2 ? _wholeWord(name, code) : name.contains(code)) {
        best = entry;
        bestLength = code.length;
      }
    }
  }
  if (best != null) return best;
  final String tail = _tailCode(raw);
  if (tail.isEmpty) return null;
  for (final BankEntry entry in _allEntries) {
    if (entry.codes.any((String code) => _wholeWord(tail, code))) return entry;
  }
  return null;
}

const List<BankEntry> _allEntries = <BankEntry>[...kEgyptBanks, ...kEgyptWallets];

/// Matches the Arabic name as stored, longest name first, so «أهلي كاش» is not
/// swallowed by «البنك الأهلي المصري». A wallet or bank the user typed in
/// Arabic only still finds its entry, and so its logo.
BankEntry? _entryByArabicName(String raw) {
  BankEntry? best;
  for (final BankEntry entry in _allEntries) {
    if (entry.nameAr.isEmpty || !raw.contains(entry.nameAr)) continue;
    if (best == null || entry.nameAr.length > best.nameAr.length) best = entry;
  }
  return best;
}

/// The Latin tail stored after the Arabic name, or '' when there is none.
String _tailCode(String raw) {
  final String name = raw.trim();
  final int split = name.lastIndexOf(' - ');
  if (split <= 0) return '';
  final String tail = name.substring(split + 3).trim();
  if (tail.isEmpty || _arabic.hasMatch(tail)) return '';
  return tail.toUpperCase();
}

bool _wholeWord(String haystack, String needle) {
  final int at = haystack.indexOf(needle);
  if (at < 0) return false;
  final bool before = at == 0 || !RegExp(r'[A-Z0-9]').hasMatch(haystack[at - 1]);
  final int end = at + needle.length;
  final bool after = end == haystack.length || !RegExp(r'[A-Z0-9]').hasMatch(haystack[end]);
  return before && after;
}
