// حساب الثروة: إيه اللي ليه، وإيه اللي عليه، والصافي بينهم.
//
// كل ده دوال صافية على أرقام داخلة، فبتتّختبر من غير قاعدة بيانات ومن غير
// شبكة. القواعد:
//   • الفلوس في الحسابات = أرصدة الحسابات المفتوحة، **من غير كروت الائتمان**.
//     رصيد الكارت مش فلوس، هو اللي عليه (زي ما `account_types.dart` بيقول).
//   • اللي على الكروت = رصيد كارت الائتمان.
//   • اللي في الأقساط = المتبقي في كل خطة شغالة.
//   • الذهب = جرامات × سعر الجرام **اللي المستخدم كتبه** (عيار 24، ومقيّس
//     للعيار بنسبة العيار). التطبيق مابيجيبش سعر من برّه.
//   • الأصل اللي مالوش سعر (ذهب من غير سعر مكتوب) بيتعلّم `missingRate`
//     والصافي كله بيتعلّم إنه ناقص — مش بيتحسب صفر كأنه ولا حاجة.
library;

import '../../instalments.dart';
import 'wealth_store.dart';

/// نوع الأصل، زي ما التوزيع بيعرضه.
enum WealthKind { cash, gold, stocks, realEstate, certificates, other }

extension WealthKindText on WealthKind {
  String get label {
    switch (this) {
      case WealthKind.cash:
        return 'نقد';
      case WealthKind.gold:
        return 'ذهب';
      case WealthKind.stocks:
        return 'أسهم';
      case WealthKind.realEstate:
        return 'عقار';
      case WealthKind.certificates:
        return 'شهادات';
      case WealthKind.other:
        return 'أخرى';
    }
  }

  /// النوع ده بيدخل وعاء الزكاة افتراضيًا؟
  ///
  /// النقد والذهب والأسهم والشهادات: أيوه. العقار و«أخرى»: لأ، لأن العقار
  /// اللي ساكن فيه مش وعاء، و«أخرى» مش معروف. والمستخدم بيقدر يغيّر أي سطر.
  bool get zakatableByDefault =>
      this != WealthKind.realEstate && this != WealthKind.other;
}

/// سطر واحد في الشاشة: أصل أو التزام.
class WealthLine {
  const WealthLine({
    required this.key,
    required this.kind,
    required this.label,
    required this.amount,
    required this.detail,
    this.missingRate = false,
  });

  /// مفتاح ثابت للسطر، بيتستخدم في اختيارات الزكاة والحذف.
  final String key;
  final WealthKind kind;
  final String label;
  final double amount;

  /// من فين الرقم: «3 حسابات مفتوحة»، «12.5 جرام عيار 21».
  final String detail;

  /// السطر محتاج سعر جرام مش مكتوب، فقيمته مش معروفة.
  final bool missingRate;
}

/// حصة نوع في التوزيع.
class AllocationSlice {
  const AllocationSlice({
    required this.kind,
    required this.amount,
    required this.share,
  });

  final WealthKind kind;
  final double amount;

  /// من 0 لـ1.
  final double share;
}

/// الحساب كله.
class WealthBreakdown {
  const WealthBreakdown({
    required this.assets,
    required this.debts,
    required this.allocation,
  });

  final List<WealthLine> assets;
  final List<WealthLine> debts;

  /// توزيع الأصول على الأنواع، الأكبر الأول.
  final List<AllocationSlice> allocation;

  double get assetsTotal => assets.fold<double>(
    0,
    (double sum, WealthLine line) => sum + line.amount,
  );

  double get debtsTotal =>
      debts.fold<double>(0, (double sum, WealthLine line) => sum + line.amount);

  double get net => assetsTotal - debtsTotal;

  /// فيه أصل قيمته مش معروفة (ذهب من غير سعر). الصافي اللي على الشاشة ناقص.
  bool get incomplete => assets.any((WealthLine line) => line.missingRate);

  List<WealthLine> linesOf(WealthKind kind) =>
      assets.where((WealthLine line) => line.kind == kind).toList();

  double totalOf(WealthKind kind) =>
      linesOf(kind)
          .fold<double>(0, (double sum, WealthLine line) => sum + line.amount);

  /// الأصول المؤهلة للزكاة قبل اختيارات المستخدم.
  List<WealthLine> get zakatCandidates =>
      assets.where((WealthLine line) => line.kind.zakatableByDefault).toList();
}

WealthKind kindOfManualAsset(String kind) {
  switch (kind) {
    case 'real_estate':
      return WealthKind.realEstate;
    case 'certificates':
      return WealthKind.certificates;
    case 'stocks':
      return WealthKind.stocks;
    case 'cash':
      return WealthKind.cash;
    default:
      return WealthKind.other;
  }
}

String manualAssetKindLabel(String kind) => kindOfManualAsset(kind).label;

/// أنواع الأصل اللي المستخدم بيختار منها في شيت «ضيف أصل».
const List<String> kManualAssetKinds = <String>[
  'cash',
  'stocks',
  'certificates',
  'real_estate',
  'other',
];

/// مفتاح سطر النقد المجمّع.
const String kCashLineKey = 'cash';

/// مفتاح سطر الذهب لعيار.
String goldLineKey(int karat) => 'gold:$karat';

/// مفتاح سطر أصل يدخّله المستخدم.
String assetLineKey(int id) => 'asset:$id';

/// بيبني الحساب كله من بيانات التطبيق + أصول المسار + سعر الذهب المكتوب.
///
/// [accounts] صفوف جدول الحسابات زي ما `DatabaseService.getAccounts` بيرجّعها،
/// و[plans] خطط الأقساط، و[rate] سعر الجرام اللي المستخدم كتبه (أو null لو
/// لسه ما كتبوش — وقتها الذهب بيتعلّم إنه محتاج سعر).
WealthBreakdown computeWealth({
  required List<Map<String, dynamic>> accounts,
  required List<InstalmentPlan> plans,
  required List<ManualAsset> manualAssets,
  required List<GoldHolding> gold,
  required GoldRate? rate,
}) {
  final List<WealthLine> assets = <WealthLine>[];
  final List<WealthLine> debts = <WealthLine>[];

  // ——— الفلوس في الحسابات ———
  double cashTotal = 0;
  int openAccounts = 0;
  for (final Map<String, dynamic> account in accounts) {
    if (account['closed_at'] != null) continue;
    if ('${account['account_type'] ?? ''}' == 'credit_card') continue;
    cashTotal += (account['balance'] as num?)?.toDouble() ?? 0;
    openAccounts += 1;
  }
  if (openAccounts > 0) {
    assets.add(
      WealthLine(
        key: kCashLineKey,
        kind: WealthKind.cash,
        label: 'الفلوس في حساباتك',
        amount: cashTotal,
        detail: openAccounts == 1
            ? 'حساب واحد مفتوح'
            : '$openAccounts حسابات مفتوحة',
      ),
    );
  }

  // ——— أصول المستخدم ———
  for (final ManualAsset asset in manualAssets) {
    assets.add(
      WealthLine(
        key: assetLineKey(asset.id),
        kind: kindOfManualAsset(asset.kind),
        label: asset.name,
        amount: asset.valueEgp,
        detail: manualAssetKindLabel(asset.kind),
      ),
    );
  }

  // ——— الذهب ———
  final Map<int, double> gramsByKarat = <int, double>{};
  for (final GoldHolding item in gold) {
    gramsByKarat[item.karat] = (gramsByKarat[item.karat] ?? 0) + item.grams;
  }
  final List<int> karats = gramsByKarat.keys.toList()..sort();
  for (final int karat in karats) {
    final double grams = gramsByKarat[karat]!;
    final bool missing = rate == null;
    assets.add(
      WealthLine(
        key: goldLineKey(karat),
        kind: WealthKind.gold,
        label: 'ذهب عيار $karat',
        amount: missing ? 0 : grams * rate.perGram(karat),
        detail: '$grams جرام',
        missingRate: missing,
      ),
    );
  }

  // ——— اللي عليه ———
  double cardDebt = 0;
  int cards = 0;
  for (final Map<String, dynamic> account in accounts) {
    if (account['closed_at'] != null) continue;
    if ('${account['account_type'] ?? ''}' != 'credit_card') continue;
    cardDebt += (account['balance'] as num?)?.toDouble() ?? 0;
    cards += 1;
  }
  if (cards > 0 && cardDebt != 0) {
    debts.add(
      WealthLine(
        key: 'cards',
        kind: WealthKind.other,
        label: 'اللي على الكروت',
        amount: cardDebt,
        detail: cards == 1 ? 'كارت واحد' : '$cards كروت',
      ),
    );
  }

  double instalmentsLeft = 0;
  int activePlans = 0;
  for (final InstalmentPlan plan in plans) {
    if (!plan.isActive) continue;
    if (plan.remainingAmount <= 0) continue;
    instalmentsLeft += plan.remainingAmount;
    activePlans += 1;
  }
  if (activePlans > 0) {
    debts.add(
      WealthLine(
        key: 'instalments',
        kind: WealthKind.other,
        label: 'الباقي في الأقساط',
        amount: instalmentsLeft,
        detail: activePlans == 1 ? 'خطة واحدة شغالة' : '$activePlans خطط شغالة',
      ),
    );
  }

  // ——— التوزيع ———
  final double total = assets.fold<double>(
    0,
    (double sum, WealthLine line) => sum + line.amount,
  );
  final Map<WealthKind, double> byKind = <WealthKind, double>{};
  for (final WealthLine line in assets) {
    byKind[line.kind] = (byKind[line.kind] ?? 0) + line.amount;
  }
  final List<AllocationSlice> allocation = <AllocationSlice>[];
  for (final WealthKind kind in WealthKind.values) {
    final double amount = byKind[kind] ?? 0;
    if (amount <= 0) continue;
    allocation.add(
      AllocationSlice(
        kind: kind,
        amount: amount,
        share: total <= 0 ? 0 : amount / total,
      ),
    );
  }
  allocation.sort(
    (AllocationSlice a, AllocationSlice b) => b.amount.compareTo(a.amount),
  );

  return WealthBreakdown(assets: assets, debts: debts, allocation: allocation);
}

/// اتجاه صافي الثروة من اللقطات اليومية.
class WealthTrend {
  const WealthTrend({
    required this.from,
    required this.to,
    required this.change,
    required this.days,
    required this.fromDay,
    required this.toDay,
  });

  final double from;
  final double to;
  final double change;
  final int days;

  /// يوم اللقطة الأقدم والأحدث.
  final DateTime fromDay;
  final DateTime toDay;

  bool get isUp => change > 0;
}

/// أول وآخر لقطة في المدى.
///
/// [snapshots] الأحدث الأول زي ما الجدول بيرجّعها. لقطة واحدة مش اتجاه.
WealthTrend? trendFrom(List<WealthSnapshot> snapshots) {
  if (snapshots.length < 2) return null;
  final WealthSnapshot newest = snapshots.first;
  final WealthSnapshot oldest = snapshots.last;
  final DateTime a = DateTime.parse(oldest.day);
  final DateTime b = DateTime.parse(newest.day);
  final int days = b.difference(a).inDays;
  if (days <= 0) return null;
  return WealthTrend(
    from: oldest.netEgp,
    to: newest.netEgp,
    change: newest.netEgp - oldest.netEgp,
    days: days,
    fromDay: a,
    toDay: b,
  );
}

/// مفتاح يوم اللقطة: `2026-12-17`.
String snapshotDay(DateTime now) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${now.year}-${two(now.month)}-${two(now.day)}';
}
