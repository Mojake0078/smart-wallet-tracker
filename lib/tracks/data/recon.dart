/// جرد الحساب: صورة بتاريخ، ومقارنة رصيد كشف الحساب باللي التطبيق شايفه.
///
/// الفرق بين ده وبين «مزامنة الحسابات» اللي في التطبيق: المزامنة بتقارن
/// صافي الحركات بالرصيد في اللحظة، ومابتسيبش أثر. الجرد بيسجّل صورة كل مرة:
/// التاريخ، الرصيد اللي المستخدم شافه في البنك، رصيد التطبيق، والفرق — عشان
/// الفرق يبقى له تاريخ وقصة، ويبقى في تذكير أسبوعي أو شهري.
///
/// قاعدة ثابتة هنا: **الفرق مابيتقفلش لوحده**. الجرد بيسجّل الرقم وبيقول
/// اللي مش عارفه، ومابيعدّلش رصيد أي حساب. أي تفسير للفرق بيدخل من المستخدم
/// في خانة الملاحظة، مش من التطبيق.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable;

import '../../piastres.dart';
import 'labels.dart';
import 'period.dart' show oraDateAr;

/// حكم الجرد على الحساب في اللحظة اللي اتاخد فيها.
enum OraReconVerdict {
  /// مفيش رصيد كشف مكتوب، فمفيش مقارنة.
  unknown,

  /// الرقمين متفقين.
  matched,

  /// في فرق.
  difference,
}

/// كل قد إيه التطبيق بيفكّر المستخدم بالجرد.
enum OraReconCadence { weekly, monthly, off }

extension OraReconCadenceInfo on OraReconCadence {
  String get labelAr {
    switch (this) {
      case OraReconCadence.weekly:
        return 'كل أسبوع';
      case OraReconCadence.monthly:
        return 'كل شهر';
      case OraReconCadence.off:
        return 'من غير تذكير';
    }
  }

  /// الأيام بين جردتين.
  int get days {
    switch (this) {
      case OraReconCadence.weekly:
        return 7;
      case OraReconCadence.monthly:
        return 30;
      case OraReconCadence.off:
        return 0;
    }
  }
}

/// صورة جرد واحدة.
@immutable
class OraReconEntry {
  const OraReconEntry({
    required this.id,
    required this.at,
    required this.accountId,
    required this.accountLabel,
    required this.appBalance,
    required this.statementBalance,
    required this.transactionCount,
    required this.firstAt,
    required this.lastAt,
    required this.unknowns,
    this.note,
  });

  final String id;
  final DateTime at;
  final int accountId;
  final String accountLabel;

  /// رصيد الحساب المسجّل في التطبيق وقت الجرد.
  final double appBalance;

  /// رصيد كشف الحساب/تطبيق البنك اللي المستخدم كتبه، أو null لو مكتابش.
  final double? statementBalance;

  /// عدد الحركات المسجّلة على الحساب وقت الجرد.
  final int transactionCount;
  final DateTime? firstAt;
  final DateTime? lastAt;

  /// اللي الجرد ده مش عارفه، بالعربي.
  final List<String> unknowns;

  /// ملاحظة المستخدم، لو كتب واحدة.
  final String? note;

  /// الفرق = كشف الحساب − رصيد التطبيق. سالب يعني التطبيق شايف فلوس أكتر.
  double? get difference => statementBalance == null
      ? null
      : poundsFromPiastres(
          piastresFromPounds(statementBalance!) -
              piastresFromPounds(appBalance),
        );

  OraReconVerdict get verdict {
    final double? diff = difference;
    if (diff == null) return OraReconVerdict.unknown;
    return diff == 0 ? OraReconVerdict.matched : OraReconVerdict.difference;
  }

  /// سطر واحد للقايمة.
  String get summaryAr {
    switch (verdict) {
      case OraReconVerdict.unknown:
        return 'اتسجّل رصيد التطبيق بس، مفيش رصيد كشف للمقارنة.';
      case OraReconVerdict.matched:
        return 'الرصيدين متفقين.';
      case OraReconVerdict.difference:
        return 'فرق ${oraMoney(difference!.abs())} مش متفسّر.';
    }
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'at': at.toIso8601String(),
    'account_id': accountId,
    'account_label': accountLabel,
    'app_balance_piastres': piastresFromPounds(appBalance),
    'statement_balance_piastres': nullablePiastresFromPounds(statementBalance),
    'transaction_count': transactionCount,
    'first_at': firstAt?.toIso8601String(),
    'last_at': lastAt?.toIso8601String(),
    'unknowns': unknowns,
    if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
  };

  static OraReconEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? at = raw['at'];
    final Object? accountId = raw['account_id'];
    if (at is! String || accountId is! num) return null;
    final DateTime? when = DateTime.tryParse(at);
    if (when == null) return null;
    final Object? first = raw['first_at'];
    final Object? last = raw['last_at'];
    double? balance(String key) {
      final String piastreKey = '${key}_piastres';
      if (raw.containsKey(piastreKey)) {
        final Object? cents = raw[piastreKey];
        return cents is int && cents.abs() <= maxStoredPiastres
            ? poundsFromPiastres(cents)
            : null;
      }
      final Object? pounds = raw[key];
      if (pounds is! num) return null;
      try {
        return poundsFromPiastres(piastresFromPounds(pounds));
      } on FormatException {
        return null;
      } on RangeError {
        return null;
      }
    }

    return OraReconEntry(
      id: '${raw['id'] ?? '${accountId.toInt()}-${when.millisecondsSinceEpoch}'}',
      at: when,
      accountId: accountId.toInt(),
      accountLabel: '${raw['account_label'] ?? 'حساب'}',
      appBalance: balance('app_balance') ?? 0,
      statementBalance: balance('statement_balance'),
      transactionCount: (raw['transaction_count'] as num?)?.toInt() ?? 0,
      firstAt: first is String ? DateTime.tryParse(first) : null,
      lastAt: last is String ? DateTime.tryParse(last) : null,
      unknowns: <String>[
        for (final Object? line
            in (raw['unknowns'] as List<Object?>? ?? const <Object?>[]))
          '$line',
      ],
      note: raw['note'] is String ? raw['note']! as String : null,
    );
  }
}

/// دفتر الجرد: الصور المحفوظة، والتذكير.
@immutable
class OraReconJournal {
  const OraReconJournal({
    this.entries = const <OraReconEntry>[],
    this.cadence = OraReconCadence.weekly,
  });

  /// الأحدث الأول.
  final List<OraReconEntry> entries;
  final OraReconCadence cadence;

  DateTime? get lastAt => entries.isEmpty ? null : entries.first.at;

  /// الجرد الأخير لحساب واحد.
  OraReconEntry? lastForAccount(int accountId) {
    for (final OraReconEntry entry in entries) {
      if (entry.accountId == accountId) return entry;
    }
    return null;
  }

  /// ميعاد الجرد الجاي، أو null لو التذكير مقفول.
  DateTime? nextDue(DateTime now) {
    if (cadence == OraReconCadence.off) return null;
    final DateTime? last = lastAt;
    if (last == null) return now;
    return DateTime(last.year, last.month, last.day + cadence.days);
  }

  /// الجرد مستحق؟ أول مرة (مفيش صور) مستحق دايماً.
  bool isDue(DateTime now) {
    if (cadence == OraReconCadence.off) return false;
    final DateTime? next = nextDue(now);
    if (next == null) return false;
    return !now.isBefore(next);
  }

  /// كام يوم فاتوا من آخر جرد، أو null لو مفيش.
  int? daysSinceLast(DateTime now) {
    final DateTime? last = lastAt;
    if (last == null) return null;
    final DateTime a = DateTime(last.year, last.month, last.day);
    final DateTime b = DateTime(now.year, now.month, now.day);
    return b.difference(a).inDays;
  }

  OraReconJournal copyWith({
    List<OraReconEntry>? entries,
    OraReconCadence? cadence,
  }) => OraReconJournal(
    entries: entries ?? this.entries,
    cadence: cadence ?? this.cadence,
  );

  String toJson() => jsonEncode(<String, Object?>{
    'version': 2,
    'cadence': cadence.name,
    'entries': <Object?>[
      for (final OraReconEntry entry in entries) entry.toJson(),
    ],
  });

  static OraReconJournal fromJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const OraReconJournal();
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      // دفتر تالف مايوقفش الشاشة: بيفتح فاضي والمستخدم يقدر يبدأ من جديد.
      return const OraReconJournal();
    }
    if (decoded is! Map) return const OraReconJournal();
    final List<OraReconEntry> entries = <OraReconEntry>[
      for (final Object? item
          in (decoded['entries'] as List<Object?>? ?? const <Object?>[]))
        if (OraReconEntry.fromJson(item) != null) OraReconEntry.fromJson(item)!,
    ]..sort((OraReconEntry a, OraReconEntry b) => b.at.compareTo(a.at));
    OraReconCadence cadence = OraReconCadence.weekly;
    for (final OraReconCadence value in OraReconCadence.values) {
      if (value.name == decoded['cadence']) cadence = value;
    }
    return OraReconJournal(entries: entries, cadence: cadence);
  }
}

/// أكتر عدد صور محفوظة. الجرد الأسبوعي في سنتين حوالي ١٠٤ صورة، فالسقف ده
/// بيمنع المفتاح إنه يكبر من غير حد.
const int kOraReconMaxEntries = 400;

/// بيبني صورة جرد لحساب واحد من الحركات المسجّلة.
OraReconEntry buildOraReconEntry({
  required Map<String, dynamic> account,
  required List<Map<String, dynamic>> transactions,
  required DateTime at,
  double? statementBalance,
  String? note,
}) {
  final int id = (account['id'] as num?)?.toInt() ?? 0;
  final String label = oraAccountLabel(account);
  final double appBalance = (account['balance'] as num?)?.toDouble() ?? 0;

  int count = 0;
  DateTime? first;
  DateTime? last;
  for (final Map<String, dynamic> tx in transactions) {
    final Object? accountId = tx['account_id'];
    if (accountId is! num || accountId.toInt() != id) continue;
    final DateTime? when = oraWhenOf(tx);
    if (when == null) continue;
    count++;
    if (first == null || when.isBefore(first)) first = when;
    if (last == null || when.isAfter(last)) last = when;
  }

  final double? difference = statementBalance == null
      ? null
      : poundsFromPiastres(
          piastresFromPounds(statementBalance) - piastresFromPounds(appBalance),
        );
  final List<String> unknowns = <String>[
    if (statementBalance == null)
      'مفيش رصيد كشف مكتوب، فالصورة دي بتسجّل رصيد التطبيق بس، ومفيش مقارنة '
          'اتعملت.',
    'الجرد بيقارن الأرقام المسجّلة. لو رسالة ما وصلتش التطبيق، الرقمين ممكن '
        'يتفقوا والحركة تفضل ناقصة.',
    if (count == 0)
      'مفيش حركات مسجّلة على الحساب ده، فرصيد التطبيق هو الرقم اللي اتكتب وقت '
          'ما الحساب اتضاف.',
    if (difference != null && difference != 0)
      'الفرق ${oraMoney(difference.abs())} مش متفسّر في الجرد ده. الجرد '
          'مابيعدّلش الرصيد ومابيدّعيش إنه عرف السبب: ممكن حركة مش مسجّلة، رسوم '
          'ما وصلتش رسالة، رصيد افتتاحي قبل أول رسالة محفوظة، أو حركة اتسجلت '
          'مرتين.',
    if (difference != null && difference == 0)
      'الرصيدين متفقين في اللحظة دي. ده مش إثبات إن كل حركة اتسجّلت: رسالة '
          'ضايعة بعد الجرد مابتغيّرش الرقم.',
    if (first != null && last != null)
      'الجرد بيغطي الحركات المسجّلة من ${oraDateAr(first)} إلى '
          '${oraDateAr(last)}؛ أي حركة قبل أول رسالة محفوظة مش محسوبة.',
  ];

  return OraReconEntry(
    id: '$id-${at.millisecondsSinceEpoch}',
    at: at,
    accountId: id,
    accountLabel: label,
    appBalance: appBalance,
    statementBalance: statementBalance,
    transactionCount: count,
    firstAt: first,
    lastAt: last,
    unknowns: unknowns,
    note: note,
  );
}

/// مخزن المفاتيح اللي التطبيق بيستخدمه (`app_meta`)، بلا تعديل على الجدول.
abstract class OraMetaStore {
  Future<String?> readMeta(String key);
  Future<void> writeMeta(String key, String value);
}

/// مفتاح دفتر الجرد في `app_meta`. ثابت: تغييره بيمسح تاريخ المستخدم.
const String kOraReconMetaKey = 'ora.data.recon.v1';

/// قراءة وكتابة دفتر الجرد.
class OraReconStore {
  OraReconStore(this._store);

  final OraMetaStore _store;

  Future<OraReconJournal> load() async {
    final String? raw = await _store.readMeta(kOraReconMetaKey);
    return OraReconJournal.fromJson(raw);
  }

  Future<OraReconJournal> add(OraReconEntry entry) async {
    final OraReconJournal current = await load();
    final List<OraReconEntry> entries = <OraReconEntry>[
      entry,
      ...current.entries,
    ]..sort((OraReconEntry a, OraReconEntry b) => b.at.compareTo(a.at));
    final OraReconJournal next = current.copyWith(
      entries: entries.take(kOraReconMaxEntries).toList(),
    );
    await _store.writeMeta(kOraReconMetaKey, next.toJson());
    return next;
  }

  Future<OraReconJournal> setCadence(OraReconCadence cadence) async {
    final OraReconJournal current = await load();
    final OraReconJournal next = current.copyWith(cadence: cadence);
    await _store.writeMeta(kOraReconMetaKey, next.toJson());
    return next;
  }

  Future<OraReconJournal> clear() async {
    await _store.writeMeta(kOraReconMetaKey, const OraReconJournal().toJson());
    return const OraReconJournal();
  }
}
