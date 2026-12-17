// سطح الشاشة الرئيسية: الأرقام اللي الودجت بيعرضها، جاهزة زي ما التطبيق
// حسبها.
//
// الودجت مالوش حسابات. كل رقم هنا طلع من `spending.dart` — نفس الدوال اللي
// شاشة التحليلات والتقرير الشهري بيقروا منها — واتنسّق بـ`formatMoney`،
// فبيوصل لأندرويد كنص جاهز بيتعرض زي ما هو، ومفيش رقم بيتحسب مرتين بقاعدتين.
//
// ولو الشهر مفيهوش حركات، مفيش أصفار بتتعرض كأنها حقيقة: في سبب مكتوب
// بالعربي، والودجت بيقوله بدل الرقم (نفس قاعدة `PeriodTotals.hasNoData`).
import 'dart:convert';

import '../../money_format.dart';
import '../../month_compare.dart' show kArabicMonths;
import '../../spending.dart';

/// حساب واحد بالشكل اللي بيتعرض في ورقة الإضافة السريعة.
class SurfaceAccount {
  const SurfaceAccount({required this.id, required this.label});

  final int id;

  /// نص جاهز: البنك ونوع الحساب وآخر أرقامه.
  final String label;

  Map<String, Object?> toJson() => <String, Object?>{'id': id, 'label': label};

  static SurfaceAccount? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    final Object? label = raw['label'];
    if (id is! int || label is! String || label.isEmpty) return null;
    return SurfaceAccount(id: id, label: label);
  }
}

/// اللي الودجت بيعرضه: أرقام الشهر كنصوص جاهزة، وقت آخر تحديث، وسبب لو
/// مفيش أرقام.
class SurfaceSnapshot {
  const SurfaceSnapshot({
    required this.monthLabel,
    required this.expenseText,
    required this.incomeText,
    required this.netText,
    required this.updatedText,
    required this.reason,
    required this.accounts,
    required this.publishedAt,
  });

  /// اسم الشهر وسنته: «ديسمبر 2026».
  final String monthLabel;

  /// المصروف قبل الاسترداد، منسّق.
  final String expenseText;

  /// الدخل، منسّق.
  final String incomeText;

  /// الصافي = الدخل − المصروف + الاسترداد، منسّق.
  final String netText;

  /// «آخر تحديث 3:40 م».
  final String updatedText;

  /// ليه مفيش أرقام. `null` معناها الأرقام موجودة.
  final String? reason;

  /// الحسابات المفتوحة، عشان ورقة الإضافة السريعة تختار منها.
  final List<SurfaceAccount> accounts;

  final DateTime publishedAt;

  /// الأرقام اللي في الملف دي أرقام حقيقية مش بديل.
  bool get hasNumbers => reason == null;

  /// بيبني من إجمالي الشهر. لو الشهر مفيهوش ولا حركة، بيرجع نسخة بسبب
  /// مكتوب بدل ما يبعت أصفار.
  factory SurfaceSnapshot.fromTotals({
    required DateTime month,
    required PeriodTotals totals,
    required List<SurfaceAccount> accounts,
    required DateTime publishedAt,
  }) {
    final String monthLabel = arabicMonthLabel(month);
    final String updated = 'آخر تحديث ${formatClockArabic(publishedAt)}';
    if (totals.hasNoData) {
      return SurfaceSnapshot(
        monthLabel: monthLabel,
        expenseText: '',
        incomeText: '',
        netText: '',
        updatedText: updated,
        reason: 'لسه مفيش حركات في $monthLabel. أول ما تسجّل حركة، '
            'الأرقام تظهر هنا.',
        accounts: accounts,
        publishedAt: publishedAt,
      );
    }
    return SurfaceSnapshot(
      monthLabel: monthLabel,
      expenseText: formatMoney(totals.expenseGross),
      incomeText: formatMoney(totals.income),
      netText: formatMoney(totals.net),
      updatedText: updated,
      reason: null,
      accounts: accounts,
      publishedAt: publishedAt,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'has_numbers': hasNumbers,
        'month': monthLabel,
        'expense': expenseText,
        'income': incomeText,
        'net': netText,
        'updated': updatedText,
        'reason': reason,
        'accounts': <Object?>[for (final SurfaceAccount a in accounts) a.toJson()],
        'published_at': publishedAt.toIso8601String(),
      };

  String encode() => jsonEncode(toJson());

  /// بيقرا ملف الودجت. أي حاجة مش مفهومة — بما فيهم ملف مقصوص — بترجع
  /// `null` بدل ما تكسر اللي بيقراه.
  static SurfaceSnapshot? fromJsonString(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return null;
    }
    if (decoded is! Map) return null;
    final Object? month = decoded['month'];
    final Object? publishedAt = decoded['published_at'];
    if (month is! String || publishedAt is! String) return null;
    final DateTime? at = DateTime.tryParse(publishedAt);
    if (at == null) return null;
    final Object? reason = decoded['reason'];
    final Object? accounts = decoded['accounts'];
    return SurfaceSnapshot(
      monthLabel: month,
      expenseText: '${decoded['expense'] ?? ''}',
      incomeText: '${decoded['income'] ?? ''}',
      netText: '${decoded['net'] ?? ''}',
      updatedText: '${decoded['updated'] ?? ''}',
      reason: reason is String && reason.isNotEmpty ? reason : null,
      accounts: <SurfaceAccount>[
        if (accounts is List)
          for (final Object? entry in accounts)
            if (SurfaceAccount.fromJson(entry) case final SurfaceAccount a) a,
      ],
      publishedAt: at,
    );
  }
}

/// اسم الشهر بالعربي مع السنة: «ديسمبر 2026». الأرقام لاتينية.
String arabicMonthLabel(DateTime month) =>
    '${kArabicMonths[month.month - 1]} ${month.year}';

/// الوقت بالساعة والدقيقة بصيغة عربية وأرقام لاتينية: «3:40 م».
///
/// مفيش دقايق مخفية ولا صيغة 24 ساعة: الودجت بيعرض سطر صغير، واللي بيقراه
/// عايز يعرف الساعة اللي الأرقام اتحدثت فيها.
String formatClockArabic(DateTime at) {
  final int hour24 = at.hour;
  final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final String minute = at.minute.toString().padLeft(2, '0');
  return '$hour12:$minute ${hour24 < 12 ? 'ص' : 'م'}';
}
