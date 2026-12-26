// القائمة الكاملة من سجل البنك المركزي: 37 بنك، بحث عربي/إنجليزي/كود،
// ولوجو لكل واحد أو بديل مقصود — مفيش مربع فاضي.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';
import 'package:smart_bank_tracker_egypt/bank_logo.dart';
import 'package:smart_bank_tracker_egypt/bank_picker.dart';

import 'shot_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the registry holds the full 37 banks', () {
    expect(kEgyptBanks.length, 37);
    final Set<int> numbers = <int>{};
    for (final BankEntry b in kEgyptBanks) {
      expect(numbers.add(b.number), isTrue, reason: 'رقم مكرر: ${b.number}');
      expect(b.nameAr.trim(), isNotEmpty, reason: '${b.number} بلا اسم');
      expect(b.monogram.trim(), isNotEmpty, reason: '${b.number} بلا كود');
      expect(
        b.monogram.length,
        lessThanOrEqualTo(3),
        reason: '${b.number} كوده أطول من 3 حروف',
      );
      expect(b.codes, isNotEmpty, reason: '${b.number} بلا كود لاتيني');
    }
  });

  test('every entry renders a logo or a deliberate fallback', () {
    // مفيش بنك من غير بديل: إما لوجو في السجل، أو مونوجرام، أو أول حرف عربي.
    for (final BankEntry b in kEgyptBanks) {
      final bool hasLogo = kBankLogos.containsKey(b.number);
      final bool hasFallback = b.monogram.isNotEmpty || b.nameAr.isNotEmpty;
      expect(
        hasLogo || hasFallback,
        isTrue,
        reason: '${b.number} ${b.nameAr} مالوش لوجو ولا بديل',
      );
    }
    // كل مدخل في الريجستر لازم يشاور على ملفين بالأسماء بالدومين: نسخة
    // للبلاطة الفاتحة وأخرى للغامقة، مش على رقم زي bank-10.
    for (final BankLogoAsset asset in kBankLogos.values) {
      expect(asset.domain.trim(), isNotEmpty);
      expect(asset.assetLight, 'assets/logos/${asset.domain}-on-light.png');
      expect(asset.assetDark, 'assets/logos/${asset.domain}-on-dark.png');
    }
  });

  test('search matches arabic, english and the code', () {
    expect(filterBanks(kEgyptBanks, '').length, 37);

    final List<BankEntry> cib = filterBanks(kEgyptBanks, 'CIB');
    expect(cib, isNotEmpty);
    expect(cib.any((BankEntry b) => b.monogram == 'CIB'), isTrue);

    final List<BankEntry> arabic = filterBanks(kEgyptBanks, 'الأهلي');
    expect(arabic, isNotEmpty);
    expect(arabic.any((BankEntry b) => b.nameAr.contains('الأهلي')), isTrue);

    final List<BankEntry> english = filterBanks(kEgyptBanks, 'banque misr');
    expect(english, isNotEmpty);

    expect(filterBanks(kEgyptBanks, 'مفيش بنك كده'), isEmpty);
  });

  testWidgets('the picker scrolls inside a bounded height and returns a bank', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    BankEntry? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: harnessTheme(Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () async {
                picked = await showBankPicker(context);
              },
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    expect(find.text('اختر البنك أو المحفظة'), findsOneWidget);
    expect(find.byType(ListView), findsOneWidget);

    // البحث بيقلّل القائمة.
    await tester.enterText(find.byType(TextField), 'CIB');
    await tester.pumpAndSettle();
    expect(find.text('البنك التجاري الدولي - مصر'), findsOneWidget);

    await tester.tap(find.text('البنك التجاري الدولي - مصر'));
    await tester.pumpAndSettle();
    expect(picked, isNotNull);
    expect(picked!.monogram, 'CIB');
  });

  test('the search finds a wallet by its short name', () {
    expect(filterBanks(kEgyptWallets, 'فودافون').single.number, 101);
    expect(filterBanks(kEgyptWallets, 'إنستاباي').single.number, 105);
    expect(filterBanks(kEgyptWallets, 'مفيش محفظة كده').isEmpty, isTrue);
  });

  testWidgets('the picker lists the wallets in their own section', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    BankEntry? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: harnessTheme(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () async {
                picked = await showBankPicker(context);
              },
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    // المحفظة بتتلاقى بالاسم العربي، وقسمها بيبان لوحده.
    await tester.enterText(find.byType(TextField), 'فودافون');
    await tester.pumpAndSettle();
    expect(find.text('محافظ إلكترونية'), findsOneWidget);
    expect(find.text('بنوك'), findsNothing);
    expect(find.text('فودافون كاش'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'إنستاباي');
    await tester.pumpAndSettle();
    // النص ده موجود في خانة البحث كمان، فبندوّر جوه القايمة بس.
    final Finder row = find.descendant(
      of: find.byType(ListView),
      matching: find.text('إنستاباي'),
    );
    expect(row, findsOneWidget);

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(picked, isNotNull);
    expect(picked!.number, 105);
  });
}
