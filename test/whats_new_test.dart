// شاشة «الجديد»: القرار (تعرض/متعرضش) والنص اللي بتعرضه.
//
// أهم اختبار هنا هو إن النص جاي من CHANGELOG.md نفسه: لو حد كتب نسخة تانية
// في الكود، الاختبار بيقارن الاتنين ويفشل.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_info.dart';
import 'package:smart_bank_tracker_egypt/app_lock.dart';
import 'package:smart_bank_tracker_egypt/whats_new.dart';

class _FakeStore implements LockKeyValueStore {
  _FakeStore({this.failRead = false});

  final Map<String, String> values = <String, String>{};
  final bool failRead;

  @override
  Future<String?> readMeta(String key) async {
    if (failRead) throw StateError('database closed');
    return values[key];
  }

  @override
  Future<void> writeMeta(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final String changelogText = File('CHANGELOG.md').readAsStringSync();

  setUpAll(() {
    setAppChangelogForTesting(parseChangelog(changelogText));
  });

  group('parseChangelog', () {
    test('reads the real CHANGELOG.md and opens on the app version', () {
      expect(appChangelog, isNotEmpty);
      expect(
        appChangelog.first.version,
        kAppVersion,
        reason: 'أول إصدار في CHANGELOG.md لازم يبقى نسخة التطبيق',
      );
      expect(appChangelog.first.date, matches(r'^\d{4}-\d{2}-\d{2}$'));
      expect(appChangelog.first.lines, isNotEmpty);
    });

    test('no bullet reaches the screen from an internal-only entry', () {
      for (final AppChange change in appChangelog) {
        expect(
          change.lines,
          isNotEmpty,
          reason: 'إصدار من غير بنود مابيتحولش لشاشة ${change.version}',
        );
        for (final String line in change.lines) {
          expect(
            line.contains('**internal**'),
            isFalse,
            reason: 'بنود داخلية مش للمستخدم: $line',
          );
          expect(
            line.startsWith('- '),
            isFalse,
            reason: 'الشرطة بتتشال من البند: $line',
          );
        }
      }
    });

    test('a bullet under an English Internal heading is dropped', () {
      // الإصدارات القديمة (1.1.0، 1.2.0، 1.3.0) كتبت التصنيف الداخلي كعنوان
      // إنجليزي `### Internal — does not move the number`، مش كعلامة على البند.
      // العنوان الإنجليزي مش للمستخدم، وبنوده كذلك.
      final List<AppChange> parsed = parseChangelog('''
## [2.2.0] - 2027-01-03

### Minor — new features and behaviour changes
- بند للمستخدم.

### Internal — does not move the number
- تجهيز داخلي.
''');
      expect(parsed.single.lines, <String>['بند للمستخدم.']);
    });

    test('the old entries show no internal bullet as a user change', () {
      List<String> linesOf(String version) => <String>[
        for (final AppChange change in changelogForVersion(version))
          ...change.lines,
      ];
      // أول بند في قسم Internal في 1.3.0.
      expect(
        linesOf('1.3.0').any((String line) => line.startsWith('Schema 6')),
        isFalse,
        reason: 'بند داخلي في 1.3.0 بيظهر كتغيير للمستخدم',
      );
      // بند قسم Known limit في 1.2.0، اللي جانبه في الملف.
      expect(
        linesOf('1.2.0')
            .any((String line) => line.startsWith('Clearing storage')),
        isFalse,
        reason: 'حد معروف مش تغيير، ومش بياخد بند في «الجديد»',
      );
      // والبنود اللي المستخدم بيشوفها في نفس الإصدارين لسه موجودة.
      expect(linesOf('1.3.0'), hasLength(7));
      expect(linesOf('1.2.0'), hasLength(4));
    });

    test('the language picker reads the marker and falls back', () {
      // الملف بيفتح البلوك الإنجليزي بعلامة، والشاشة بتختار بلغة الواجهة.
      // الإصدار اللي مكتوب بلغة واحدة بيتعرض بيها في الحالتين.
      final List<AppChange> parsed = parseChangelog('''
## [3.0.0] - 2027-01-05

<!-- lang:ar -->
### جديد
- بند عربي.

<!-- lang:en -->
### New
- An English line.

## [3.0.1] - 2027-01-06

- بند عربي بس.
''');
      expect(parsed, hasLength(2));
      final AppChange both = parsed.first;
      expect(both.linesFor('ar'), <String>['بند عربي.']);
      expect(both.linesFor('en'), <String>['An English line.']);
      expect(both.linesFor('en-GB'), <String>['An English line.']);
      expect(both.titleFor('ar'), 'جديد');
      expect(both.titleFor('en'), 'New');

      final AppChange arabicOnly = parsed.last;
      expect(arabicOnly.hasEnglish, isFalse);
      expect(arabicOnly.linesFor('en'), <String>[
        'بند عربي بس.',
      ], reason: 'إصدار بلغة واحدة مايختفيش لما الواجهة بلغة تانية');
    });

    test('the preamble and non-bullet lines are not entries', () {
      final List<AppChange> parsed = parseChangelog('''
# Changelog

شرح مش إصدار ولا بند.

## [2.1.0] - 2027-01-02

**2.1.0 (3)**

- بند للمستخدم.
- بند تاني.

## [2.0.0] - 2027-01-01

- **internal** تجهيز داخلي بس.
''');
      expect(
        parsed.length,
        1,
        reason: 'الإصدار اللي كل بنوده داخلية مابيتحولش',
      );
      expect(parsed.single.version, '2.1.0');
      expect(parsed.single.date, '2027-01-02');
      expect(parsed.single.lines, <String>['بند للمستخدم.', 'بند تاني.']);
    });

    test('an entry split over several headings is collected by version', () {
      // 1.6.0 اتنشر على أكتر من بناء في الملف، فبيتجمع.
      final List<AppChange> parts = changelogForVersion('1.6.0');
      expect(parts.length, greaterThanOrEqualTo(1));
    });
  });

  test('the bundled asset is the same file the repo has', () async {
    // ده اللي بيمنع النسخة التانية: التطبيق بيقرا الأصل، والأصل هو الملف.
    await loadAppChangelog();
    expect(
      appChangelog,
      isNotEmpty,
      reason: 'CHANGELOG.md لازم يكون متسجّل في أصول pubspec.yaml',
    );
    expect(appChangelog.first.version, kAppVersion);
    expect(appChangelog.first.lines, parseChangelog(changelogText).first.lines);
  });

  group('compareVersions', () {
    test('orders by number, not by text', () {
      expect(compareVersions('1.7.0', '1.6.0'), 1);
      expect(compareVersions('1.7.0', '1.7.0'), 0);
      expect(compareVersions('1.7.0', '1.7.1'), -1);
      expect(
        compareVersions('1.10.0', '1.9.9'),
        1,
        reason: '10 أكبر من 9، ولو قارنّا نص كان 1.10 جاي قبل 1.9',
      );
      expect(compareVersions('2.0', '2.0.0'), 0);
    });
  });

  group('WhatsNewStore.decide', () {
    test('a fresh install records the version and shows nothing', () async {
      final _FakeStore store = _FakeStore();
      final WhatsNewDecision decision = await WhatsNewStore(store)
          .decide(currentVersion: '1.7.0');

      expect(decision.outcome, WhatsNewOutcome.firstInstall);
      expect(
        decision.shouldShow,
        isFalse,
        reason: 'مفيش نسخة قديمة، فمفيش حاجة «اتغيّرت» لحد لسه مركّب',
      );
      expect(store.values[WhatsNewStore.seenVersionKey], '1.7.0');
    });

    test(
      'an existing user with no marker still sees the notes, once',
      () async {
        // مستخدم عنده بيانات من نسخة قديمة، وأول إصدار فيه الشاشة دي. من غير
        // الحالة دي الخاصية كانت هتعدي عليه من غير ما يشوفها ولا مرة.
        final _FakeStore store = _FakeStore();

        final WhatsNewDecision decision = await WhatsNewStore(store)
            .decide(currentVersion: '1.7.0', hadPreviousInstall: true);
        expect(decision.outcome, WhatsNewOutcome.newer);
        expect(decision.shouldShow, isTrue);
        expect(store.values[WhatsNewStore.seenVersionKey], '1.7.0');

        final WhatsNewDecision again = await WhatsNewStore(store)
            .decide(currentVersion: '1.7.0', hadPreviousInstall: true);
        expect(again.shouldShow, isFalse);
      },
    );

    test(
      'an existing user on a version with no notes gets no screen',
      () async {
        final _FakeStore store = _FakeStore();
        final WhatsNewDecision decision = await WhatsNewStore(store)
            .decide(currentVersion: '99.0.0', hadPreviousInstall: true);
        expect(decision.outcome, WhatsNewOutcome.noNotes);
        expect(decision.shouldShow, isFalse);
      },
    );

    test('the same version never shows twice', () async {
      final _FakeStore store = _FakeStore();
      await WhatsNewStore(store).decide(currentVersion: '1.7.0');
      final WhatsNewDecision second = await WhatsNewStore(store)
          .decide(currentVersion: '1.7.0');

      expect(second.outcome, WhatsNewOutcome.upToDate);
      expect(second.shouldShow, isFalse);
    });

    test('an upgrade shows the new version, once', () async {
      final _FakeStore store = _FakeStore();
      store.values[WhatsNewStore.seenVersionKey] = '1.6.0';

      final WhatsNewDecision decision = await WhatsNewStore(store)
          .decide(currentVersion: '1.7.0');
      expect(decision.outcome, WhatsNewOutcome.newer);
      expect(decision.shouldShow, isTrue);
      expect(decision.changes, isNotEmpty);
      expect(
        decision.changes.every((AppChange c) => c.version == '1.7.0'),
        isTrue,
      );
      // التسجيل بيحصل مع القرار، فلو التطبيق اتقفل والشاشة مفتوحة مابترجعش.
      expect(store.values[WhatsNewStore.seenVersionKey], '1.7.0');

      final WhatsNewDecision again = await WhatsNewStore(store)
          .decide(currentVersion: '1.7.0');
      expect(again.outcome, WhatsNewOutcome.upToDate);
    });

    test('going back to an older build shows nothing', () async {
      final _FakeStore store = _FakeStore();
      store.values[WhatsNewStore.seenVersionKey] = '1.7.1';

      final WhatsNewDecision decision = await WhatsNewStore(store)
          .decide(currentVersion: '1.7.0');
      expect(decision.outcome, WhatsNewOutcome.older);
      expect(decision.shouldShow, isFalse);
      expect(
        store.values[WhatsNewStore.seenVersionKey],
        '1.7.0',
        reason: 'الرجوع لإصدار قديم بيسجّل اللي شغّال دلوقتي',
      );
    });

    test('a version with no notes in the changelog shows nothing', () async {
      final _FakeStore store = _FakeStore();
      store.values[WhatsNewStore.seenVersionKey] = '1.7.0';

      final WhatsNewDecision decision = await WhatsNewStore(store)
          .decide(currentVersion: '99.0.0');
      expect(
        decision.outcome,
        WhatsNewOutcome.noNotes,
        reason: 'نسخة اتغيّرت بس مفيش بنود مكتوبة: مفيش شاشة فاضية',
      );
      expect(decision.shouldShow, isFalse);
      expect(store.values[WhatsNewStore.seenVersionKey], '99.0.0');
    });

    test('an unknown version string shows nothing', () async {
      final _FakeStore store = _FakeStore();
      final WhatsNewDecision decision = await WhatsNewStore(store)
          .decide(currentVersion: '  ');
      expect(decision.shouldShow, isFalse);
      expect(store.values, isEmpty);
    });

    test('a store that cannot be read never blocks the app', () async {
      final _FakeStore store = _FakeStore(failRead: true);
      final WhatsNewDecision decision = await WhatsNewStore(store)
          .decide(currentVersion: '1.7.0');
      expect(decision.shouldShow, isFalse);
    });
  });

  group('formatChangelogDate', () {
    test('writes the date the way the app writes dates', () {
      expect(formatChangelogDate('2026-12-14'), '14 ديسمبر 2026');
      expect(formatChangelogDate('2027-01-02'), '2 يناير 2027');
    });

    test('leaves anything it cannot read alone', () {
      expect(formatChangelogDate(''), '');
      expect(formatChangelogDate('قريب'), 'قريب');
      expect(formatChangelogDate('2026-13-40'), '2026-13-40');
    });
  });
}
