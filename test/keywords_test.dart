// اختبارات قايمة الكلمات: القرار نفسه، والترتيب بين الكلمات، والسبب المكتوب.
//
// الاختبارات دي مش عن الشاشة، عن القواعد: أي كلمة بتغلب أي كلمة، وإيه اللي
// بيحصل لما مفيش كلمة تطابق، والسبب اللي بيتعرض للمستخدم.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/keywords.dart';

List<KeywordEntry> _mine(
  String word,
  KeywordMeaning meaning, {
  int? accountId,
  String? accountLabel,
}) => <KeywordEntry>[
  KeywordEntry(
    id: 1,
    word: word,
    meaning: meaning,
    accountId: accountId,
    accountLabel: accountLabel,
  ),
];

void main() {
  group('الكلمات الجاهزة', () {
    test('كل كلمة في قايمة الدخل موجودة مرة واحدة', () {
      expect(kSeedIncomeWords.length, 29);
      expect(kSeedIncomeWords.toSet().length, kSeedIncomeWords.length);
      expect(kSeedIncomeWords, contains('إضافة'));
      expect(kSeedIncomeWords, contains('Cashback'));
    });

    test('كل كلمة في قايمة المصروف موجودة مرة واحدة', () {
      expect(kSeedExpenseWords.length, 23);
      expect(kSeedExpenseWords.toSet().length, kSeedExpenseWords.length);
      expect(kSeedExpenseWords, contains('خصم'));
      expect(kSeedExpenseWords, contains('Debited'));
    });

    test('مفيش كلمة في المكانين: القديم كان بيفوّت الدخل الأول', () {
      final Set<String> income = kSeedIncomeWords.map(foldKeyword).toSet();
      final Set<String> expense = kSeedExpenseWords.map(foldKeyword).toSet();
      expect(income.intersection(expense), isEmpty);
    });

    test('القايمة الجاهزة بتطلع بنفس الترتيب والعدد', () {
      final List<KeywordEntry> seed = seedKeywordEntries();
      expect(
        seed.length,
        kSeedIncomeWords.length +
            kSeedExpenseWords.length +
            kSeedNotMoneyWords.length +
            kSeedDeclinedWords.length +
            kSeedBalanceWords.length +
            kSeedOfferWords.length,
      );
      expect(seed.every((KeywordEntry entry) => entry.builtIn), isTrue);
      expect(
        seed.every((KeywordEntry entry) => entry.accountId == null),
        isTrue,
      );
    });
  });

  group('القرار', () {
    final List<KeywordEntry> seed = seedKeywordEntries();

    test('«تم خصم» مصروف', () {
      final KeywordVerdict verdict = decideByKeywords(
        'تم خصم مبلغ 250.00 جم من بطاقتك ***6520 لدى CARREFOUR',
        seed,
        hasAmount: true,
      );
      expect(verdict.isMovement, isTrue);
      expect(verdict.meaning, KeywordMeaning.expense);
      expect(verdict.entry?.word, 'خصم');
    });

    test('«تم إضافة مبلغ» دخل', () {
      final KeywordVerdict verdict = decideByKeywords(
        'تم إضافة مبلغ 1,000.00 جم إلى حسابك ***4512',
        seed,
        hasAmount: true,
      );
      expect(verdict.meaning, KeywordMeaning.income);
    });

    test('كود التحقق مش حركة', () {
      final KeywordVerdict verdict = decideByKeywords(
        'رمز التحقق الخاص بك هو 849201 لإتمام عملية بمبلغ 5,000.00 جم',
        seed,
        hasAmount: true,
      );
      expect(verdict.isMovement, isFalse);
      expect(verdict.meaning, KeywordMeaning.notMoney);
    });

    test('العملية المرفوضة مش حركة', () {
      final KeywordVerdict verdict = decideByKeywords(
        'تم رفض عملية بمبلغ 300.00 جم على بطاقتك ***6520',
        seed,
        hasAmount: true,
      );
      expect(verdict.isMovement, isFalse);
      expect(verdict.meaning, KeywordMeaning.declined);
    });

    test('«استلام مبلغ» دخل مش مصروف رغم إن «استلام» موجودة في المصروف', () {
      final KeywordVerdict verdict = decideByKeywords(
        'تم استلام مبلغ 2,000.00 جم في حسابك ***4512',
        seed,
        hasAmount: true,
      );
      expect(verdict.meaning, KeywordMeaning.income);
      expect(verdict.entry?.word, 'استلام مبلغ');
    });

    test('من غير أي كلمة، الرسالة اللي فيها مبلغ بتفضل حركة زي النهاردة', () {
      final KeywordVerdict verdict = decideByKeywords(
        'حواليك 250.00 جم',
        seed,
        hasAmount: true,
      );
      expect(verdict.isMovement, isTrue);
      expect(verdict.meaning, KeywordMeaning.expense);
      expect(verdict.reasonAr, contains('مفيش كلمة'));
    });

    test('من غير كلمة ومن غير مبلغ، مفيش حركة', () {
      final KeywordVerdict verdict = decideByKeywords(
        'أهلاً بك في البنك',
        seed,
        hasAmount: false,
      );
      expect(verdict.isMovement, isFalse);
    });
  });

  group('إشعار الرصيد والعروض (من الـ٥٠٠ رسالة)', () {
    final List<KeywordEntry> seed = seedKeywordEntries();

    // الرسالتين اللي نزّلوا رصيد حسابين بـ 54,304.87 و56,532.61.
    test('«رصيد حسابك المنتهي بـ 6602 هو 54,304.87» مش حركة', () {
      final KeywordVerdict verdict = decideByKeywords(
        'رصيد حسابك المنتهي بـ 6602 هو 54,304.87 جم بتاريخ 16/07/2026.',
        seed,
        hasAmount: true,
      );
      expect(verdict.isMovement, isFalse);
      expect(verdict.entry?.word, 'رصيد حسابك');
      expect(verdict.reasonAr, contains('إشعار'));
    });

    test('«رصيد حسابك المنتهي بـ 4512 هو 56,532.61» مش حركة', () {
      final KeywordVerdict verdict = decideByKeywords(
        'رصيد حسابك المنتهي بـ 4512 هو 56,532.61 جم بتاريخ 25/09/2026.',
        seed,
        hasAmount: true,
      );
      expect(verdict.isMovement, isFalse);
    });

    test('عرض بطاقة بحد 100,000 مش حركة', () {
      final KeywordVerdict verdict = decideByKeywords(
        'عزيزنا العميل، يمكنك الآن الحصول على بطاقة ائتمانية جديدة بحد يصل '
        'إلى 100,000 جم. للاستفسار اتصل بـ 19666.',
        seed,
        hasAmount: true,
      );
      expect(verdict.isMovement, isFalse);
      expect(verdict.reasonAr, contains('عرض'));
    });

    // الاتجاه التاني: الرسالة الحقيقية اللي بتنتهي بإشعار رصيد لازم تفضل حركة.
    test('خصم حقيقي وفي آخره «رصيدك الحالي» بيفضل مصروف', () {
      final KeywordVerdict verdict = decideByKeywords(
        'تم خصم مبلغ 250.00 جم من بطاقتك ***6520 لدى CARREFOUR بتاريخ '
        '10/12/2026 18:20. رصيدك الحالي 12,345.00 جم',
        seed,
        hasAmount: true,
      );
      expect(verdict.isMovement, isTrue);
      expect(verdict.meaning, KeywordMeaning.expense);
      expect(verdict.entry?.word, 'خصم');
    });

    test('خصم إنجليزي وفي آخره «Available balance» بيفضل مصروف', () {
      final KeywordVerdict verdict = decideByKeywords(
        'Dear Customer, your card ending 6520 was used for EGP 240.00 at '
        'CARREFOUR on 10-DEC-2026. Available balance EGP 12,345.00.',
        seed,
        hasAmount: true,
      );
      expect(verdict.isMovement, isTrue);
      expect(verdict.meaning, KeywordMeaning.expense);
    });

    test(
      'تحويل من المحفظة وفي آخره «رصيدك الحالي في فودافون كاش» بيفضل حركة',
      () {
        final KeywordVerdict verdict = decideByKeywords(
          'تم تحويل مبلغ 500.00 جنيه من محفظتك إلى رقم 01012345678. رصيدك '
          'الحالي في فودافون كاش هو 1,499.00 جنيه.',
          seed,
          hasAmount: true,
        );
        expect(verdict.isMovement, isTrue);
      },
    );

    test('كلمة كود التحقق بتلغي حتى لو الرسالة فيها كلمة حركة', () {
      final KeywordVerdict verdict = decideByKeywords(
        'رمز التحقق الخاص بك هو 849201 لإتمام عملية شراء بمبلغ 5,000.00 جم',
        seed,
        hasAmount: true,
      );
      expect(verdict.isMovement, isFalse);
      expect(verdict.meaning, KeywordMeaning.notMoney);
    });
  });

  group('كلمات المستخدم', () {
    final List<KeywordEntry> seed = seedKeywordEntries();

    test('كلمة المستخدم بتغلب الكلمة الجاهزة', () {
      final List<KeywordEntry> list = <KeywordEntry>[
        ..._mine('راتب', KeywordMeaning.income),
        ...seed,
      ];
      final KeywordVerdict verdict = decideByKeywords(
        'تم خصم مبلغ 500.00 جم راتب شهر ديسمبر',
        list,
        hasAmount: true,
      );
      expect(verdict.meaning, KeywordMeaning.income);
      expect(verdict.entry?.word, 'راتب');
      expect(verdict.reasonAr, contains('كلمتك'));
    });

    test('كلمة المستخدم بتربط الحركة بالحساب وبتقول كده في السبب', () {
      final List<KeywordEntry> list = <KeywordEntry>[
        ..._mine(
          'كشف',
          KeywordMeaning.expense,
          accountId: 7,
          accountLabel: 'CIB •6520',
        ),
        ...seed,
      ];
      final KeywordVerdict verdict = decideByKeywords(
        'كشف حسابك الشهري جاهز',
        list,
        hasAmount: false,
      );
      expect(verdict.isMovement, isTrue);
      expect(verdict.routesToAccount, isTrue);
      expect(verdict.reasonAr, contains('CIB •6520'));
    });

    test('الكلمة اللي بتتشال مش بتشيل معاها الرسايل اللي قبلتها', () {
      // الرسالة اللي كانت بتتقبل بكلمة «كشف» بتفضل حركة لما الكلمة تتشال،
      // لأن الحركة اتحفظت بمبلغها. اللي بيتغيّر إن كلمة تانية هي اللي
      // بتحكم الرسايل الجديدة — وده اللي بيتحقق منه هنا: القرار على نفس
      // النص بيتغيّر، والنص نفسه ما بيتغيّرش.
      const String text = 'كشف حسابك الشهري جاهز';
      final KeywordVerdict before = decideByKeywords(text, <KeywordEntry>[
        ..._mine('كشف', KeywordMeaning.expense, accountId: 7),
        ...seed,
      ], hasAmount: false);
      final KeywordVerdict after = decideByKeywords(
        text,
        seed,
        hasAmount: false,
      );
      expect(before.isMovement, isTrue);
      expect(after.isMovement, isFalse);
      // الرسالة المحفوظة قبل الشيل بتحمل مبلغها ومش بتحتاج الكلمة تاني.
      expect(after.reasonAr, contains('مفيش كلمة'));
    });

    test('التنضيف بيوحّد الهمزة والتاء المربوطة', () {
      expect(foldKeyword('إضافة'), foldKeyword('اضافه'));
      expect(foldKeyword('أهلي'), foldKeyword('اهلي'));
      expect(foldKeyword('Debited'), foldKeyword('debited'));
    });
  });
}
