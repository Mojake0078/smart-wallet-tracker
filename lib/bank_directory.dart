// The 37 banks on the Central Bank of Egypt's register, keyed by the Sr. No.
// column of the CBE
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

  /// الكود اللاتيني اللي البنك بيكتبه في اللوجو بتاعه — «ENBD» مش «ENB».
  /// ده اللي بيتطبع جنب الاسم العربي في الخانة، لأن المستخدم بيعرف بنكه
  /// بالكود اللي شايفه في اللوجو. المونوجرام فضل زي ما هو: ٢-٣ حروف للمربع.
  /// المحافظ ماركات مش بنوك ومالهاش كود على سجل البنك المركزي، فمابتطبعش كود
  /// جنب الاسم. البنوك بتطبع الكود اللي بيكتبه البنك نفسه.
  String get code => number >= 101 ? '' : (_kBankCodes[number] ?? monogram);
}

/// الأكواد اللي المونوجرام مش بيعبّر عنها. كل واحد منهم مقروء من لوجو البنك
/// نفسه في `assets/logos/bank-NN.png` — مش تخمين. البنوك اللي مكتوب عندها
/// الكود في اللوجو ومطابق للمونوجرام مش محتاجة سطر هنا.
const Map<int, String> _kBankCodes = <int, String>{
  3: 'EALB',
  12: 'SAIB', // EALB — EGPTIAN ARAB LAND BANK في اللوجو
  8: 'ALEXBANK', // اللوجو في الريبو غلط (Intesa Sanpaolo) — الكود من براند البنك
  9: 'MIDBANK', // مفيش لوجو في الريبو؛ البنك بيكتب MIDBANK
  14: 'ENBD', // Emirates NBD
  19: 'FABMISR', // FABMISR — علامة first الحمرا بس في اللوجو
  23: 'ALBARAKA',
  25: 'ADIB',
  26: 'ADCB',
  28: 'AAIB', // alBaraka Bank
  29: 'HSBC',
  31: 'EBANK', // E Bank — البنك المصري لتنمية الصادرات
  33: 'CITI',
  34: 'ARAB BANK',
  35: 'MASHREQ',
  37: 'ONEBANK',
};

const List<BankEntry> kEgyptBanks = <BankEntry>[
  BankEntry(1, <String>['BANQUE MISR', 'BANQUEMISR', 'BM'], 'بنك مصر', 'BM'),
  // «الأهلي» لوحدها بتوصل للبنك ده من الاسم العربي، والمرسلين بيكتبوه
  // بالإنجليزي كده كمان. «AHLY CASH» محفظة (١٠٧) والكود الأطول بيفوز، فمفيش
  // تعارض.
  BankEntry(
    2,
    <String>[
      'NATIONAL BANK OF EGYPT',
      'NBE',
      'NBE EGYPT',
      'AL AHLY',
      'ALAHY',
      'AHLY',
    ],
    'البنك الأهلي المصري',
    'NBE',
  ),
  BankEntry(
    3,
    <String>['EGYPTIAN ARAB LAND BANK', 'EALB'],
    'البنك العقاري المصري العربي',
    'EAL',
  ),
  BankEntry(
    4,
    <String>['AGRICULTURAL BANK OF EGYPT', 'ABE'],
    'البنك الزراعي المصري',
    'ABE',
  ),
  BankEntry(
    5,
    <String>['INDUSTRIAL DEVELOPMENT BANK', 'IDB'],
    'بنك التنمية الصناعية',
    'IDB',
  ),
  BankEntry(6, <String>['BANQUE DU CAIRE', 'BDC'], 'بنك القاهرة', 'BDC'),
  BankEntry(
    7,
    <String>['THE UNITED BANK', 'UNITED BANK'],
    'المصرف المتحد',
    'UB',
  ),
  BankEntry(
    8,
    <String>['BANK OF ALEXANDRIA', 'ALEXBANK', 'ALEX BANK'],
    'بنك الإسكندرية',
    'ALX',
  ),
  BankEntry(9, <String>['MIDBANK'], 'ميد بنك', 'MID'),
  BankEntry(
    10,
    <String>['COMMERCIAL INTERNATIONAL BANK', 'CIB'],
    'البنك التجاري الدولي - مصر',
    'CIB',
  ),
  BankEntry(
    11,
    <String>['ATTIJARIWAFA', 'ATTIJARI WAFA BANK'],
    'التجاري وفا بنك إيجيبت',
    'AWB',
  ),
  BankEntry(
    12,
    <String>['SOCIETE ARABE INTERNATIONALE DE BANQUE', 'SAIB'],
    'بنك الشركة المصرفية العربية الدولية',
    'SAI',
  ),
  BankEntry(13, <String>['CREDIT AGRICOLE'], 'بنك كريدي أجريكول - مصر', 'CA'),
  BankEntry(
    14,
    <String>['EMIRATES NBD', 'ENBD', 'EMIRATESNBD'],
    'بنك الإمارات دبي الوطني',
    'ENB',
  ),
  BankEntry(15, <String>['SUEZ CANAL BANK'], 'بنك قناة السويس', 'SCB'),
  BankEntry(
    16,
    <String>['QATAR NATIONAL BANK', 'QNB'],
    'بنك قطر الوطني',
    'QNB',
  ),
  BankEntry(17, <String>['BANK NXT', 'NXT'], 'بنك نكست التجاري', 'NXT'),
  BankEntry(
    18,
    <String>['AL AHLI BANK OF KUWAIT', 'ABK'],
    'البنك الأهلي الكويتي - مصر',
    'ABK',
  ),
  BankEntry(
    19,
    <String>['FIRST ABU DHABI BANK', 'FABMISR', 'FAB MISR'],
    'بنك أبوظبي الأول - مصر',
    'FAB',
  ),
  BankEntry(
    20,
    <String>['KUWAIT FINANCE HOUSE', 'KFH'],
    'بنك بيت التمويل الكويتي - مصر',
    'KFH',
  ),
  BankEntry(
    21,
    <String>['FAISAL ISLAMIC BANK'],
    'بنك فيصل الإسلامي المصري',
    'FIB',
  ),
  BankEntry(
    22,
    <String>['HOUSING AND DEVELOPMENT BANK', 'HDB'],
    'بنك التعمير والإسكان',
    'HDB',
  ),
  BankEntry(23, <String>['AL BARAKA', 'BARAKA'], 'بنك البركة - مصر', 'BRK'),
  BankEntry(
    24,
    <String>['NATIONAL BANK OF KUWAIT', 'NBK'],
    'بنك الكويت الوطني - مصر',
    'NBK',
  ),
  BankEntry(
    25,
    <String>['ABU DHABI ISLAMIC BANK', 'ADIB'],
    'مصرف أبوظبي الإسلامي - مصر',
    'ADI',
  ),
  BankEntry(
    26,
    <String>['ABU DHABI COMMERCIAL BANK', 'ADCB'],
    'بنك أبوظبي التجاري - مصر',
    'ADC',
  ),
  BankEntry(
    27,
    <String>['EGYPTIAN GULF BANK', 'EGB'],
    'البنك المصري الخليجي',
    'EGB',
  ),
  BankEntry(
    28,
    <String>['ARAB AFRICAN INTERNATIONAL BANK', 'AAIB'],
    'البنك العربي الإفريقي الدولي',
    'AAI',
  ),
  BankEntry(29, <String>['HSBC'], 'بنك إتش إس بي سي مصر', 'HSB'),
  BankEntry(
    30,
    <String>['ARAB BANKING CORPORATION', 'BANK ABC'],
    'بنك المؤسسة العربية المصرفية - مصر',
    'ABC',
  ),
  BankEntry(
    31,
    <String>['EXPORT DEVELOPMENT BANK OF EGYPT', 'EDBE'],
    'البنك المصري لتنمية الصادرات',
    'EDB',
  ),
  BankEntry(
    32,
    <String>['ARAB INTERNATIONAL BANK', 'AIB'],
    'المصرف العربي الدولي',
    'AIB',
  ),
  BankEntry(
    33,
    <String>['CITI BANK', 'CITIBANK', 'CITI'],
    'سيتي بنك - مصر',
    'CIT',
  ),
  BankEntry(34, <String>['ARAB BANK PLC', 'ARAB BANK'], 'البنك العربي', 'ARB'),
  BankEntry(35, <String>['MASHREQ'], 'بنك المشرق', 'MSH'),
  BankEntry(36, <String>['STANDARD CHARTERED'], 'بنك ستاندرد تشارترد', 'SC'),
  BankEntry(37, <String>['ONEBANK', 'ONE BANK'], 'ون بنك', 'ONE'),
];

/// المحافظ المصرية. مش بنوك وملهاش رقم على سجل البنك المركزي، فبتاخد أرقام
/// فوق السجل (101+). أصولها في `assets/logos/<الدومين>-on-*.png` زي البنوك.
const List<BankEntry> kEgyptWallets = <BankEntry>[
  BankEntry(
    101,
    <String>['VODAFONE CASH', 'VODAFONE', 'VF-CASH', 'VFCASH'],
    'فودافون كاش',
    'VFC',
  ),
  BankEntry(102, <String>['ETISALAT CASH', 'ETISALAT'], 'اتصالات كاش', 'ETI'),
  BankEntry(103, <String>['ORANGE CASH', 'ORANGE'], 'أورنج كاش', 'ORA'),
  BankEntry(104, <String>['WE PAY', 'WEPAY'], 'WE Pay', 'WE'),
  BankEntry(105, <String>['INSTAPAY', 'INSTA PAY'], 'إنستاباي', 'INS'),
  BankEntry(106, <String>['MEEZA'], 'ميزة', 'MEE'),
  BankEntry(
    107,
    <String>['NBE PHONECASH', 'PHONECASH', 'AHLY CASH'],
    'أهلي كاش',
    'AHL',
  ),
];

/// السجل الكامل: البنوك الـ37 الأول، وبعدها المحافظ، بالترتيب اللي فوق.
/// المنتقي والبحث والتحليل بيقروا من هنا، مش من قايمة بنوك لوحدها.
const List<BankEntry> kEgyptDirectory = <BankEntry>[
  ...kEgyptBanks,
  ...kEgyptWallets,
];

const List<BankEntry> _allEntries = kEgyptDirectory;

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

/// البنك اللي رقمه ده على السجل، أو null لو الرقم مش عليه. الرقم هو اللي
/// بترجع له الحاجات اللي بتتكتب بالرقم مش بالاسم (زي قايمة إشعارات البنوك)،
/// عشان الاسم يتغيّر والرقم مايتغيّرش.
BankEntry? bankEntryByNumber(int number) {
  for (final BankEntry entry in _allEntries) {
    if (entry.number == number) return entry;
  }
  return null;
}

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

/// تطبيع الهمزات والتطويل: «الأهلي» و«الاهلي» اسم واحد، والناس بتكتب الاتنين.
String _normalizeArabic(String value) => value
    .replaceAll('أ', 'ا')
    .replaceAll('إ', 'ا')
    .replaceAll('آ', 'ا')
    .replaceAll('ـ', '')
    .trim();

/// الأسماء العربية: السجل مكتوب زي ما البنك المركزي كتبه، والاسم المخزّن ساعات
/// بيكون أقصر («البنك الأهلي» بدل «البنك الأهلي المصري»). فمرحلتين:
/// - الاسم الكامل: أطول اسم في السجل موجود جوه الاسم اللي المستخدم كتبه.
/// - الاسم المختصر: أقرب اسم في السجل بيحتوي اللي المستخدم كتبه — «البنك الأهلي»
///   جوه المصري وجوه الكويتي، والمصري أقرب (الزيادة فيه أقل).
/// «مصرف» لوحده كلمة عامة ومش بتطابق.
List<String> _arabicCandidates(BankEntry entry) => <String>[
  entry.nameAr,
  if (entry.nameAr.contains(' - '))
    entry.nameAr.substring(0, entry.nameAr.indexOf(' - ')).trim(),
];

/// كلمات معناها «بنك» أو «كاش» ومش أسماء بنوك. لو المستخدم كتب واحدة منهم
/// لوحده مش بنطابقها بحد — «مصرف» لوحدها مش المصرف المتحد.
///
/// ليه موجودة: البنوك بتدخل المطابقة الجزئية بحد ٤ حروف (عشان «أهلي» توصل
/// للمصري)، وساعتها «مصرف» بقت تلاقي «المصرف المتحد». القايمة دي بتمنع الكلمة
/// العامة إنها تتاخد كاسم، وبتتخطى بعد المطابقة الكاملة فمش بتأثر على أي اسم
/// حقيقي فيه زيادة («مصرف أبوظبي الإسلامي - مصر» بيفضل ٢٥).
///
/// أي كلمة تتزود هنا لازم يتزود معاها اختبار في
/// `test/wallet_register_test.dart`: الكلمة لوحدها مفيش، والاسم اللي فيها
/// الكلمة بيفضل بيتطابق.
const Set<String> kGenericBankWords = <String>{'بنك', 'مصرف', 'كاش'};

BankEntry? _entryByArabicName(String raw) {
  final String name = _normalizeArabic(raw);

  // المرحلة الأولى: مطابقة كاملة لاسم في السجل — تفوز مهما كان طول الاسم،
  // لأن الاسم اللي اتكتب كله ماينفعش يتلبّس على بنك تاني.
  for (final BankEntry entry in _allEntries) {
    for (final String candidate in _arabicCandidates(entry)) {
      if (_normalizeArabic(candidate) == name) return entry;
    }
  }

  if (kGenericBankWords.contains(name)) return null;

  // المرحلة التانية جزئية. (أ) الاسم اللي كتبه المستخدم بيحتوي اسم من السجل —
  // الأطول يفوز، وحد أدنى ٦ حروف للاسم الموجود في السجل.
  BankEntry? best;
  int bestLength = 0;
  for (final BankEntry entry in _allEntries) {
    for (final String candidate in _arabicCandidates(entry)) {
      final String normalized = _normalizeArabic(candidate);
      if (normalized.length < 6 || normalized.length <= bestLength) continue;
      if (name.contains(normalized)) {
        best = entry;
        bestLength = normalized.length;
      }
    }
  }
  if (best != null) return best;

  // (ب) الاسم أقصر من اسم السجل — الأقرب يفوز (أقل حروف زيادة). البنوك بتتجرب
  // الأول وبحد أدنى ٤ حروف، عشان «أهلي» توصل للمصري. المحافظ أسماء ماركات
  // والاختصار فيها أخطر، فبتفضل على ٦ حروف.
  final BankEntry? bankClosest = _closestArabic(name, kEgyptBanks, 4);
  if (bankClosest != null) return bankClosest;
  return _closestArabic(name, kEgyptWallets, 6);
}

/// أقرب اسم في [group] بيحتوي [name]، بحد أدنى [minLength] حروف.
BankEntry? _closestArabic(String name, List<BankEntry> group, int minLength) {
  if (name.length < minLength) return null;
  int closest = 1 << 30;
  BankEntry? winner;
  for (final BankEntry entry in group) {
    for (final String candidate in _arabicCandidates(entry)) {
      final String normalized = _normalizeArabic(candidate);
      if (normalized.length < minLength || !normalized.contains(name)) continue;
      final int extra = normalized.length - name.length;
      if (extra < closest) {
        closest = extra;
        winner = entry;
      }
    }
  }
  return winner;
}

BankEntry? bankEntryFor(String raw) {
  final BankEntry? byArabic = _entryByArabicName(raw);
  if (byArabic != null) return byArabic;
  final String name = raw.toUpperCase();
  // المرسل مش دايمًا بيكتب اسم البنك زي ما هو في السجل: «EmiratesNBD» من غير
  // مسافة، والسجل فيه «EMIRATES NBD». المقارنة من غير مسافات بتخلي المرسل
  // يلاقي بنكه، فالصف بيعرض اللوجو بدل حرفين من أول اسمه.
  final String compact = name.replaceAll(RegExp(r'[^A-Z0-9]'), '');
  BankEntry? best;
  int bestLength = 0;
  for (final BankEntry entry in _allEntries) {
    for (final String code in entry.codes) {
      if (code.length <= bestLength) continue;
      final String compactCode = code.replaceAll(RegExp(r'[^A-Z0-9]'), '');
      if (code.length <= 2
          ? _wholeWord(name, code)
          : name.contains(code) ||
                (compactCode.length > 2 && compact.contains(compactCode))) {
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

/// Names allowed to resolve a printed tail across banks. Unlike the directory's
/// display lookup, this must not match a fragment of an unknown sender name.
bool isTailLinkingNetworkSender(String raw) {
  final String sender = _normalizeArabic(raw).toUpperCase();
  if (sender == 'IPN') return true;
  for (final BankEntry entry in kEgyptWallets) {
    if (entry.number != 105 && entry.number != 106)
      continue; // InstaPay, Meeza.
    if (entry.codes.contains(sender) ||
        sender == _normalizeArabic(entry.nameAr)) {
      return true;
    }
  }
  return false;
}

/// أول حرف من أول كلمتين في المرسل.
///
/// المرسل اللي مالوش بنك في السجل («MOB-WALLET»، «PAY-SERVICE») كان بياخد أول
/// حرفين من الكلمة الأولى، فكان بيطلع «MO» و«PA» — بيبان زي اسم مقطوع. أول
/// حرف من كل كلمة بيقرا كاختصار مقصود: «MW» و«PS».
String _initials(String raw, String latinFallback) {
  final List<String> words = raw
      .split(RegExp(r'[^A-Za-z0-9]+'))
      .map((String w) => _lettersOnly(w))
      .where((String w) => w.isNotEmpty)
      .toList();
  if (words.length >= 2) return '${words[0][0]}${words[1][0]}';
  if (words.length == 1) {
    final String word = words.first;
    return word.length <= 3 ? word : word.substring(0, 1);
  }
  return latinFallback.length <= 3
      ? latinFallback
      : latinFallback.substring(0, 1);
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
  final bool before =
      at == 0 || !RegExp(r'[A-Z0-9]').hasMatch(haystack[at - 1]);
  final int end = at + needle.length;
  final bool after =
      end == haystack.length || !RegExp(r'[A-Z0-9]').hasMatch(haystack[end]);
  return before && after;
}

/// هوية الكارت للمحافظ اللي ليها theme في bank_card_theme.dart. المفتاح هو رقم
/// السجل، فمفيش قايمة تانية للأسماء — الريجستر هو المصدر الوحيد.
const Map<int, String> kWalletThemeIds = <int, String>{
  101: 'vodafone_cash',
  105: 'instapay',
};

/// هوية الكارت لمحفظة أو شبكة دفع، أو '' لو الاسم مش منهم.
String nonBankIdentityFor(String raw) {
  final BankEntry? entry = bankEntryFor(raw);
  if (entry == null) return '';
  return kWalletThemeIds[entry.number] ?? '';
}

/// الحروف اللي بتتكتب في الخانة لما البنك مالوش لوجو في السجل.
///
/// الأولوية: الكود اللاتيني المحفوظ مع الاسم، وبعده كود السجل، وبعده حروف
/// المرسل نفسه. فودافون كاش مرسلها «VF-CASH» ومش على سجل البنوك، فبتاخد «VF»
/// بدل خانة فاضية. ومرسل عربي بالكامل بياخد أول حرف عربي.
String bankMarkLetters(String raw) {
  final String monogram = bankMonogram(raw);
  if (monogram.isNotEmpty) return monogram;
  final String latin = _lettersOnly(raw);
  if (latin.isNotEmpty) return _initials(raw, latin);
  for (final int unit in raw.trim().runes) {
    final String ch = String.fromCharCode(unit);
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(ch)) return ch;
  }
  return '';
}
