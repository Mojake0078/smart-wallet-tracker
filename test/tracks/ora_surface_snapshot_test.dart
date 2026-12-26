// ودجت الشاشة الرئيسية: الأرقام اللي بتتعرض.
//
// اللي بيتحاسب هنا: الرقم اللي الودجت بيشوفه هو نفس رقم التطبيق ومنسّق بنفس
// الفورمات، والشهر اللي مفيهوش حركات بيطلع سبب مكتوب مش أصفار، وكل نص
// بيوصل للشاشة عربي بأرقام لاتينية.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_snapshot.dart';
import 'package:smart_bank_tracker_egypt/spending.dart';

final RegExp _arabicIndicDigits = RegExp('[٠-٩۰-۹]');

void main() {
  const List<SurfaceAccount> accounts = <SurfaceAccount>[
    SurfaceAccount(id: 1, label: 'CIB · بطاقة ائتمان · 6520'),
  ];

  group('الشهر اللي فيه أرقام', () {
    test('المصروف والدخل والصافي بيطلعوا منسقين بنفس الفورمات', () {
      final SurfaceSnapshot snapshot = SurfaceSnapshot.fromTotals(
        month: DateTime(2026, 12, 17, 15, 40),
        totals: const PeriodTotals(income: 500, expenseGross: 120, refund: 20),
        accounts: accounts,
        publishedAt: DateTime(2026, 12, 17, 15, 40),
      );

      expect(snapshot.hasNumbers, isTrue);
      expect(snapshot.reason, isNull);
      expect(snapshot.expenseText, formatMoney(120));
      expect(snapshot.incomeText, formatMoney(500));
      expect(snapshot.netText, formatMoney(400));
      expect(snapshot.monthLabel, 'ديسمبر 2026');
      expect(snapshot.updatedText, 'آخر تحديث 3:40 م');
      expect(snapshot.accounts.single.label, 'CIB · بطاقة ائتمان · 6520');
    });

    test('الأرقام اللي بتوصل للودجت لاتينية ومن غير فواصل عربية', () {
      final SurfaceSnapshot snapshot = SurfaceSnapshot.fromTotals(
        month: DateTime(2026, 12, 1),
        totals: const PeriodTotals(
          income: 12500.5,
          expenseGross: 3400,
          refund: 0,
        ),
        accounts: accounts,
        publishedAt: DateTime(2026, 12, 1, 9, 5),
      );
      for (final String text in <String>[
        snapshot.expenseText,
        snapshot.incomeText,
        snapshot.netText,
        snapshot.monthLabel,
        snapshot.updatedText,
      ]) {
        expect(_arabicIndicDigits.hasMatch(text), isFalse, reason: text);
      }
      expect(snapshot.expenseText, '3,400.00 ج.م');
    });
  });

  group('الشهر اللي مفيهوش أرقام', () {
    test('بيطلع سبب مكتوب بدل أصفار', () {
      final SurfaceSnapshot snapshot = SurfaceSnapshot.fromTotals(
        month: DateTime(2026, 11, 3),
        totals: const PeriodTotals.empty(),
        accounts: accounts,
        publishedAt: DateTime(2026, 11, 3, 23, 10),
      );

      expect(snapshot.hasNumbers, isFalse);
      expect(snapshot.expenseText, isEmpty);
      expect(snapshot.incomeText, isEmpty);
      expect(snapshot.netText, isEmpty);
      expect(snapshot.reason, contains('نوفمبر 2026'));
      expect(snapshot.reason, contains('لسه مفيش حركات'));
      expect(snapshot.updatedText, 'آخر تحديث 11:10 م');
    });

    test('السبب مابيقولش أرقام ولا كلام إنجليزي', () {
      final SurfaceSnapshot snapshot = SurfaceSnapshot.fromTotals(
        month: DateTime(2026, 11, 3),
        totals: const PeriodTotals.empty(),
        accounts: const <SurfaceAccount>[],
        publishedAt: DateTime(2026, 11, 3),
      );
      expect(snapshot.reason, isNotNull);
      expect(_arabicIndicDigits.hasMatch(snapshot.reason!), isFalse);
      expect(RegExp('[A-Za-z]').hasMatch(snapshot.reason!), isFalse);
    });
  });

  group('الملف اللي الودجت بيقراه', () {
    test('بيرجع زي ما اتكتب بالظبط', () {
      final SurfaceSnapshot snapshot = SurfaceSnapshot.fromTotals(
        month: DateTime(2026, 12, 17),
        totals: const PeriodTotals(income: 0, expenseGross: 75.25, refund: 0),
        accounts: accounts,
        publishedAt: DateTime(2026, 12, 17, 12, 0),
      );
      final SurfaceSnapshot? back = SurfaceSnapshot.fromJsonString(
        snapshot.encode(),
      );
      expect(back, isNotNull);
      expect(back!.expenseText, snapshot.expenseText);
      expect(back.netText, snapshot.netText);
      expect(back.monthLabel, snapshot.monthLabel);
      expect(back.hasNumbers, isTrue);
      expect(back.accounts.single.id, 1);
      expect(back.publishedAt, snapshot.publishedAt);
    });

    test('ملف مقصوص بيرجع null بدل ما يكسر الودجت', () {
      expect(SurfaceSnapshot.fromJsonString('{"month":'), isNull);
      expect(SurfaceSnapshot.fromJsonString('[]'), isNull);
      expect(SurfaceSnapshot.fromJsonString('{"month":"ديسمبر 2026"}'), isNull);
    });
  });

  group('صيغة الساعة', () {
    test('بص و م صح على الحدود', () {
      expect(formatClockArabic(DateTime(2026, 12, 17, 15, 40)), '3:40 م');
      expect(formatClockArabic(DateTime(2026, 12, 17, 0, 5)), '12:05 ص');
      expect(formatClockArabic(DateTime(2026, 12, 17, 12, 0)), '12:00 م');
      expect(formatClockArabic(DateTime(2026, 12, 17, 11, 59)), '11:59 ص');
    });
  });
}
