/// حصة التسجيل الصوتي الشهرية.
///
/// الحصة بتتحسب على الجهاز من غير سيرفر ومن غير حساب: عدّاد في `app_meta`
/// مع شهره. أول ما الشهر يتغيّر العدّاد بيرجع صفر لوحده، فمفيش مهمة دورية
/// ومفيش اتصال بالشبكة عشان تصفّر.
library;

/// تخزين مفتاح/قيمة. التطبيق عنده واحد في القاعدة (`app_meta`)، والاختبار
/// عنده واحد في الذاكرة.
abstract class MetaStore {
  Future<String?> readMeta(String key);
  Future<void> writeMeta(String key, String value);
}

/// الحصة الشهرية الافتراضية: ٦٠ تسجيل في الشهر.
///
/// الرقم ده حصة محلية على الجهاز، مش حصة خدمة مدفوعة: مفيش سيرفر بيعدّ
/// ومفيش فلوس بتتحرك، والرقم موجود عشان الاستخدام اليومي يفضل معقول.
const int kMonthlyVoiceQuota = 60;

/// مفتاح العدّاد في `app_meta`.
const String kVoiceQuotaKey = 'ora_ingest_b.voice_quota';

/// حالة الحصة في شهر واحد.
class VoiceQuota {
  const VoiceQuota({
    required this.month,
    required this.used,
    required this.limit,
  });

  /// `2026-12`: الشهر اللي العدّاد بيتكلم عنه.
  final String month;
  final int used;
  final int limit;

  int get remaining {
    final int left = limit - used;
    return left < 0 ? 0 : left;
  }

  bool get exhausted => remaining <= 0;

  /// الجملة اللي بتتعرض للمستخدم، بأرقام لاتينية.
  String get arabicSummary =>
      'فاضل $remaining من $limit تسجيل صوتي في الشهر ده';

  @override
  String toString() => 'VoiceQuota($month, $used/$limit)';
}

/// الشهر بتوقيت الجهاز، بصيغة `yyyy-MM`.
String voiceQuotaMonth(DateTime now) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${now.year}-${two(now.month)}';
}

/// قراءة الحصة وخصم تسجيل منها.
class VoiceQuotaStore {
  const VoiceQuotaStore({this.monthlyLimit = kMonthlyVoiceQuota});

  final int monthlyLimit;

  Future<VoiceQuota> read(MetaStore store, {DateTime? now}) async {
    final DateTime moment = now ?? DateTime.now();
    final String month = voiceQuotaMonth(moment);
    final String? stored = await store.readMeta(kVoiceQuotaKey);
    final _StoredQuota? parsed = _StoredQuota.decode(stored);
    if (parsed == null || parsed.month != month) {
      return VoiceQuota(month: month, used: 0, limit: monthlyLimit);
    }
    return VoiceQuota(
      month: month,
      used: parsed.used,
      limit: monthlyLimit,
    );
  }

  /// بتخصم تسجيل واحد. لو الحصة خلصت بترجع الحالة زي ما هي من غير ما تزيد
  /// العدّاد، فالواجهة تقدر تقول للمستخدم إن الحصة خلصت.
  Future<VoiceQuota> consume(MetaStore store, {DateTime? now}) async {
    final VoiceQuota current = await read(store, now: now);
    if (current.exhausted) return current;
    final VoiceQuota next = VoiceQuota(
      month: current.month,
      used: current.used + 1,
      limit: monthlyLimit,
    );
    await store.writeMeta(
        kVoiceQuotaKey, _StoredQuota(month: next.month, used: next.used).encode());
    return next;
  }
}

/// الشكل اللي بيتخزن: JSON صغير، عشان العدّاد يتقرا حتى لو الشكل اتغيّر.
class _StoredQuota {
  const _StoredQuota({required this.month, required this.used});

  final String month;
  final int used;

  String encode() => '{"month":"$month","used":$used}';

  static _StoredQuota? decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final RegExpMatch? match =
        RegExp(r'"month"\s*:\s*"([^"]*)"').firstMatch(raw);
    final RegExpMatch? usedMatch =
        RegExp(r'"used"\s*:\s*(\d+)').firstMatch(raw);
    if (match == null || usedMatch == null) return null;
    return _StoredQuota(
      month: match.group(1)!,
      used: int.parse(usedMatch.group(1)!),
    );
  }
}
