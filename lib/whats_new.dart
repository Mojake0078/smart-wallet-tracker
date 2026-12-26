// شاشة «الجديد»: بتظهر مرة واحدة أول ما التطبيق يتفتح بعد تحديث، وبعد كده
// مش بتظهر تاني لحد النسخة اللي بعدها.
//
// النص مش مكتوب هنا ولا في مكان تاني: الشاشة بتقرا الإصدار الحالي من
// `appChangelog` اللي `CHANGELOG.md` هو مصدره (شوف `lib/app_info.dart`).
// يعني لو حد نسا يكتب في CHANGELOG، مفيش شاشة — مش شاشة بنص قديم.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_info.dart';
import 'app_lock.dart';

/// نتيجة قرار «هتعرض ولا لأ» — كل حالة ليها سببها، والاختبار بيمسك الأربعة.
enum WhatsNewOutcome {
  /// أول تشغيل بعد التثبيت: مفيش نسخة قديمة، فمفيش «جديد» بالنسبة له.
  firstInstall,

  /// نفس النسخة اللي شافها قبل كده.
  upToDate,

  /// نسخة أحدث، وفيه بنود تتكتب.
  newer,

  /// نسخة أقدم من اللي شافها (رجوع لإصدار قديم): مفيش جديد نعرضه.
  older,

  /// النسخة اتغيّرت بس CHANGELOG مفيهوش بنود ليها (تغييرات داخلية بس).
  noNotes,
}

class WhatsNewDecision {
  const WhatsNewDecision(this.outcome, {this.changes = const <AppChange>[]});

  final WhatsNewOutcome outcome;

  /// بنود الإصدار الحالي. فاضية في كل الحالات ما عدا [WhatsNewOutcome.newer].
  final List<AppChange> changes;

  bool get shouldShow => outcome == WhatsNewOutcome.newer && changes.isNotEmpty;
}

/// آخر نسخة اتعرّضت للمستخدم، محفوظة في `app_meta` زي إعدادات القفل.
class WhatsNewStore {
  WhatsNewStore(this.store);

  static const String seenVersionKey = 'whats_new_seen_version';

  final LockKeyValueStore store;

  /// بتقرر تعرض الشاشة ولا لأ، وبتسجّل النسخة الحالية.
  ///
  /// التسجيل بيحصل وقت القرار مش وقت الإغلاق، عن قصد: لو التطبيق اتقفل أو
  /// اتقتل والشاشة مفتوحة، مش هترجع تظهر في كل فتحة. البنود نفسها مش بتضيع
  /// — «الجديد في هذا الإصدار» في الإعدادات بيفتحها في أي وقت.
  Future<WhatsNewDecision> decide({
    required String currentVersion,
    bool hadPreviousInstall = false,
  }) async {
    final String version = currentVersion.trim();
    if (version.isEmpty) {
      return const WhatsNewDecision(WhatsNewOutcome.noNotes);
    }

    String? seen;
    try {
      seen = await store.readMeta(seenVersionKey);
    } catch (_) {
      // قاعدة مقفولة أو قديمة: منمنعش المستخدم من التطبيق عشان شاشة تعريفية.
      return const WhatsNewDecision(WhatsNewOutcome.noNotes);
    }

    if (seen == null) {
      // مفيش علامة محفوظة. حالتين مختلفتين تماماً:
      //
      // 1. تثبيت جديد: مفيش نسخة قديمة اشتغلت على الجهاز، فمفيش حاجة
      //    «اتغيّرت» — عرض سجل نسخة كاملة لحد لسه مركّبها تلخبيط.
      // 2. مستخدم قديم بيحدّث لأول نسخة فيها الخاصية دي: عنده بيانات بس
      //    مفيش علامة. منعاملهوش كتثبيت جديد، وإلا الشاشة كانت هتعدي عليه
      //    من غير ما يشوفها ولا مرة.
      final List<AppChange> changes = changelogForVersion(version);
      await _remember(version);
      if (!hadPreviousInstall) {
        return const WhatsNewDecision(WhatsNewOutcome.firstInstall);
      }
      if (changes.isEmpty) {
        return const WhatsNewDecision(WhatsNewOutcome.noNotes);
      }
      return WhatsNewDecision(WhatsNewOutcome.newer, changes: changes);
    }
    if (seen == version) {
      return const WhatsNewDecision(WhatsNewOutcome.upToDate);
    }
    if (compareVersions(version, seen) <= 0) {
      await _remember(version);
      return const WhatsNewDecision(WhatsNewOutcome.older);
    }

    final List<AppChange> changes = changelogForVersion(version);
    if (changes.isEmpty) {
      await _remember(version);
      return const WhatsNewDecision(WhatsNewOutcome.noNotes);
    }

    await _remember(version);
    return WhatsNewDecision(WhatsNewOutcome.newer, changes: changes);
  }

  Future<void> _remember(String version) async {
    try {
      await store.writeMeta(seenVersionKey, version);
    } catch (_) {
      // مش كارثة: أسوأ حاجة إن الشاشة تظهر تاني في الفتحة الجاية.
    }
  }
}

/// مقارنة أرقام نسخ `major.minor.patch`. أي جزء مش رقم بيتعامل كصفر، عشان
/// المقارنة ما ترميش على نص غريب جاي من الحزمة.
int compareVersions(String a, String b) {
  List<int> parts(String value) => value
      .split('.')
      .map((String part) => int.tryParse(part.trim()) ?? 0)
      .toList(growable: false);

  final List<int> left = parts(a);
  final List<int> right = parts(b);
  final int length = left.length > right.length ? left.length : right.length;
  for (int i = 0; i < length; i++) {
    final int x = i < left.length ? left[i] : 0;
    final int y = i < right.length ? right[i] : 0;
    if (x != y) return x > y ? 1 : -1;
  }
  return 0;
}

const List<String> _arabicMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// `2026-12-14` → `14 ديسمبر 2026`. التاريخ اللي مش بالشكل ده بيرجع زي ما هو،
/// عشان ما نخترعش تاريخ مش مكتوب.
String formatChangelogDate(String isoDate) {
  final RegExpMatch? match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$')
      .firstMatch(isoDate.trim());
  if (match == null) return isoDate;
  final int month = int.parse(match.group(2)!);
  if (month < 1 || month > 12) return isoDate;
  final int day = int.parse(match.group(3)!);
  return '$day ${_arabicMonths[month - 1]} ${match.group(1)}';
}

const List<String> _englishMonths = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// `2026-12-14` → `14 December 2026` للإنجليزي، وبنفس قواعد العربية: التاريخ
/// اللي مش بالشكل ده بيرجع زي ما هو.
String formatChangelogDateEn(String isoDate) {
  final RegExpMatch? match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$')
      .firstMatch(isoDate.trim());
  if (match == null) return isoDate;
  final int month = int.parse(match.group(2)!);
  if (month < 1 || month > 12) return isoDate;
  final int day = int.parse(match.group(3)!);
  return '$day ${_englishMonths[month - 1]} ${match.group(1)}';
}

/// التاريخ بلغة الواجهة.
String formatChangelogDateFor(String isoDate, String languageCode) =>
    isArabicLanguage(languageCode)
    ? formatChangelogDate(isoDate)
    : formatChangelogDateEn(isoDate);

/// بتفتح شاشة «الجديد» لبنود [changes]. لو مفيش بنود مش بتفتح حاجة.
Future<void> showWhatsNewSheet(
  BuildContext context, {
  required String version,
  required List<AppChange> changes,
}) {
  if (changes.isEmpty) return Future<void>.value();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) =>
        WhatsNewSheet(version: version, changes: changes),
  );
}

/// الشاشة نفسها: ورقة من تحت، التطبيق باين وراها، وتقفل بزرار أو بسحبة أو
/// بضغطة برّا. مش شاشة كاملة عن قصد — أول شاشة نافعة بتفضل تحتها.
class WhatsNewSheet extends StatelessWidget {
  const WhatsNewSheet({
    super.key,
    required this.version,
    required this.changes,
  });

  final String version;
  final List<AppChange> changes;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    // لغة الشاشة هي لغة بنود سجل التغييرات: الإصدار اللي مكتوب بلغتين بيتعرض
    // باللي الواجهة بتتكلم بيه، واللي مكتوب بلغة واحدة بيتعرض بيها في الحالتين.
    final String language = Localizations.localeOf(context).languageCode;
    final Color card = Theme.of(context).colorScheme.surfaceContainerLow;
    final Color primary = dark
        ? const Color(0xFF10B981)
        : const Color(0xFF065F46);
    final Color secondary = AppColors.secondaryText(context);
    final String date = changes.first.date;

    return Directionality(
      // الورقة كلها باتجاه لغة الواجهة: عربي من اليمين، إنجليزي من الشمال. البند
      // نفسه مايحددش الاتجاه — بند إنجليزي فيه اقتباس عربي مش بيقلب السطر كله.
      textDirection: isArabicLanguage(language)
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: Container(
        key: const Key('whats-new-sheet'),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        decoration: BoxDecoration(
          color: card,
          // مفيش زاوية حادة في أي تصميم.
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: secondary.withOpacity(0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: primary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.auto_awesome, color: primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          isArabicLanguage(language)
                              ? 'الجديد في $version'
                              : 'What\'s new in $version',
                          key: const Key('whats-new-title'),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (date.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 3),
                          Text(
                            formatChangelogDateFor(date, language),
                            style: TextStyle(fontSize: 12, color: secondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (int i = 0; i < changes.length; i++)
                      Padding(
                        // مسافة بين المجموعات، وبس: أول مجموعة بتبدأ من فوق.
                        padding: EdgeInsets.only(
                          top: i == 0 ? 0 : 14,
                          bottom: i == changes.length - 1 ? 0 : 2,
                        ),
                        child: _ChangeEntry(
                          key: Key('whats-new-group-$i'),
                          number: i + 1,
                          change: changes[i],
                          language: language,
                          primary: primary,
                          firstLineKey: i == 0 ? 'whats-new-line-0' : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: SizedBox(
                height: 46,
                child: FilledButton(
                  key: const Key('whats-new-dismiss'),
                  style: FilledButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    isArabicLanguage(language) ? 'تمام' : 'Done',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChangeEntry extends StatelessWidget {
  const _ChangeEntry({
    super.key,
    required this.number,
    required this.change,
    required this.language,
    required this.primary,
    this.firstLineKey,
  });

  /// رقم القسم في الورقة: ١، ٢، ٣… عشان العين تتابع الأقسام بالترتيب.
  final int number;
  final AppChange change;

  /// لغة الواجهة: هي اللي بتختار بلوك الملف اللي بيتعرض.
  final String language;
  final Color primary;
  final String? firstLineKey;

  @override
  Widget build(BuildContext context) {
    final String title = change.titleFor(language);
    final List<String> lines = change.linesFor(language);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // قسم مرقّم: العنوان جنب رقمه، فالعين تلاقي الموضوع قبل ما تقرا
        // البنود وتعرف هو رقم كام في الترتيب.
        if (title.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: <Widget>[
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primary.withOpacity(0.18),
                  ),
                  child: Text(
                    isArabicLanguage(language)
                        ? _arabicDigits(number)
                        : '$number',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    key: const Key('whats-new-heading'),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        // كل بند بيتكتب باتجاه لغة الورقة: العربي من اليمين والإنجليزي من
        // الشمال، وإلا النقطة والقفلة بيتقلبوا.
        for (int i = 0; i < lines.length; i++)
          Directionality(
            textDirection: isArabicLanguage(language)
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: 8,
                right: title.isEmpty ? 0 : 33,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(Icons.check_circle, size: 16, color: primary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      lines[i],
                      key: firstLineKey != null && i == 0
                          ? Key(firstLineKey!)
                          : null,
                      style: const TextStyle(fontSize: 13, height: 1.55),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// أرقام عربي للعرض: ١ ٢ ٣ ٤ بدل 1 2 3 4 وسط نص عربي.
String _arabicDigits(int n) {
  const List<String> digits = <String>[
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];
  return '$n'.split('').map((String d) => digits[int.parse(d)]).join();
}
