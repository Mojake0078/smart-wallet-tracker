// اختبارات محرّك المساعد: كل سؤال في القايمة، وكل حالة رفض، وكل فراغ.
//
// الأرقام هنا محسوبة بالإيد من الصفوف اللي في assistant_fixture.dart، مش من
// المحرّك نفسه: الاختبار بيقول «الرقم ده المفروض يكون كذا»، فلو الحساب اتغيّر
// الاختبار بيفشل.
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_rules.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/tracks/assistant/assistant_engine.dart';
import 'package:smart_bank_tracker_egypt/tracks/assistant/assistant_questions.dart';

import 'assistant_fixture.dart';

AssistantAnswer ask(String text, {AssistantData? data}) =>
    askAssistant(data ?? fixture(), text);

void main() {
  group('صرفت كام النهاردة', () {
    test('بيجمع مصروف النهاردة بس، ومعه الفترة وعدد الحركات', () {
      final AssistantAnswer answer = askAssistant(
        fixture(),
        'صرفت كام النهاردة؟',
      );
      expect(answer.refused, isFalse);
      expect(answer.amount, 180.5);
      expect(answer.figure, formatMoney(180.5));
      expect(answer.basis, contains('17/12/2026'));
      expect(answer.basis, contains('2 حركة'));
      expect(answer.gaps, isEmpty);
    });

    test('نفس الرقم من الشريحة ومن السؤال المكتوب', () {
      expect(
        answerFor(fixture(), AssistantQuestionId.spentToday).amount,
        ask('صرفت كام النهاردة').amount,
      );
    });

    test('التشكيل والأرقام الهندية ما بيفرقوش في السؤال', () {
      expect(ask('صرفتِ كام النهارده؟').amount, 180.5);
    });
  });

  group('صرفت كام الشهر ده', () {
    test('بيجمع مصروف الشهر كله قبل الاسترداد', () {
      final AssistantAnswer answer = askAssistant(
        fixture(),
        'صرفت كام الشهر ده؟',
      );
      expect(answer.amount, 1180.5);
      expect(answer.basis, contains('من 01/12/2026'));
      expect(answer.basis, contains('5 حركة'));
    });
  });

  group('فاضل لي كام من الميزانية', () {
    test('الباقي = حدود الميزانيات ناقص المصروف عليها', () {
      final AssistantAnswer answer = askAssistant(
        fixture(),
        'فاضل لي كام من الميزانية؟',
      );
      // 1000 + 800 = 1800، اتصرف 420.50 + 500 = 920.50.
      expect(answer.amount, 879.5);
      expect(answer.details.first, contains('1,800.00'));
      expect(answer.details.first, contains('920.50'));
    });

    test('مفيش ميزانيات: مفيش رقم، والسبب مكتوب', () {
      final AssistantAnswer answer = askAssistant(
        fixture(budgets: const <BudgetLimit>[]),
        'فاضل لي كام؟',
      );
      expect(answer.hasAmount, isFalse);
      expect(answer.figure, isNull);
      expect(answer.gaps, isNotEmpty);
      expect(answer.gaps.first, contains('مفيش ميزانيات'));
    });
  });

  group('أكبر تصنيف', () {
    test('بيرجع التصنيف الأعلى بمبلغه ونسبته', () {
      final AssistantAnswer answer = askAssistant(
        fixture(),
        'إيه أكبر تصنيف صرفت فيه الشهر ده؟',
      );
      expect(answer.amount, 500);
      expect(answer.statement, contains('مطاعم'));
      expect(answer.statement, contains('42%'));
      expect(answer.details.first, contains('1,180.50'));
    });

    test('شهر مفيهوش مصاريف: مفيش أكبر تصنيف', () {
      final AssistantAnswer answer = askAssistant(
        fixture(
          transactions: <Map<String, dynamic>>[
            tx(
              type: 'debit',
              amount: 100,
              when: DateTime(2026, 11, 4),
              category: 'food',
            ),
          ],
        ),
        'إيه أكبر تصنيف الشهر ده؟',
      );
      expect(answer.hasAmount, isFalse);
      expect(answer.gaps.first, contains('مفيش مصاريف'));
    });
  });

  group('المستحق قبل الراتب', () {
    test('يوم الراتب من آخر رواتب، والمستحق من الأقساط والاشتراكات', () {
      final AssistantAnswer answer = askAssistant(
        fixture(),
        'إيه المستحق قبل الراتب؟',
      );
      // قسط 1,200 يوم 20/12 + اشتراك 250 يوم 22/12.
      expect(answer.amount, 1450);
      expect(answer.statement, contains('25/12/2026'));
      expect(answer.details.any((String d) => d.contains('سيارة')), isTrue);
      expect(answer.details.any((String d) => d.contains('نتفليكس')), isTrue);
    });

    test('مفيش راتب متسجل: مفيش رقم، والسبب مكتوب', () {
      final AssistantAnswer answer = askAssistant(
        fixture(
          transactions: <Map<String, dynamic>>[
            tx(
              type: 'debit',
              amount: 100,
              when: DateTime(2026, 12, 4),
              category: 'food',
            ),
            tx(
              type: 'credit',
              amount: 9000,
              when: DateTime(2026, 12, 1),
              title: 'راتب',
              category: 'salary',
            ),
          ],
        ),
        'إيه المستحق قبل الراتب؟',
      );
      expect(answer.hasAmount, isFalse);
      expect(answer.gaps.first, contains('مفيش راتب'));
    });
  });

  group('صرفت كام عند تاجر', () {
    test('اسم تاجر من سجله بيتحسب على آخر 90 يوم', () {
      final AssistantAnswer answer = ask('صرفت كام في نون؟');
      expect(answer.amount, 200);
      expect(answer.title, contains('نون'));
      expect(answer.basis, contains('آخر 90 يوم'));
      expect(answer.basis, contains('1 حركة'));
    });

    test('اسم مش في سجله: مفيش رقم، وبيقترح تجار من سجله', () {
      final AssistantAnswer answer = ask('صرفت كام في كاريير؟');
      expect(answer.hasAmount, isFalse);
      expect(answer.gaps.first, contains('كاريير'));
      expect(answer.merchantChoices, isNotEmpty);
    });

    test('سؤال من غير اسم: بيسأل عن التاجر بدل ما يخمّن', () {
      final AssistantAnswer answer = answerFor(
        fixture(),
        AssistantQuestionId.spentAtMerchant,
      );
      expect(answer.hasAmount, isFalse);
      expect(answer.gaps.first, contains('اسم تاجر'));
      expect(answer.merchantChoices, contains('نون'));
    });
  });

  group('مقارنة تصنيف بالشهر اللي فات', () {
    test('الشهر ده مقابل اللي فات بالفرق والنسبة', () {
      final AssistantAnswer answer = ask('قارن المطاعم بالشهر اللي فات');
      expect(answer.amount, 500);
      expect(answer.statement, contains('900.00'));
      expect(answer.statement, contains('أقل'));
      expect(answer.statement, contains('44%'));
    });

    test('تصنيف مفيهوش مصاريف في الشهرين: مفيش مقارنة', () {
      final AssistantAnswer answer = ask('قارن الوقود بالشهر اللي فات');
      expect(answer.hasAmount, isFalse);
      expect(answer.gaps.first, contains('مفيش مصاريف'));
    });
  });

  group('الرفض', () {
    test('سؤال بره القايمة: «مش بفهم السؤال ده» وأقرب سؤالين', () {
      final AssistantAnswer answer = ask('مين رئيس مصر');
      expect(answer.refused, isTrue);
      expect(answer.title, 'مش بفهم السؤال ده');
      expect(answer.hasAmount, isFalse);
      expect(answer.nearest.length, 2);
      expect(answer.nearest.toSet().length, 2);
    });

    test('الصياغة اللي فيها كلمات السؤال بتوصل لسؤالها', () {
      final AssistantAnswer aboutBudget = ask(
        'فاضل عندي كام في الميزانية بالظبط',
      );
      expect(aboutBudget.refused, isFalse);
      expect(aboutBudget.title, 'الفاضل من الميزانية');
      final AssistantAnswer aboutSalary = ask('هو الراتب بيوصل امتى');
      expect(aboutSalary.refused, isFalse);
      expect(
        aboutSalary.title,
        'المستحق قبل الراتب',
        reason: 'كلمة الراتب بتودّي لسؤال المستحق',
      );
    });

    test('الرفض مابيرجعش رقم ولا صفر', () {
      final AssistantAnswer answer = ask('هوا الجو عامل ايه');
      expect(answer.amount, isNull);
      expect(answer.figure, isNull);
    });
  });

  group('كل سؤال في القايمة', () {
    test('ليه جواب بعنوان وأساس فترة', () {
      for (final AssistantQuestion question in kAssistantQuestions) {
        final AssistantAnswer answer = answerFor(
          fixture(),
          question.id,
          slot: question.needsSlot ? 'مطاعم' : null,
        );
        expect(answer.title, isNotEmpty, reason: question.chip);
        expect(answer.basis, isNotEmpty, reason: question.chip);
        expect(answer.refused, isFalse, reason: question.chip);
      }
    });

    test('مفيش حروف إنجليزي على الشاشة لما البيانات عربية', () {
      for (final AssistantQuestion question in kAssistantQuestions) {
        final AssistantAnswer answer = answerFor(
          fixture(),
          question.id,
          slot: question.needsSlot ? 'مطاعم' : null,
        );
        final List<String> texts = <String>[
          answer.title,
          if (answer.statement != null) answer.statement!,
          answer.basis,
          ...answer.details,
          ...answer.gaps,
        ];
        for (final String text in texts) {
          expect(
            RegExp('[A-Za-z]').hasMatch(text),
            isFalse,
            reason: '«$text» فيها حروف إنجليزي',
          );
        }
      }
    });
  });

  group('الفراغ مش صفر', () {
    test('تطبيق مفيهوش أي صف: مفيش ولا رقم', () {
      final AssistantData empty = AssistantData(
        transactions: <Map<String, dynamic>>[],
        budgets: const <BudgetLimit>[],
        plans: <InstalmentPlan>[],
        subscriptions: <Map<String, dynamic>>[],
        now: kNow,
      );
      for (final AssistantQuestion question in kAssistantQuestions) {
        final AssistantAnswer answer = answerFor(
          empty,
          question.id,
          slot: question.needsSlot ? 'مطاعم' : null,
        );
        expect(answer.hasAmount, isFalse, reason: question.chip);
        expect(answer.gaps, isNotEmpty, reason: question.chip);
      }
    });
  });

  group('الثبات', () {
    test('نفس السؤال بيرجع نفس الجواب بالحرف', () {
      final AssistantAnswer first = ask('صرفت كام الشهر ده؟');
      final AssistantAnswer second = ask('صرفت كام الشهر ده؟');
      expect(second.amount, first.amount);
      expect(second.basis, first.basis);
      expect(second.details, first.details);
    });
  });
}
