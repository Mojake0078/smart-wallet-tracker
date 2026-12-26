// نسخة التطبيق: الثوابت تحت هي اللي `test/app_info_test.dart` بيقارنها
// بـ`pubspec.yaml` وبـ`CHANGELOG.md`، فمستحيل تفضل قديمة من غير ما الاختبار
// يمسكها.
//
// النسخة هي الاسم الوحيد: `1.7.0`، ومفيش رقم بناء في الاسم. أندرويد لسه
// محتاج versionCode رقم صحيح، فبيتحسب في `android/app/build.gradle` من نفس
// الاسم (major×1000000 + minor×1000 + patch)، ومش مكتوب في أي مكان تاني.
//
// لكن اللي التطبيق بيعرضه مش الثابت: `loadAppVersion()` بتقرا النسخة من
// الحزمة نفسها (`PackageInfo`)، يعني من نفس `versionName` اللي في المانيفست.
// الثابت هو التوقّع، والحزمة هي الحقيقة، والفرق بينهم اختبار بيفشل.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AppChange {
  const AppChange({
    required this.version,
    required this.date,
    required this.lines,
    this.title = '',
    this.linesEn = const <String>[],
    this.titleEn = '',
  });

  final String version;
  final String date;

  /// بنود الإصدار بالعربي.
  final List<String> lines;

  /// عنوان قصير للمجموعة، من `### عنوان` في CHANGELOG. فاضي يعني بنود
  /// مسطّحة زي ما كانت قبل ما العناوين تبقى موجودة.
  final String title;

  /// نفس البنود بالإنجليزي. فاضية يعني الإصدار ده مالوش نص إنجليزي لسه.
  final List<String> linesEn;

  /// عنوان المجموعة بالإنجليزي، من البلوك الإنجليزي في الملف.
  final String titleEn;

  bool get hasArabic => lines.isNotEmpty;

  bool get hasEnglish => linesEn.isNotEmpty;

  /// البنود بلغة الواجهة [languageCode]، وباللغة التانية لو الإصدار مالوش
  /// بنود فيها — إصدار قديم اتكتب بلغة واحدة مايختفيش من الشاشة عشان كده.
  List<String> linesFor(String languageCode) {
    if (isArabicLanguage(languageCode)) {
      return hasArabic ? lines : linesEn;
    }
    return hasEnglish ? linesEn : lines;
  }

  /// عنوان المجموعة بلغة الواجهة، بنفس قاعدة البنود.
  String titleFor(String languageCode) {
    if (isArabicLanguage(languageCode)) {
      return hasArabic ? title : titleEn;
    }
    return hasEnglish ? titleEn : title;
  }
}

/// `ar` و`ar-EG` و`AR` كلهم عربي.
bool isArabicLanguage(String languageCode) =>
    languageCode.trim().toLowerCase().startsWith('ar');

/// نفس `version:` في pubspec.yaml بالحرف.

const String kAppVersion = '2.1.1';

/// النسخة اللي التطبيق بيعرضها فعلاً.
class AppVersion {
  const AppVersion(this.version, this.build);

  final String version;
  final String build;

  /// زي ما شاشة «الإصدار» بتكتبها: `1.7.0`. الرقم لوحده، من غير أقواس —
  /// رقم البناء مش جزء من الاسم اللي بيتعرض.
  String get label => version;

  /// زي ما سجل الأعطال بيكتبها: `1.7.0+1007000`. السجل بيشيل رقم البناء معاه
  /// عشان لو نسخة اتبعتت يبقى معروف أي بناء بالظبط، حتى وهو مش في الاسم.
  String get packed => build.isEmpty ? version : '$version+$build';
}

AppVersion? _loadedVersion;

/// النسخة المقروءة من الحزمة، أو التوقّع لو الحزمة مش موجودة (اختبار وحدة).
AppVersion get appVersion =>
    _loadedVersion ?? const AppVersion(kAppVersion, '');

/// بتقرا النسخة من بيانات الحزمة: نفس الرقم اللي في المانيفست، مش ثابت في
/// الكود. لو المنصة مش موجودة (اختبارات بدون plugin) بنسيب التوقّع.
Future<AppVersion> loadAppVersion() async {
  try {
    final PackageInfo info = await PackageInfo.fromPlatform();
    if (info.version.isNotEmpty) {
      _loadedVersion = AppVersion(info.version, info.buildNumber);
    }
  } catch (_) {
    // منصة مش موجودة: التوقّع اللي في الثوابت هو اللي بيتعرض.
  }
  return appVersion;
}

@visibleForTesting
void resetAppVersionForTesting() => _loadedVersion = null;

@visibleForTesting
void setAppVersionForTesting(AppVersion version) => _loadedVersion = version;

/// سجل التغييرات زي ما هو في `CHANGELOG.md` — الملف هو المصدر الوحيد.
///
/// قبل كده كان في نسخة مكتوبة بإيد هنا جنب الملف، والاختبار كان بيقارن رقم
/// النسخة بس، فالنص نفسه كان ممكن يختلف بين الاتنين من غير ما حد يمسكها.
/// دلوقتي الملف نفسه هو اللي بيتقرا وقت الفتح، فسجل التغييرات وشاشة «الجديد»
/// والملف اللي في الريبو حاجة واحدة.
List<AppChange> _changelog = const <AppChange>[];

/// سجل التغييرات المقروء من الملف، الأحدث الأول.
List<AppChange> get appChangelog => _changelog;

/// كل سطور الإصدار [version]، ولو الإصدار متقسّم على أكتر من عنوان في الملف
/// (زي 1.6.0 اللي اتنشر على أكتر من بناء) بتتجمع في قايمة واحدة.
List<AppChange> changelogForVersion(String version) => <AppChange>[
  for (final AppChange change in _changelog)
    if (change.version == version) change,
];

/// بتقرا `CHANGELOG.md` من أصول التطبيق. لو القراءة فشلت القايمة بتفضل
/// فاضية، وشاشة «الجديد» مش بتظهر على قايمة فاضية — أسلم من إن الشاشة تعرض
/// نص من مكان تاني ويختلف عن الملف.
Future<void> loadAppChangelog() async {
  try {
    final String text = await rootBundle.loadString(changelogAsset);
    _changelog = parseChangelog(text);
  } catch (_) {
    _changelog = const <AppChange>[];
  }
}

/// مسار الملف جوه أصول التطبيق. مكتوب مرة واحدة هنا وفي pubspec.yaml.
const String changelogAsset = 'CHANGELOG.md';

@visibleForTesting
void setAppChangelogForTesting(List<AppChange> changes) => _changelog = changes;

/// أي عنوان مجموعة فيه حروف عربي بيتعرض؛ العنوان الإنجليزي مش للمستخدم.
final RegExp _arabicHeading = RegExp(r'[\u0600-\u06FF]');

/// الأقسام اللي الملف نفسه بيقول إنها مش للمستخدم.
///
/// `**internal**` هي العلامة الحالية على البند، لكن الإصدارات القديمة
/// (1.1.0 و1.2.0 و1.3.0) ما كانش فيها العلامة دي: التصنيف كان عنوان إنجليزي
/// — `### Internal — does not move the number` — و`### Known limit` جنبه في
/// 1.2.0. من غير ما نقرا العنوان ده، بنوده بتقع في المجموعة اللي قبله
/// وتتعرض كأنها تغييرات للمستخدم.
bool _hiddenSection(String heading) {
  final String lower = heading.toLowerCase();
  return lower.contains('internal') ||
      lower.contains('known limit') ||
      lower.contains('داخلي') ||
      lower.contains('حد معروف');
}

/// بيقرا `CHANGELOG.md`: كل `## [x.y.z] - yyyy-mm-dd` بيفتح إصدار، وكل سطر
/// تحته بيبدأ بـ`- ` بيبقى بند فيه. و`### عنوان` جوه الإصدار بيفتح مجموعة
/// بعنوانها، فالإصدار الواحد يطلع مجموعات صغيرة بدل قايمة طويلة: الشاشة
/// بتعرض العنوان القصير، وتحته بنوده.
///
/// وكل إصدار مكتوب بلغتين: بلوك عربي بيفتح بـ`<!-- lang:ar -->` وبلوك إنجليزي
/// بيفتح بـ`<!-- lang:en -->`، والبنود بتتجمّع لكل لغة لوحدها وبعدين بتتقابل
/// بالترتيب (القسم الأول عربي = القسم الأول إنجليزي)، فالملف هو اللي بيقول
/// اللغة مش الشكل الحرفي للنص. الإصدار اللي مكتوب بلغة واحدة بس بيتقري عادي،
/// والشاشة بتعرض اللغة التانية منه بالاحتياطي (`AppChange.linesFor`).
///
/// السطور المعلّمة `**internal**` مش للمستخدم، فبتتخطّى — نفس اللي الملف نفسه
/// بيقوله في أوله. ونفس الحكم على أي `###` عنوانه بيقول إنه داخلي (أو حد
/// معروف) في الإصدارات القديمة اللي اتكتبت قبل العلامة. وإصدار كل بنوده
/// internal مش بيطلع إصدار خالص، فمش بياخد شاشة «الجديد».
List<AppChange> parseChangelog(String markdown) {
  final RegExp heading = RegExp(
    r'^##\s*\[([0-9]+\.[0-9]+\.[0-9]+)\]\s*-\s*(\d{4}-\d{2}-\d{2})',
  );
  final RegExp subheading = RegExp(r'^###\s+(.*)$');
  final List<_Section> sections = <_Section>[];
  String? version;
  String? date;
  String language = 'ar';
  // إحنا جوه قسم مش للمستخدم: بنوده بتتقرا ومابتتضافش.
  bool hidden = false;
  _Section? open;

  // بيقفل القسم اللي بيتجمّع، وبيسيب الإصدار والتاريخ واللغة مكانهم.
  void close() {
    final _Section? section = open;
    if (section != null && section.lines.isNotEmpty) {
      section.title = section.title.trim();
      sections.add(section);
    }
    open = null;
  }

  for (final String raw in const LineSplitter().convert(markdown)) {
    final String line = raw.trimRight();
    final RegExpMatch? match = heading.firstMatch(line);
    if (match != null) {
      close();
      version = match.group(1);
      date = match.group(2);
      // الإصدار بيفتح بالعربي زي ما كان الملف قبل اللغتين؛ البلوك الإنجليزي
      // بيعلن نفسه بعلامة.
      language = 'ar';
      hidden = false;
      continue;
    }
    if (version == null) continue;
    final RegExpMatch? marker = _languageMarker.firstMatch(line.trim());
    if (marker != null) {
      close();
      language = marker.group(1)!.toLowerCase();
      hidden = false;
      continue;
    }
    final RegExpMatch? sub = subheading.firstMatch(line);
    if (sub != null) {
      final String headingText = sub.group(1)!.trim();
      if (headingText.isEmpty) continue;
      if (_hiddenSection(headingText)) {
        // قسم داخلي أو حد معروف: بنقفل اللي قبله عشان بنوده ماتدخلش فيه.
        close();
        hidden = true;
        continue;
      }
      // العنوان اللي بلغة البلوك اللي إحنا فيه بيفتح قسم جديد. العنوان بلغة
      // تانية (تصنيف زي `### Minor — ...`) بيتخطى زي ما كان.
      final bool arabic = _arabicHeading.hasMatch(headingText);
      if ((language == 'ar') != arabic) continue;
      close();
      open = _Section(version, date ?? '', language)..title = headingText;
      continue;
    }
    if (!line.startsWith('- ')) continue;
    final String bullet = line.substring(2).trim();
    if (bullet.isEmpty) continue;
    if (hidden) continue;
    if (bullet.contains('**internal**')) continue;
    open ??= _Section(version, date ?? '', language);
    open!.lines.add(bullet);
  }
  close();
  return _mergeLanguages(sections);
}

/// قسم واحد في الملف قبل ما اللغتين يتقابلوا.
class _Section {
  _Section(this.version, this.date, this.language);

  final String version;
  final String date;
  final String language;
  String title = '';
  final List<String> lines = <String>[];
}

/// علامة اللغة اللي بتفتح بلوك في CHANGELOG: `<!-- lang:ar -->`.
final RegExp _languageMarker = RegExp(r'^<!--\s*lang:([a-zA-Z-]+)\s*-->$');

/// بيجمّع أقسام كل إصدار في `AppChange` واحد لكل قسم، بلغتين: القسم رقم ن
/// في العربي بيقابل القسم رقم ن في الإنجليزي، وهو نفس الترتيب اللي الملف
/// مكتوب بيه. القسم اللي مالوش مقابل بيفضل بلغة واحدة، والشاشة بتعرضه في
/// الحالتين عن طريق الاحتياطي.
List<AppChange> _mergeLanguages(List<_Section> sections) {
  final List<String> order = <String>[];
  final Map<String, List<_Section>> byVersion = <String, List<_Section>>{};
  for (final _Section section in sections) {
    final List<_Section>? known = byVersion[section.version];
    if (known == null) {
      order.add(section.version);
      byVersion[section.version] = <_Section>[section];
    } else {
      known.add(section);
    }
  }

  final List<AppChange> changes = <AppChange>[];
  for (final String version in order) {
    final List<_Section> all = byVersion[version]!;
    final List<_Section> arabic = all
        .where((_Section s) => isArabicLanguage(s.language))
        .toList();
    final List<_Section> english = all
        .where((_Section s) => !isArabicLanguage(s.language))
        .toList();
    final int count = arabic.length > english.length
        ? arabic.length
        : english.length;
    for (int i = 0; i < count; i++) {
      final _Section? ar = i < arabic.length ? arabic[i] : null;
      final _Section? en = i < english.length ? english[i] : null;
      final _Section base = ar ?? en!;
      changes.add(
        AppChange(
          version: version,
          date: base.date,
          title: ar?.title ?? '',
          lines: List<String>.unmodifiable(ar?.lines ?? const <String>[]),
          titleEn: en?.title ?? '',
          linesEn: List<String>.unmodifiable(en?.lines ?? const <String>[]),
        ),
      );
    }
  }
  return changes;
}
